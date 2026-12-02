import Foundation

// MARK: - Canlı antrenman oturumu
/// Salonda set set ilerlerken tutulan durum. Her değişiklikte kaydedilir; uygulama kapansa da kaybolmaz.
struct LiveSet: Codable, Hashable, Identifiable {
    var id = UUID()
    var reps: Int
    var weightKg: Double
    var isDone = false
}

struct LiveExercise: Codable, Hashable, Identifiable {
    var id = UUID()
    var exercise: TemplateExercise
    var sets: [LiveSet]
    var durationMinutes: Double
    var isDurationDone = false
    /// Bu egzersizin en son yapıldığı antrenmandaki setler ("geçen sefer").
    var previous: [WorkoutSet]?

    var isComplete: Bool {
        exercise.mode == .duration ? isDurationDone : (!sets.isEmpty && sets.allSatisfy(\.isDone))
    }

    /// Hedef setlerle egzersiz kurar; ağırlıklar geçen seferden, yoksa hedeften.
    static func make(_ item: TemplateExercise, previous last: [WorkoutSet]?) -> LiveExercise {
        let sets: [LiveSet]
        if item.mode == .sets {
            sets = (0..<max(item.targetSets, 1)).map { index in
                let fromLast = last.flatMap { index < $0.count ? $0[index] : $0.last }
                let weight = fromLast?.weightKg ?? item.targetWeightKg ?? 0
                return LiveSet(reps: item.targetReps, weightKg: weight)
            }
        } else {
            sets = []
        }
        return LiveExercise(exercise: item, sets: sets, durationMinutes: item.durationMinutes, previous: last)
    }

    func previousText(at index: Int) -> String? {
        guard let previous, index < previous.count else { return nil }
        let set = previous[index]
        let weight = set.weightKg > 0 ? "\(set.weightKg.formatted(.number.precision(.fractionLength(0...1)))) kg × " : ""
        return "\(weight)\(set.reps)"
    }
}

struct LiveSession: Codable, Equatable, Identifiable {
    var id = UUID()
    var title: String
    var templateID: String?
    var programID: String?
    var startedAt: Date
    var exercises: [LiveExercise]
    /// Setler işaretlendikçe yazılan antrenman kaydı; hiç set işaretli değilse `nil`.
    var workoutID: UUID?

    /// Tamamlanan / toplam adım (set modunda her set, süre modunda egzersizin kendisi).
    var progress: (done: Int, total: Int) {
        exercises.reduce((0, 0)) { result, item in
            if item.exercise.mode == .duration {
                return (result.0 + (item.isDurationDone ? 1 : 0), result.1 + 1)
            }
            return (result.0 + item.sets.filter(\.isDone).count, result.1 + item.sets.count)
        }
    }

    /// Boş gün oturumu ("Yine de antrenman ekle").
    static func empty(title: String = "Antrenman", now: Date = .now) -> LiveSession {
        LiveSession(title: title, startedAt: now, exercises: [])
    }

    /// Bugün kaydedilmiş antrenmandan oturum kurar; kayıttaki setler yapılmış sayılır.
    static func make(from workout: Workout) -> LiveSession {
        let exercises = workout.sortedEntries.map { entry -> LiveExercise in
            let item = TemplateExercise(
                template: ExerciseTemplate(key: entry.exerciseKey, name: entry.name, category: entry.category, mode: entry.mode, met: entry.met),
                sets: max(entry.sets.count, 1),
                reps: entry.sets.first?.reps ?? 10,
                weightKg: entry.sets.first?.weightKg,
                durationMinutes: entry.durationMinutes
            )
            return LiveExercise(
                exercise: item,
                sets: entry.sets.map { LiveSet(reps: $0.reps, weightKg: $0.weightKg, isDone: true) },
                durationMinutes: entry.durationMinutes,
                isDurationDone: entry.mode == .duration
            )
        }
        return LiveSession(
            title: workout.title,
            templateID: workout.templateID,
            programID: workout.programID,
            startedAt: workout.date,
            exercises: exercises,
            workoutID: workout.id
        )
    }

    /// Şablondan oturum kurar. Ağırlıklar geçen seferden, yoksa şablon hedefinden doldurulur.
    static func make(
        from template: WorkoutTemplate,
        programID: String?,
        previous: (String) -> [WorkoutSet]?,
        now: Date = .now
    ) -> LiveSession {
        let exercises = template.exercises.map { item in
            LiveExercise.make(item, previous: previous(item.exerciseKey))
        }
        return LiveSession(
            title: template.name,
            templateID: template.id.uuidString,
            programID: programID,
            startedAt: now,
            exercises: exercises
        )
    }

    /// Kaydedilecek antrenman taslağı. `asPlanned` true ise işaretlenmemiş setler de plandaki gibi yapılmış sayılır.
    func draft(asPlanned: Bool) -> WorkoutDraft {
        var draft = WorkoutDraft()
        draft.title = title
        draft.date = startedAt
        draft.templateID = templateID
        draft.programID = programID
        draft.entries = exercises.compactMap { item in
            var entry = DraftEntry(template: item.exercise.exerciseTemplate)
            switch item.exercise.mode {
            case .duration:
                guard asPlanned || item.isDurationDone else { return nil }
                entry.durationMinutes = item.durationMinutes
            case .sets:
                let chosen = item.sets.filter { asPlanned || $0.isDone }
                guard !chosen.isEmpty else { return nil }
                entry.sets = chosen.map { WorkoutSet(reps: $0.reps, weightKg: $0.weightKg) }
            }
            return entry
        }
        return draft
    }
}

// MARK: - Kalıcılık
protocol LiveSessionStoring {
    func load(userID: String) -> LiveSession?
    func save(_ session: LiveSession, userID: String)
    func clear(userID: String)
}

struct UserDefaultsLiveSessionStore: LiveSessionStoring {
    var defaults: UserDefaults = .standard

    private func key(_ userID: String) -> String { "liveWorkout.\(userID)" }

    func load(userID: String) -> LiveSession? {
        guard let data = defaults.data(forKey: key(userID)) else { return nil }
        return try? JSONDecoder().decode(LiveSession.self, from: data)
    }

    func save(_ session: LiveSession, userID: String) {
        defaults.set(try? JSONEncoder().encode(session), forKey: key(userID))
    }

    func clear(userID: String) {
        defaults.removeObject(forKey: key(userID))
    }
}
