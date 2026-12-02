import Foundation
import Observation
import SwiftData

/// Oturumu antrenman kaydına yazar. Hiç işaretli set yoksa kaydı siler; kaydın kimliğini döner.
@MainActor
protocol WorkoutAutosaving: AnyObject {
    func persist(_ session: LiveSession) -> UUID?
}

/// Egzersiz sekmesindeki "Bugün": setleri işaretleme, egzersiz ekleme/taşıma. Her değişiklik
/// hem oturuma (yarım kalırsa geri gelsin diye) hem antrenman kaydına anında yazılır.
@MainActor
@Observable
final class LiveWorkoutViewModel {
    private(set) var session: LiveSession? {
        didSet { persist() }
    }
    var errorMessage: String?

    @ObservationIgnored weak var autosaver: WorkoutAutosaving?
    @ObservationIgnored private var userID: String?
    @ObservationIgnored private let store: LiveSessionStoring
    @ObservationIgnored private let now: () -> Date

    static let maxSetsPerExercise = 12
    static let weightStep = 2.5

    init(store: LiveSessionStoring = UserDefaultsLiveSessionStore(), now: @escaping () -> Date = { .now }) {
        self.store = store
        self.now = now
    }

    var isActive: Bool { session != nil }

    /// Kullanıcı değişince (veya uygulama açılınca) yarım kalan oturumu geri yükler.
    func configure(userID: String) {
        guard self.userID != userID else { return }
        self.userID = userID
        session = store.load(userID: userID)
    }

    /// Oturum bugüne ait değilse kapatır. Setleri normalde zaten kayıtlıdır; eski sürümden kalan
    /// (hiç yazılmamış) bir oturumun işaretli setleri kapatmadan önce kaydedilir.
    func closeIfStale(calendar: Calendar = .current) {
        guard let session, !calendar.isDate(session.startedAt, inSameDayAs: now()) else { return }
        if session.workoutID == nil { _ = autosaver?.persist(session) }
        self.session = nil
    }

    // MARK: - Başlat / bitir
    func start(template: WorkoutTemplate, programID: String?, workouts: [Workout]) {
        guard session == nil else {
            errorMessage = "Devam eden bir antrenman var."
            return
        }
        session = LiveSession.make(from: template, programID: programID, previous: { key in
            ProgramPlanner.lastPerformance(of: key, in: workouts)
        }, now: now())
    }

    /// Bugün kaydedilmiş antrenmana kaldığı yerden devam eder.
    func resume(from workout: Workout) {
        guard session == nil else { return }
        session = LiveSession.make(from: workout)
    }

    func end() {
        session = nil
    }

    // MARK: - Egzersizler
    /// Bugünün sonuna ekler; oturum yoksa boş bir gün açar.
    func addExercise(_ template: ExerciseTemplate, previous: [WorkoutSet]?) {
        var current = session ?? LiveSession.empty(now: now())
        current.exercises.append(LiveExercise.make(TemplateExercise(template: template), previous: previous))
        commit(current)
        Haptics.selection()
    }

    /// Egzersizi başka biriyle değiştirir; set sayısı ve işaretler korunur.
    func replaceExercise(id: UUID, with template: ExerciseTemplate, previous: [WorkoutSet]?) {
        guard var current = session, let e = current.exercises.firstIndex(where: { $0.id == id }) else { return }
        var item = current.exercises[e].exercise
        item.exerciseKey = template.key
        item.name = template.name
        item.categoryRaw = template.category.rawValue
        item.modeRaw = template.mode.rawValue
        item.met = template.met
        var fresh = LiveExercise.make(item, previous: previous)
        fresh.id = id
        if item.mode == .sets, current.exercises[e].exercise.mode == .sets {
            fresh.sets = current.exercises[e].sets.enumerated().map { index, old in
                var set = index < fresh.sets.count ? fresh.sets[index] : (fresh.sets.last ?? old)
                set.id = old.id
                set.isDone = old.isDone
                return set
            }
        }
        current.exercises[e] = fresh
        commit(current)
    }

    func moveExercise(id: UUID, by offset: Int) {
        guard var current = session, let e = current.exercises.firstIndex(where: { $0.id == id }) else { return }
        let target = e + offset
        guard current.exercises.indices.contains(target) else { return }
        current.exercises.swapAt(e, target)
        commit(current)
        Haptics.selection()
    }

    func removeExercise(id: UUID) {
        guard var current = session else { return }
        current.exercises.removeAll { $0.id == id }
        commit(current)
        Haptics.impact(.light)
    }

    // MARK: - Setler
    func toggleSet(exerciseID: UUID, setID: UUID) {
        guard var current = session,
              let e = current.exercises.firstIndex(where: { $0.id == exerciseID }),
              let s = current.exercises[e].sets.firstIndex(where: { $0.id == setID }) else { return }
        current.exercises[e].sets[s].isDone.toggle()
        commit(current)
        Haptics.selection()
        if current.exercises[e].sets[s].isDone, current.progress.done == current.progress.total { Haptics.success() }
    }

    func updateSet(exerciseID: UUID, setID: UUID, reps: Int? = nil, weightKg: Double? = nil) {
        guard var current = session,
              let e = current.exercises.firstIndex(where: { $0.id == exerciseID }),
              let s = current.exercises[e].sets.firstIndex(where: { $0.id == setID }) else { return }
        if let reps { current.exercises[e].sets[s].reps = min(max(reps, 1), TemplateExercise.repRange.upperBound) }
        if let weightKg { current.exercises[e].sets[s].weightKg = min(max(weightKg, 0), 1_000) }
        commit(current)
    }

    /// Son setin kopyasını ekler.
    func addSet(exerciseID: UUID) {
        guard var current = session, let e = current.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        guard current.exercises[e].sets.count < Self.maxSetsPerExercise else { return }
        let last = current.exercises[e].sets.last
        current.exercises[e].sets.append(LiveSet(
            reps: last?.reps ?? current.exercises[e].exercise.targetReps,
            weightKg: last?.weightKg ?? current.exercises[e].exercise.targetWeightKg ?? 0
        ))
        commit(current)
        Haptics.selection()
    }

    func removeSet(exerciseID: UUID, setID: UUID) {
        guard var current = session, let e = current.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        guard current.exercises[e].sets.count > 1 else { return }
        current.exercises[e].sets.removeAll { $0.id == setID }
        commit(current)
    }

    func toggleDuration(exerciseID: UUID) {
        guard var current = session, let e = current.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        current.exercises[e].isDurationDone.toggle()
        commit(current)
        Haptics.selection()
    }

    func updateDuration(exerciseID: UUID, minutes: Double) {
        guard var current = session, let e = current.exercises.firstIndex(where: { $0.id == exerciseID }) else { return }
        current.exercises[e].durationMinutes = min(max(minutes, 1), 300)
        commit(current)
    }

    // MARK: - Kayıt
    /// Oturumu günceller ve antrenman kaydına yazar (setler anında kaydedilir, "bitir" yok).
    private func commit(_ updated: LiveSession) {
        var updated = updated
        if let autosaver { updated.workoutID = autosaver.persist(updated) }
        session = updated
    }

    private func persist() {
        guard let userID else { return }
        if let session {
            store.save(session, userID: userID)
        } else {
            store.clear(userID: userID)
        }
    }
}
