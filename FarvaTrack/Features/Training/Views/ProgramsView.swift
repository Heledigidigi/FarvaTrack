import SwiftUI
import SwiftData

/// Programlar, şablonlar ve hazır programlar.
struct ProgramsView: View {
    @Environment(AuthViewModel.self) private var auth
    let training: TrainingViewModel
    let exerciseViewModel: ExerciseViewModel

    var body: some View {
        Group {
            if let user = auth.currentUser {
                ProgramsContent(ownerID: user.id, training: training, exerciseViewModel: exerciseViewModel)
            } else {
                ProgressView()
            }
        }
        .klasikEkran("Programlar")
        .alert("Bir sorun oluştu", isPresented: Binding(get: { training.hasError }, set: { training.hasError = $0 })) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(training.errorMessage ?? "")
        }
    }
}

struct TemplateEditorTarget: Identifiable {
    let template: WorkoutTemplate?
    let id = UUID()
}

struct ProgramEditorTarget: Identifiable {
    let program: TrainingProgram?
    let id = UUID()
}

private struct ProgramsContent: View {
    @Query private var programs: [TrainingProgram]
    @Query private var templates: [WorkoutTemplate]
    let training: TrainingViewModel
    let exerciseViewModel: ExerciseViewModel

    @State private var templateEditor: TemplateEditorTarget?
    @State private var programEditor: ProgramEditorTarget?
    @State private var presetToAdopt: PresetProgram?
    @State private var programToDelete: TrainingProgram?
    @State private var templateToDelete: WorkoutTemplate?

    init(ownerID: String, training: TrainingViewModel, exerciseViewModel: ExerciseViewModel) {
        _programs = Query(filter: #Predicate<TrainingProgram> { $0.ownerID == ownerID }, sort: \.createdAt)
        _templates = Query(filter: #Predicate<WorkoutTemplate> { $0.ownerID == ownerID }, sort: \.name)
        self.training = training
        self.exerciseViewModel = exerciseViewModel
    }

    private var templateNames: [String: String] {
        Dictionary(templates.map { ($0.id.uuidString, $0.name) }, uniquingKeysWith: { first, _ in first })
    }

    /// Alttaki mürekkep bağlantılarıyla açılan bölüm.
    private enum Bolum: Hashable { case programlar, sablonlar, hazirlar }
    @State private var bolum: Bolum?
    @State private var seciliGun: Int?

    private var aktif: TrainingProgram? { programs.first(where: \.isActive) }

    /// Şeritteki günler: haftalıkta Pzt–Paz, dönüşümlüde sıra numarası. `sablon` boşsa dinlenme.
    private func gunler(_ program: TrainingProgram) -> [(ad: String, uzunAd: String, sablon: String)] {
        switch program.kind {
        case .weekly:
            let hafta = TrainingProgram.normalizedWeek(program.weekdayTemplateIDs)
            return (0..<7).map { (ProgramPlanner.weekdayShortNames[$0], ProgramPlanner.weekdayNames[$0], hafta[$0]) }
        case .rotation:
            return program.rotationTemplateIDs.enumerated().map { ("\($0.offset + 1).", "\($0.offset + 1). gün", $0.element) }
        }
    }

    /// Bugünün şeritteki yeri (haftalıkta bugünün günü, dönüşümlüde ilk gün).
    private func bugunIndex(_ program: TrainingProgram) -> Int {
        program.kind == .weekly ? (Calendar.current.component(.weekday, from: .now) + 5) % 7 : 0
    }

    /// Programlar (klasik tasarım, 2026-12-02; tuval Tur 9 · 1c): aktif programın haftası; bir güne dokununca
    /// o günün egzersizleri altta açılır. Programlar, şablonlar ve hazır programlar alttaki bağlantılarla aynı sayfada açılır.
    var body: some View {
        KlasikAyarKaydirma {
            if let program = aktif {
                aktifOzet(program)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Aktif program yok")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(Color.ftText)
                    AyarDipnotu(metin: "Programlardan birini aktif yap ya da hazır bir program ekle. Program olmadan da serbest antrenman ekleyebilirsin.")
                }
                .padding(.top, 4)
            }

            AyarAyiraci(tohum: 51)
            bolumBaglantilari
                .padding(.top, 10)

            switch bolum ?? (aktif == nil ? .programlar : nil) {
            case .programlar: programlarBolumu
            case .sablonlar: sablonlarBolumu
            case .hazirlar: hazirlarBolumu
            case nil: EmptyView()
            }
        }
        .animation(.easeInOut(duration: 0.2), value: bolum)
        .animation(.easeInOut(duration: 0.2), value: seciliGun)
        .sheet(item: $templateEditor) { target in
            TemplateEditorView(training: training, exerciseViewModel: exerciseViewModel, template: target.template)
        }
        .sheet(item: $programEditor) { target in
            ProgramEditorView(training: training, templates: templates, program: target.program)
        }
        .confirmationDialog(
            presetToAdopt.map { "\($0.name) hesabına eklensin mi?" } ?? "",
            isPresented: Binding(get: { presetToAdopt != nil }, set: { if !$0 { presetToAdopt = nil } }),
            titleVisibility: .visible,
            presenting: presetToAdopt
        ) { preset in
            Button("Ekle ve aktif yap") {
                do { try training.adopt(preset) } catch { training.errorMessage = AppError.map(error).errorDescription }
            }
            Button("Vazgeç", role: .cancel) {}
        } message: { preset in
            Text("\(preset.days.count) şablon oluşturulur; ağırlıkları ve egzersizleri sonra düzenleyebilirsin.")
        }
        .confirmationDialog(
            "Program silinsin mi?",
            isPresented: Binding(get: { programToDelete != nil }, set: { if !$0 { programToDelete = nil } }),
            titleVisibility: .visible,
            presenting: programToDelete
        ) { program in
            Button("Sil", role: .destructive) { training.deleteProgram(program) }
        } message: { _ in
            Text("Şablonların ve geçmiş antrenmanların silinmez.")
        }
        .confirmationDialog(
            "Şablon silinsin mi?",
            isPresented: Binding(get: { templateToDelete != nil }, set: { if !$0 { templateToDelete = nil } }),
            titleVisibility: .visible,
            presenting: templateToDelete
        ) { template in
            Button("Sil", role: .destructive) { training.deleteTemplate(template) }
        } message: { _ in
            Text("Bu şablonu kullanan programlardan da çıkarılır. Geçmiş antrenmanların silinmez.")
        }
    }

    // MARK: - Aktif program

    private func aktifOzet(_ program: TrainingProgram) -> some View {
        let liste = gunler(program)
        let bugun = bugunIndex(program)
        let secili = min(seciliGun ?? bugun, max(liste.count - 1, 0))
        return VStack(alignment: .leading, spacing: 0) {
            Text("Aktif program")
                .font(.system(size: 13))
                .foregroundStyle(KlasikRenk.eksen)
            HStack(alignment: .firstTextBaseline) {
                Text(program.name)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.ftText)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button("Düzenle") { programEditor = ProgramEditorTarget(program: program) }
                    .font(.system(size: 15))
                    .foregroundStyle(KlasikRenk.vurgu)
                    .frame(minHeight: 44)
            }
            Text(program.kind.title)
                .font(.system(size: 13.5))
                .foregroundStyle(Color.ftTextSecondary)

            if !liste.isEmpty {
                HStack(spacing: 0) {
                    ForEach(Array(liste.enumerated()), id: \.offset) { index, gun in
                        gunHucresi(gun, bugun: index == bugun && program.kind == .weekly, secili: index == secili) {
                            Haptics.selection()
                            seciliGun = index
                        }
                    }
                }
                .padding(.top, 22)

                AyarAyiraci(tohum: 52)
                gunListesi(liste[secili])
                    .padding(.top, 12)
            }
        }
    }

    private func gunHucresi(_ gun: (ad: String, uzunAd: String, sablon: String), bugun: Bool, secili: Bool, eylem: @escaping () -> Void) -> some View {
        let dinlenme = gun.sablon.isEmpty
        return Button(action: eylem) {
            VStack(spacing: 6) {
                Text(gun.ad)
                    .font(.system(size: 12.5, weight: bugun || secili ? .bold : .regular))
                    .foregroundStyle(bugun ? KlasikRenk.vurgu : (secili ? Color.ftText : KlasikRenk.eksen))
                KalemHalkaliSimge(simge: dinlenme ? "moon" : "dumbbell",
                                  renk: dinlenme ? KlasikRenk.soluk : KlasikRenk.tik, boy: 34)
                    .opacity(dinlenme ? 0.7 : 1)
                Text(dinlenme ? "dinlen" : (templateNames[gun.sablon] ?? "—"))
                    .font(.system(size: 11))
                    .italic(dinlenme)
                    .foregroundStyle(dinlenme ? KlasikRenk.soluk : Color.ftText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                FircaCizgiSekli(kalinlik: 1.2, tohum: 61)
                    .fill(KlasikRenk.vurgu)
                    .frame(width: 28, height: 4)
                    .opacity(secili ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(gun.uzunAd): \(dinlenme ? "dinlenme" : templateNames[gun.sablon] ?? "")")
        .accessibilityAddTraits(secili ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private func gunListesi(_ gun: (ad: String, uzunAd: String, sablon: String)) -> some View {
        let sablon = templates.first { $0.id.uuidString == gun.sablon }
        Text("\(gun.uzunAd) · \(sablon?.name ?? "dinlenme")".uppercased(with: Locale(identifier: "tr_TR")))
            .font(.system(size: 12.5, weight: .semibold))
            .tracking(1.1)
            .foregroundStyle(KlasikRenk.eksen)
        if let sablon {
            ForEach(sablon.exercises) { egzersiz in
                HStack {
                    Text(egzersiz.name).foregroundStyle(Color.ftText)
                    Spacer(minLength: 8)
                    Text(egzersiz.mode == .duration ? "\(Int(egzersiz.durationMinutes)) dk" : "\(egzersiz.targetSets) × \(egzersiz.targetReps)")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.ftTextSecondary)
                        .monospacedDigit()
                }
                .font(.system(size: 16))
                .frame(minHeight: 36)
            }
            if sablon.exercises.isEmpty {
                AyarDipnotu(metin: "Bu şablonda henüz egzersiz yok.")
            }
        } else {
            AyarDipnotu(metin: "Bugün dinlen; istersen yine de serbest antrenman ekleyebilirsin.")
        }
    }

    // MARK: - Alt bağlantılar

    private var bolumBaglantilari: some View {
        HStack {
            baglanti(.programlar, "Değiştir", "arrow.left.arrow.right")
            Spacer()
            baglanti(.sablonlar, "Şablonlar", "doc.text")
            Spacer()
            baglanti(.hazirlar, "Hazırlar", "star")
        }
    }

    private func baglanti(_ hedef: Bolum, _ ad: String, _ simge: String) -> some View {
        let acik = bolum == hedef
        return Button {
            Haptics.selection()
            bolum = acik ? nil : hedef
        } label: {
            VStack(spacing: 3) {
                Label(ad, systemImage: simge)
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 15, weight: acik ? .semibold : .regular))
                    .foregroundStyle(KlasikRenk.vurgu)
                FircaCizgiSekli(kalinlik: 1, tohum: 71)
                    .fill(KlasikRenk.vurgu)
                    .frame(width: 40, height: 4)
                    .opacity(acik ? 1 : 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(acik ? .isSelected : [])
    }

    // MARK: - Bölümler

    @ViewBuilder
    private var programlarBolumu: some View {
        AyarBolumu(metin: "Programlarım")
        ForEach(programs) { program in
            HStack(spacing: 12) {
                Button {
                    programEditor = ProgramEditorTarget(program: program)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(program.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.ftText)
                        Text(program.kind.title).font(.system(size: 13)).foregroundStyle(Color.ftTextSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button(program.isActive ? "aktif" : "aktif yap") {
                    Haptics.selection()
                    training.setActive(program.isActive ? nil : program)
                }
                .font(.system(size: 14, weight: program.isActive ? .semibold : .regular))
                .foregroundStyle(program.isActive ? KlasikRenk.vurgu : KlasikRenk.eksen)
                .frame(minHeight: 44)
                .accessibilityLabel(program.isActive ? "Aktif program, pasif yapmak için dokun" : "\(program.name) programını aktif yap")
            }
            .frame(minHeight: 56)
            .contextMenu {
                Button(role: .destructive) { programToDelete = program } label: { Label("Sil", systemImage: "trash") }
            }
        }
        AyarEylemSatiri(baslik: "Yeni program") { programEditor = ProgramEditorTarget(program: nil) }
            .disabled(templates.isEmpty)
            .opacity(templates.isEmpty ? 0.45 : 1)
        AyarDipnotu(metin: templates.isEmpty ? "Program oluşturmak için önce bir şablon ekle." : "Aynı anda bir program aktif olur. Silmek için programa basılı tut.")
    }

    @ViewBuilder
    private var sablonlarBolumu: some View {
        AyarBolumu(metin: "Şablonlarım")
        ForEach(templates) { template in
            Button {
                templateEditor = TemplateEditorTarget(template: template)
            } label: {
                AyarGecisSatiri(baslik: template.name, deger: template.summaryText)
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button(role: .destructive) { templateToDelete = template } label: { Label("Sil", systemImage: "trash") }
            }
        }
        AyarEylemSatiri(baslik: "Yeni şablon") { templateEditor = TemplateEditorTarget(template: nil) }
        AyarDipnotu(metin: "Geçmiş bir antrenmanı da detay ekranındaki menüden şablon olarak kaydedebilirsin. Silmek için şablona basılı tut.")
    }

    @ViewBuilder
    private var hazirlarBolumu: some View {
        AyarBolumu(metin: "Hazır programlar")
        ForEach(PresetPrograms.all) { preset in
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(preset.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.ftText)
                        Text(preset.level.lowercased(with: Locale(identifier: "tr_TR")))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(KlasikRenk.tik)
                    }
                    Text(preset.summary).font(.system(size: 13)).foregroundStyle(Color.ftTextSecondary)
                    Text(preset.days.map(\.name).joined(separator: " · "))
                        .font(.system(size: 12.5))
                        .foregroundStyle(KlasikRenk.eksen)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                KlasikSimgeDugmesi(simge: .ekle, etiket: "\(preset.name) programını ekle") { presetToAdopt = preset }
                    .padding(.trailing, -6)
            }
            .padding(.vertical, 8)
        }
    }
}

// MARK: - Şablon düzenleyici
struct TemplateEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let training: TrainingViewModel
    let exerciseViewModel: ExerciseViewModel
    let template: WorkoutTemplate?

    @State private var name: String
    @State private var exercises: [TemplateExercise]
    @State private var showPicker = false
    @State private var error: String?

    init(training: TrainingViewModel, exerciseViewModel: ExerciseViewModel, template: WorkoutTemplate?, initialName: String = "", initialExercises: [TemplateExercise] = []) {
        self.training = training
        self.exerciseViewModel = exerciseViewModel
        self.template = template
        _name = State(initialValue: template?.name ?? initialName)
        _exercises = State(initialValue: template?.exercises ?? initialExercises)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Şablon adı (ör. İtiş Günü)", text: $name)
                }

                Section {
                    ForEach($exercises) { $item in
                        TemplateExerciseRow(item: $item)
                    }
                    .onDelete { exercises.remove(atOffsets: $0) }
                    .onMove { exercises.move(fromOffsets: $0, toOffset: $1) }

                    Button {
                        showPicker = true
                    } label: {
                        Label("Egzersiz ekle", systemImage: "plus.circle.fill")
                    }
                    .disabled(exercises.count >= TrainingViewModel.maxExercises)
                } header: {
                    Text("Egzersizler")
                } footer: {
                    Text("Sıralamak için sağ üstteki Düzenle'ye bas. Ağırlığı boş bırakırsan canlı modda geçen seferki ağırlık kullanılır.")
                }
            }
            .scrollContentBackground(.hidden)
            .ftScreenBackground()
            .navigationTitle(template == nil ? "Yeni Şablon" : "Şablonu Düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { save() }
                        .disabled(exercises.isEmpty || name.trimmed.isEmpty)
                }
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
            }
            .sheet(isPresented: $showPicker) {
                ExercisePickerView(viewModel: exerciseViewModel) { picked in
                    exercises.append(TemplateExercise(template: picked))
                }
            }
            .alert("Kaydedilemedi", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
        }
    }

    private func save() {
        do {
            try training.saveTemplate(name: name, exercises: exercises, editing: template)
            dismiss()
        } catch {
            self.error = AppError.map(error).errorDescription
            Haptics.error()
        }
    }
}

private struct TemplateExerciseRow: View {
    @Binding var item: TemplateExercise

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(item.name, systemImage: item.category.systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(item.category.tint)
                Spacer()
                ExerciseGuideButton(key: item.exerciseKey, name: item.name, category: item.category)
            }

            if item.mode == .sets {
                Stepper(value: $item.targetSets, in: TemplateExercise.setRange) {
                    Text("\(item.targetSets) set").monospacedDigit()
                }
                Stepper(value: $item.targetReps, in: TemplateExercise.repRange) {
                    Text("\(item.targetReps) tekrar").monospacedDigit()
                }
                HStack {
                    Text("Hedef ağırlık")
                    Spacer()
                    TextField("geçen sefer", value: $item.targetWeightKg, format: .number.precision(.fractionLength(0...2)))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 100)
                    Text("kg").foregroundStyle(Color.ftTextSecondary)
                }
                Picker("Dinlenme", selection: $item.restSeconds) {
                    ForEach(TemplateExercise.restOptions, id: \.self) { seconds in
                        Text(seconds < 60 ? "\(seconds) sn" : (seconds % 60 == 0 ? "\(seconds / 60) dk" : "\(seconds / 60) dk \(seconds % 60) sn")).tag(seconds)
                    }
                }
            } else {
                Stepper(value: $item.durationMinutes, in: 1...300, step: 1) {
                    Text("\(Int(item.durationMinutes)) dk").monospacedDigit()
                }
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Program düzenleyici
struct ProgramEditorView: View {
    @Environment(\.dismiss) private var dismiss
    let training: TrainingViewModel
    let templates: [WorkoutTemplate]
    let program: TrainingProgram?

    @State private var name: String
    @State private var kind: ProgramKind
    @State private var weekly: [String]
    @State private var rotation: [String]
    @State private var rotationDays: [Int]
    @State private var activate: Bool
    @State private var error: String?

    init(training: TrainingViewModel, templates: [WorkoutTemplate], program: TrainingProgram?) {
        self.training = training
        self.templates = templates
        self.program = program
        _name = State(initialValue: program?.name ?? "")
        _kind = State(initialValue: program?.kind ?? .weekly)
        _weekly = State(initialValue: TrainingProgram.normalizedWeek(program?.weekdayTemplateIDs ?? []))
        _rotation = State(initialValue: program?.rotationTemplateIDs ?? [])
        _rotationDays = State(initialValue: program?.rotationDays ?? [0, 2, 4])
        _activate = State(initialValue: program?.isActive ?? true)
    }

    private func templateName(_ id: String) -> String {
        templates.first { $0.id.uuidString == id }?.name ?? "Silinmiş şablon"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Program adı", text: $name)
                    Picker("Tür", selection: $kind) {
                        ForEach(ProgramKind.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } footer: {
                    Text(kind.detail)
                }

                switch kind {
                case .weekly:
                    Section("Haftanın günleri") {
                        ForEach(0..<7, id: \.self) { index in
                            Picker(ProgramPlanner.weekdayNames[index], selection: $weekly[index]) {
                                Text("Dinlenme").tag("")
                                ForEach(templates) { Text($0.name).tag($0.id.uuidString) }
                            }
                        }
                    }
                case .rotation:
                    Section {
                        ForEach(Array(rotation.enumerated()), id: \.offset) { index, id in
                            HStack {
                                Text("\(index + 1).").monospacedDigit().foregroundStyle(Color.ftTextSecondary)
                                Text(templateName(id))
                            }
                        }
                        .onDelete { rotation.remove(atOffsets: $0) }
                        .onMove { rotation.move(fromOffsets: $0, toOffset: $1) }

                        Menu {
                            ForEach(templates) { template in
                                Button(template.name) { rotation.append(template.id.uuidString) }
                            }
                        } label: {
                            Label("Döngüye şablon ekle", systemImage: "plus.circle.fill")
                        }
                    } header: {
                        Text("Sıra")
                    } footer: {
                        Text("Her antrenmandan sonra sıradaki şablon önerilir; son şablondan sonra başa döner.")
                    }

                    Section {
                        HStack(spacing: 6) {
                            ForEach(0..<7, id: \.self) { index in
                                let selected = rotationDays.contains(index)
                                Button {
                                    Haptics.selection()
                                    if selected { rotationDays.removeAll { $0 == index } } else { rotationDays.append(index) }
                                } label: {
                                    Text(ProgramPlanner.weekdayShortNames[index])
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(selected ? Color.ftExercise : Color.ftSubtle(0.08), in: Capsule())
                                        .foregroundStyle(selected ? Color.black : Color.ftTextSecondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(ProgramPlanner.weekdayNames[index])
                                .accessibilityAddTraits(selected ? .isSelected : [])
                            }
                        }
                    } header: {
                        Text("Antrenman günleri")
                    } footer: {
                        Text("Haftada \(TrainingProgram.normalizedDays(rotationDays).count) gün. Hatırlatıcı bu günlerde gelir, program uyumu buna göre hesaplanır.")
                    }
                }

                Section {
                    Toggle("Aktif program yap", isOn: $activate)
                }
            }
            .scrollContentBackground(.hidden)
            .ftScreenBackground()
            .navigationTitle(program == nil ? "Yeni Program" : "Programı Düzenle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Vazgeç") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Kaydet") { save() }
                }
                if kind == .rotation {
                    ToolbarItem(placement: .topBarLeading) { EditButton() }
                }
            }
            .alert("Kaydedilemedi", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(error ?? "")
            }
        }
    }

    private func save() {
        do {
            let saved = try training.saveProgram(
                name: name, kind: kind, weekly: weekly, rotation: rotation,
                rotationDays: kind == .rotation ? rotationDays : nil,
                editing: program, activate: activate
            )
            if !activate && saved.isActive { training.setActive(nil) }
            dismiss()
        } catch {
            self.error = AppError.map(error).errorDescription
            Haptics.error()
        }
    }
}
