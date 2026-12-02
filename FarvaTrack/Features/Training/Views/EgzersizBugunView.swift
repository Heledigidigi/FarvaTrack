import SwiftUI
import SwiftData

/// Egzersiz sekmesi (klasik tasarım, 2026-12-02): tarihli gün ekranı. Her açılışta Bugün;
/// ‹ › ile geçmiş günler salt görüntülenir. "Başla"/"Bitir" yok: setler işaretlendikçe kaydedilir.
struct EgzersizBugunView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.modelContext) private var modelContext
    @Environment(LiveWorkoutViewModel.self) private var live

    @State private var exerciseViewModel = ExerciseViewModel()
    @State private var training = TrainingViewModel()
    @State private var gun = 0
    @State private var showPrograms = false

    private var errorBinding: Binding<Bool> {
        Binding(get: { exerciseViewModel.hasError }, set: { exerciseViewModel.hasError = $0 })
    }

    var body: some View {
        NavigationStack {
            Group {
                if let user = auth.currentUser {
                    BugunIcerik(
                        ownerID: user.id,
                        gun: $gun,
                        exerciseViewModel: exerciseViewModel,
                        onPrograms: { showPrograms = true }
                    )
                } else {
                    ProgressView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ftScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showPrograms) {
                ProgramsView(training: training, exerciseViewModel: exerciseViewModel)
            }
            .alert("Bir sorun oluştu", isPresented: errorBinding) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(exerciseViewModel.errorMessage ?? "")
            }
        }
        .onChange(of: auth.currentUser, initial: true) { _, user in
            guard let user else { return }
            exerciseViewModel.configure(context: modelContext, user: user)
            training.configure(context: modelContext, user: user)
            live.autosaver = exerciseViewModel
        }
        .task(id: auth.currentUser?.id) {
            await exerciseViewModel.syncAll()
            await training.syncAll()
            await training.refreshReminders()
        }
    }
}

// MARK: - Gün içeriği (@Query burada, kullanıcıya göre süzülür)
private struct BugunIcerik: View {
    @Environment(LiveWorkoutViewModel.self) private var live
    @Environment(\.scenePhase) private var scenePhase

    @Query private var programs: [TrainingProgram]
    @Query private var templates: [WorkoutTemplate]
    @Query private var workouts: [Workout]

    @Binding var gun: Int
    let exerciseViewModel: ExerciseViewModel
    let onPrograms: () -> Void

    @State private var acik: UUID?
    @State private var duzenlenen: SetAlani?
    @State private var ekleme: EklemeHedefi?

    init(ownerID: String, gun: Binding<Int>, exerciseViewModel: ExerciseViewModel, onPrograms: @escaping () -> Void) {
        _programs = Query(filter: #Predicate<TrainingProgram> { $0.ownerID == ownerID && $0.isActive })
        _templates = Query(filter: #Predicate<WorkoutTemplate> { $0.ownerID == ownerID })
        _workouts = Query(filter: #Predicate<Workout> { $0.ownerID == ownerID }, sort: \.date, order: .reverse)
        _gun = gun
        self.exerciseViewModel = exerciseViewModel
        self.onPrograms = onPrograms
    }

    private var bugunMu: Bool { gun == 0 }
    private var tarih: Date {
        Calendar.current.date(byAdding: .day, value: gun, to: Date.now.startOfDay) ?? .now
    }

    private var plan: TodayPlan {
        ProgramPlanner.plan(
            for: programs.first?.snapshot,
            completed: workouts.prefix(60).map {
                CompletedSession(date: $0.date, templateID: $0.templateID.flatMap(UUID.init(uuidString:)))
            },
            on: .now,
            existingTemplates: Set(templates.map(\.id))
        )
    }

    /// Bugün canlı oturumdan, geçmiş günler o günün kayıtlarından.
    private var egzersizler: [LiveExercise] {
        if bugunMu { return live.session?.exercises ?? [] }
        return workouts
            .filter { Calendar.current.isDate($0.date, inSameDayAs: tarih) }
            .reversed()
            .flatMap { LiveSession.make(from: $0).exercises }
    }

    var body: some View {
        let liste = egzersizler
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                baslik
                if liste.isEmpty {
                    bosGun
                } else {
                    ilerleme(liste)
                    ForEach(Array(liste.enumerated()), id: \.element.id) { index, item in
                        EgzersizSatiri(
                            item: item,
                            index: index,
                            sayi: liste.count,
                            salt: !bugunMu,
                            acik: acik == item.id,
                            duzenlenen: $duzenlenen,
                            onAc: { acik = acik == item.id ? nil : item.id; duzenlenen = nil },
                            onDegistir: { ekleme = .degistir(item.id) }
                        )
                        .padding(.top, 6)
                    }
                    if bugunMu {
                        ekleDugmesi("Egzersiz ekle") { ekleme = .ekle }
                            .padding(.top, 8)
                    } else {
                        bugunuDon.padding(.top, 12)
                    }
                }
            }
            .padding(.horizontal, Constants.Layout.screenPadding)
            .padding(.top, 14)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .kenarErimesi()
        .sheet(item: $ekleme) { hedef in
            ExercisePickerView(viewModel: exerciseViewModel, recent: sonYapilanlar, suggestions: oneriler, title: hedef.baslik) { secilen in
                let gecen = ProgramPlanner.lastPerformance(of: secilen.key, in: Array(workouts.prefix(60)))
                switch hedef {
                case .ekle:
                    live.addExercise(secilen, previous: gecen)
                    acik = live.session?.exercises.last?.id
                case .degistir(let id):
                    live.replaceExercise(id: id, with: secilen, previous: gecen)
                }
            }
            .presentationDetents([.medium, .large])
        }
        .onAppear(perform: hazirla)
        .onChange(of: plan) { hazirla() }
        .onChange(of: scenePhase) { _, faz in
            if faz == .active { gun = 0; hazirla() }
        }
    }

    // MARK: - Hazırlık
    /// Bugünün oturumunu kurar: bugün kaydı varsa ona devam, yoksa programdaki şablon.
    private func hazirla() {
        live.closeIfStale()
        if live.session == nil {
            if let kayit = workouts.first(where: { Calendar.current.isDateInToday($0.date) }) {
                live.resume(from: kayit)
            } else if case let .workout(id, false) = plan, let sablon = templates.first(where: { $0.id == id }) {
                live.start(template: sablon, programID: programs.first?.id.uuidString, workouts: Array(workouts.prefix(60)))
            }
        }
        if acik == nil || live.session?.exercises.contains(where: { $0.id == acik }) != true {
            let liste = live.session?.exercises ?? []
            acik = (liste.first { !$0.isComplete } ?? liste.first)?.id
        }
    }

    /// Ekleme sayfasında "Son yaptıkların" (en yeniden, tekrarsız).
    private var sonYapilanlar: [ExerciseTemplate] {
        var gorulen = Set<String>()
        var sonuc: [ExerciseTemplate] = []
        for workout in workouts.prefix(30) {
            for entry in workout.sortedEntries where gorulen.insert(entry.exerciseKey).inserted {
                sonuc.append(ExerciseTemplate(key: entry.exerciseKey, name: entry.name, category: entry.category, mode: entry.mode, met: entry.met))
            }
            if sonuc.count >= 6 { break }
        }
        return Array(sonuc.prefix(6))
    }

    /// Egzersiz ekle'nin üstündeki öneriler: son yaptıklarından bugüne henüz eklenmemiş olanlar, geçen seferki setleriyle.
    private var oneriler: [ExerciseSuggestion] {
        let mevcut = Set(egzersizler.map(\.exercise.exerciseKey))
        let gecmis = Array(workouts.prefix(60))
        return sonYapilanlar.filter { !mevcut.contains($0.key) }.prefix(4).map { sablon in
            ExerciseSuggestion(template: sablon, detay: Self.gecenSefer(ProgramPlanner.lastPerformance(of: sablon.key, in: gecmis)))
        }
    }

    /// "geçen sefer 60 kg × 10 · 4 set"; ağırlıksız setlerde yalnız tekrar.
    static func gecenSefer(_ setler: [WorkoutSet]?) -> String {
        guard let setler, let enIyi = setler.max(by: { ($0.weightKg, $0.reps) < ($1.weightKg, $1.reps) }) else {
            return "son yaptıklarından"
        }
        let kilo = enIyi.weightKg > 0 ? "\(enIyi.weightKg.formatted(.number.precision(.fractionLength(0...1)))) kg × " : ""
        return "geçen sefer \(kilo)\(enIyi.reps)\(kilo.isEmpty ? " tekrar" : "") · \(setler.count) set"
    }

    // MARK: - Başlık
    private var baslik: some View {
        let (alt, ust) = gunMetni
        return HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(alt)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.ftTextSecondary)
                Text(ust)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.ftText)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.top, 6)
            Spacer(minLength: 8)
            AyarDugmesi(etiket: "Programlar ve şablonlar", eylem: onPrograms)
                .frame(width: 44, height: 44)
            okDugmesi("chevron.left", etiket: "Önceki gün", kapali: false) { gunDegistir(gun - 1) }
            okDugmesi("chevron.right", etiket: "Sonraki gün", kapali: bugunMu) { gunDegistir(gun + 1) }
                .padding(.trailing, -12)
        }
        .frame(minHeight: 74, alignment: .top)
    }

    private var gunMetni: (String, String) {
        let tr = Locale(identifier: "tr_TR")
        let gunAy = tarih.formatted(.dateTime.day().month(.wide).locale(tr))
        let haftaGunu = tarih.formatted(.dateTime.weekday(.wide).locale(tr))
        switch gun {
        case 0: return ("\(haftaGunu), \(gunAy)", "Bugün")
        case -1: return ("\(haftaGunu), \(gunAy)", "Dün")
        default: return (gunAy, haftaGunu)
        }
    }

    private func okDugmesi(_ simge: String, etiket: String, kapali: Bool, eylem: @escaping () -> Void) -> some View {
        Button(action: eylem) {
            Image(systemName: simge)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(KlasikRenk.vurgu)
                .frame(width: 44, height: 44)
        }
        .disabled(kapali)
        .opacity(kapali ? 0.3 : 1)
        .accessibilityLabel(etiket)
    }

    private func gunDegistir(_ yeni: Int) {
        Haptics.selection()
        gun = min(yeni, 0)
        duzenlenen = nil
        if gun == 0 { hazirla() } else { acik = nil }
    }

    // MARK: - İlerleme
    private func ilerleme(_ liste: [LiveExercise]) -> some View {
        let yapilan = liste.reduce(0) { $0 + ($1.exercise.mode == .sets ? $1.sets.filter(\.isDone).count : ($1.isDurationDone ? 1 : 0)) }
        let toplam = liste.reduce(0) { $0 + ($1.exercise.mode == .sets ? $1.sets.count : 1) }
        let oran = toplam > 0 ? Double(yapilan) / Double(toplam) : 0
        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    FircaCizgiSekli(kalinlik: 0.9, tohum: 2)
                        .fill(KlasikRenk.soluk.opacity(0.4))
                    FircaCizgiSekli(kalinlik: 2.2, tohum: 3)
                        .fill(KlasikRenk.tik.opacity(0.85))
                        .frame(width: max(geo.size.width * oran, oran > 0 ? 4 : 0))
                }
            }
            .frame(height: 6)
            .animation(.easeOut(duration: 0.3), value: oran)
            Text(bugunMu ? "\(yapilan) / \(toplam) set" : "\(yapilan) set")
                .font(.system(size: 12))
                .foregroundStyle(Color.ftTextSecondary)
        }
        .padding(.top, 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(yapilan) / \(toplam) set tamamlandı")
    }

    // MARK: - Boş gün
    private var bosGun: some View {
        var dinlenme = !bugunMu
        if case .rest = plan { dinlenme = true }
        return VStack(spacing: 0) {
            HilalSekli()
                .fill(Color(hex: "#C9AE80").opacity(0.45))
                .overlay(HilalSekli().stroke(KlasikRenk.soluk, lineWidth: 0.7))
                .frame(width: 64, height: 64)
                .murekkepGolgesi()
                .accessibilityHidden(true)
            Text(bugunMu ? (dinlenme ? "Bugün dinlenme günü" : "Bugün için plan yok") : "Dinlenme günüydü")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.ftText)
                .padding(.top, 14)
            if dinlenme {
                Text(bugunMu ? "Kediler bile bugün dinleniyor." : "Kediler bile bugün dinlendi.")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.ftTextSecondary)
                    .padding(.top, 4)
            }
            if bugunMu {
                Button(dinlenme ? "Yine de antrenman ekle" : "Egzersiz ekle") { ekleme = .ekle }
                    .font(.system(size: 15))
                    .foregroundStyle(KlasikRenk.vurgu)
                    .frame(minHeight: 44)
                    .padding(.top, 8)
            } else {
                bugunuDon.padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity)
        .multilineTextAlignment(.center)
        .padding(.top, 90)
    }

    private var bugunuDon: some View {
        Button("Bugüne dön") { gunDegistir(0) }
            .font(.system(size: 15))
            .foregroundStyle(KlasikRenk.vurgu)
            .frame(minHeight: 44)
    }

    private func ekleDugmesi(_ metin: String, eylem: @escaping () -> Void) -> some View {
        Button(action: eylem) {
            HStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                Text(metin).font(.system(size: 15))
            }
            .foregroundStyle(KlasikRenk.vurgu)
            .frame(minHeight: 44)
        }
    }
}

// MARK: - Egzersiz satırı
private struct EgzersizSatiri: View {
    @Environment(LiveWorkoutViewModel.self) private var live
    let item: LiveExercise
    let index: Int
    let sayi: Int
    /// Geçmiş gün: yalnız görüntüleme.
    let salt: Bool
    let acik: Bool
    @Binding var duzenlenen: SetAlani?
    let onAc: () -> Void
    let onDegistir: () -> Void
    @State private var menuAcik = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if acik { acikHal } else { kapaliHal }
            FircaCizgiSekli(kalinlik: 0.7, tohum: index + 11)
                .fill(KlasikRenk.soluk.opacity(0.4))
                .frame(height: 4)
                .padding(.top, 6)
        }
    }

    private var kapaliHal: some View {
        Button(action: onAc) {
            HStack(spacing: 12) {
                FircaTik(yapildi: item.isComplete, boyut: 26)
                Text(item.exercise.name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(item.isComplete ? Color.ftTextSecondary : Color.ftText)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.exercise.name), \(item.isComplete ? "tamamlandı" : (item.sets.contains(where: \.isDone) ? "yarım kaldı" : "başlanmadı"))")
        .accessibilityHint("Setleri açar")
    }

    private var acikHal: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                Button(action: onAc) {
                    Text(item.exercise.name)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.ftText)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Küçültür")
                if !salt { menu }
            }
            .padding(.top, 2)

            VStack(spacing: 0) {
                if item.exercise.mode == .sets {
                    let sira: Int? = salt ? nil : item.sets.firstIndex(where: { !$0.isDone })
                    ForEach(Array(item.sets.enumerated()), id: \.element.id) { j, set in
                        SetSatiri(exerciseID: item.id, no: j + 1, set: set, sira: sira == j, salt: salt, duzenlenen: $duzenlenen)
                    }
                } else {
                    SureSatiri(item: item, salt: salt, duzenlenen: $duzenlenen)
                }
            }
            .padding(.top, 4)

            if !salt && item.exercise.mode == .sets && item.sets.count < LiveWorkoutViewModel.maxSetsPerExercise {
                Button {
                    duzenlenen = nil
                    live.addSet(exerciseID: item.id)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus").font(.system(size: 12, weight: .semibold))
                        Text("Set ekle").font(.system(size: 14))
                    }
                    .foregroundStyle(KlasikRenk.vurgu)
                    .frame(minHeight: 40)
                }
            }
        }
    }

    /// Egzersiz seçenekleri: sistem menüsü yerine koyu kan kırmızısı, opak açılır pencere (tuval Tur 9).
    private var menu: some View {
        Button {
            Haptics.selection()
            menuAcik = true
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(KlasikRenk.vurgu)
                .frame(width: 44, height: 44)
        }
        .padding(.trailing, -12)
        .accessibilityLabel("Egzersiz seçenekleri")
        .popover(isPresented: $menuAcik, arrowEdge: .top) {
            KanKirmizisiMenu(secenekler: [
                .init(baslik: "Başka egzersizle değiştir", eylem: onDegistir),
                .init(baslik: "Yukarı taşı", etkin: index > 0) { live.moveExercise(id: item.id, by: -1) },
                .init(baslik: "Aşağı taşı", etkin: index < sayi - 1) { live.moveExercise(id: item.id, by: 1) },
                .init(baslik: "Bugünden çıkar", yikici: true) { live.removeExercise(id: item.id) }
            ]) { menuAcik = false }
            .presentationCompactAdaptation(.popover)
            .presentationBackground(KanKirmizisiMenu.zemin)
        }
    }
}

/// Opak, koyu kan kırmızısı seçenek listesi (sistem menüsünün rengi değiştirilemediği için).
struct KanKirmizisiMenu: View {
    struct Secenek: Identifiable {
        let id = UUID()
        var baslik: String
        var etkin = true
        var yikici = false
        var eylem: () -> Void
    }

    static let zemin = Color(hex: "#5A1016")
    private static let yazi = Color(hex: "#F3E6DC")
    private static let yikiciYazi = Color(hex: "#F2B2AC")

    let secenekler: [Secenek]
    let kapat: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(secenekler.enumerated()), id: \.element.id) { index, secenek in
                if index > 0 {
                    Rectangle().fill(Self.yazi.opacity(0.16)).frame(height: 1).padding(.horizontal, 14)
                }
                Button {
                    kapat()
                    secenek.eylem()
                } label: {
                    Text(secenek.baslik)
                        .font(.system(size: 16, weight: secenek.yikici ? .semibold : .regular))
                        .foregroundStyle(secenek.yikici ? Self.yikiciYazi : Self.yazi)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .padding(.horizontal, 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!secenek.etkin)
                .opacity(secenek.etkin ? 1 : 0.4)
            }
        }
        .frame(width: 270)
        .background(Self.zemin)
    }
}

/// Hangi setin hangi değeri düzenleniyor (kilo ve tekrar ± ayrı ayrı açılır).
private struct SetAlani: Equatable {
    let id: UUID
    let kilo: Bool
}

private enum EklemeHedefi: Identifiable {
    case ekle
    case degistir(UUID)

    var id: String {
        switch self {
        case .ekle: return "ekle"
        case .degistir(let id): return id.uuidString
        }
    }

    var baslik: String {
        switch self {
        case .ekle: return "Egzersiz ekle"
        case .degistir: return "Yerine koy"
        }
    }
}

// MARK: - Set satırı: no · kg × tekrar · fırça tik
private struct SetSatiri: View {
    @Environment(LiveWorkoutViewModel.self) private var live
    let exerciseID: UUID
    let no: Int
    let set: LiveSet
    let sira: Bool
    let salt: Bool
    @Binding var duzenlenen: SetAlani?

    private var kiloAcik: Bool { duzenlenen == SetAlani(id: set.id, kilo: true) }
    private var tekrarAcik: Bool { duzenlenen == SetAlani(id: set.id, kilo: false) }

    var body: some View {
        HStack(spacing: 0) {
            Text("\(no)")
                .font(.system(size: 14, weight: sira ? .bold : .regular))
                .foregroundStyle(sira ? KlasikRenk.vurgu : Color.ftTextSecondary)
                .frame(width: 24, alignment: .leading)
                .accessibilityHidden(true)

            Group {
                if kiloAcik {
                    ArtiEksi(etiket: "Kilo", azalt: { degistir(kilo: -LiveWorkoutViewModel.weightStep) }, artir: { degistir(kilo: LiveWorkoutViewModel.weightStep) }) {
                        DegerBirim(deger: kiloMetni, birim: "kg", boy: 20)
                    }
                } else {
                    Button { ac(kilo: true) } label: {
                        DegerBirim(deger: kiloMetni, birim: "kg", boy: 20).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(salt)
                    .accessibilityLabel("Set \(no) kilo \(kiloMetni)")
                    .accessibilityHint(salt ? "" : "Değiştirmek için dokun")
                }
            }
            .frame(width: 134)

            Text("×")
                .font(.system(size: 14))
                .foregroundStyle(Color.ftTextSecondary)
                .frame(width: 16)
                .accessibilityHidden(true)

            Group {
                if tekrarAcik {
                    ArtiEksi(etiket: "Tekrar", azalt: { degistir(tekrar: -1) }, artir: { degistir(tekrar: 1) }) {
                        DegerBirim(deger: "\(set.reps)", boy: 20)
                    }
                } else {
                    Button { ac(kilo: false) } label: {
                        DegerBirim(deger: "\(set.reps)", boy: 20).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(salt)
                    .accessibilityLabel("Set \(no) tekrar \(set.reps)")
                    .accessibilityHint(salt ? "" : "Değiştirmek için dokun")
                }
            }
            .frame(width: 100)

            Spacer(minLength: 0)

            Button {
                duzenlenen = nil
                live.toggleSet(exerciseID: exerciseID, setID: set.id)
            } label: {
                FircaTik(yapildi: set.isDone, sira: sira, boyut: 32)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(salt)
            .accessibilityLabel(set.isDone ? "Set \(no) tamamlandı" : "Set \(no) tamamla")
        }
        .frame(height: kiloAcik || tekrarAcik ? 52 : 46)
        .animation(.easeOut(duration: 0.15), value: duzenlenen)
    }

    private var kiloMetni: String {
        self.set.weightKg.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "tr_TR")))
    }

    private func ac(kilo: Bool) {
        let alan = SetAlani(id: set.id, kilo: kilo)
        duzenlenen = duzenlenen == alan ? nil : alan
    }

    private func degistir(kilo: Double = 0, tekrar: Int = 0) {
        Haptics.selection()
        if kilo != 0 { live.updateSet(exerciseID: exerciseID, setID: set.id, weightKg: set.weightKg + kilo) }
        if tekrar != 0 { live.updateSet(exerciseID: exerciseID, setID: set.id, reps: set.reps + tekrar) }
    }
}

/// Süre modundaki egzersiz: "20 dk" · fırça tik; süreye dokununca ± (5 dk).
private struct SureSatiri: View {
    @Environment(LiveWorkoutViewModel.self) private var live
    let item: LiveExercise
    let salt: Bool
    @Binding var duzenlenen: SetAlani?

    private var acik: Bool { duzenlenen == SetAlani(id: item.id, kilo: false) }

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if acik {
                    ArtiEksi(etiket: "Süre", azalt: { degistir(-5) }, artir: { degistir(5) }) {
                        DegerBirim(deger: "\(Int(item.durationMinutes))", birim: "dk", boy: 20)
                    }
                } else {
                    Button { duzenlenen = acik ? nil : SetAlani(id: item.id, kilo: false) } label: {
                        DegerBirim(deger: "\(Int(item.durationMinutes))", birim: "dk", boy: 20)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .disabled(salt)
                    .accessibilityLabel("Süre \(Int(item.durationMinutes)) dakika")
                }
            }
            .frame(width: 158, alignment: .leading)
            Spacer(minLength: 0)
            Button {
                duzenlenen = nil
                live.toggleDuration(exerciseID: item.id)
            } label: {
                FircaTik(yapildi: item.isDurationDone, sira: !salt && !item.isDurationDone, boyut: 32)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(salt)
            .accessibilityLabel(item.isDurationDone ? "Tamamlandı" : "Tamamla")
        }
        .frame(height: acik ? 52 : 46)
    }

    private func degistir(_ dakika: Double) {
        Haptics.selection()
        live.updateDuration(exerciseID: item.id, minutes: item.durationMinutes + dakika)
    }
}

// MARK: - Küçük parçalar

/// Değerin iki yanında ince çizgili − / + halkaları.
private struct ArtiEksi<Deger: View>: View {
    let etiket: String
    let azalt: () -> Void
    let artir: () -> Void
    @ViewBuilder let deger: () -> Deger

    var body: some View {
        HStack(spacing: 0) {
            halka(arti: false, eylem: azalt).accessibilityLabel("\(etiket) azalt")
            deger().frame(maxWidth: .infinity)
            halka(arti: true, eylem: artir).accessibilityLabel("\(etiket) artır")
        }
    }

    private func halka(arti: Bool, eylem: @escaping () -> Void) -> some View {
        Button(action: eylem) {
            ZStack {
                Circle().stroke(KlasikRenk.kontur, lineWidth: 1).frame(width: 22, height: 22)
                Rectangle().fill(Color.ftText).frame(width: 9, height: 1.5)
                if arti { Rectangle().fill(Color.ftText).frame(width: 1.5, height: 9) }
            }
            .frame(width: 36, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Fırça tik: yapılınca suluboya halka + tik (gölgeli), değilse noktalı halka (sıradaki set vurgulu).
struct FircaTik: View {
    let yapildi: Bool
    var sira = false
    var boyut: CGFloat = 32

    var body: some View {
        Group {
            if yapildi {
                Canvas { ctx, size in
                    let k = size.width / 32
                    let merkez = CGPoint(x: size.width / 2, y: size.height / 2)
                    ctx.fill(Firca.halka(merkez: merkez, r: 12.3 * k, ilerleme: 1, o: Firca.Ayar(w: 5.2 * k, tohum: 5)),
                             with: .color(KlasikRenk.tik.opacity(0.85)))
                    var tik = Path()
                    tik.move(to: CGPoint(x: 11 * k, y: 16.5 * k))
                    tik.addLine(to: CGPoint(x: 14.5 * k, y: 20 * k))
                    tik.addLine(to: CGPoint(x: 21 * k, y: 12.5 * k))
                    ctx.stroke(tik, with: .color(KlasikRenk.tikKoyu), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                }
                .murekkepGolgesi(hafif: true)
            } else {
                Circle()
                    .inset(by: boyut * 0.11)
                    .stroke(sira ? KlasikRenk.vurgu : KlasikRenk.soluk.opacity(0.75),
                            style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [1.5, 3]))
            }
        }
        .frame(width: boyut, height: boyut)
        .animation(.easeOut(duration: 0.2), value: yapildi)
    }
}

/// Dinlenme günü hilali.
private struct HilalSekli: Shape {
    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) * 0.36
        let merkez = CGPoint(x: rect.midX - r * 0.1, y: rect.midY + r * 0.05)
        let dis = Path(ellipseIn: CGRect(x: merkez.x - r, y: merkez.y - r, width: 2 * r, height: 2 * r))
        let ic = Path(ellipseIn: CGRect(x: merkez.x - r * 0.45, y: merkez.y - r * 1.15, width: 1.7 * r, height: 1.7 * r))
        return dis.subtracting(ic)
    }
}
