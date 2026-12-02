import SwiftUI
import SwiftData

/// Egzersiz ekleme önerisi: genelde son yaptıklarından, henüz bugüne eklenmemiş olanlar.
struct ExerciseSuggestion: Identifiable {
    let template: ExerciseTemplate
    /// "geçen sefer 60 kg × 10 · 4 set" gibi.
    let detay: String
    var id: String { template.key }
}

/// Egzersiz ekle (klasik tasarım, 2026-12-02; tuval Tur 9 · X2a): en üstte tek büyük "Sıradaki" önerisi,
/// altında birkaç öneri daha; arama ya da kategori seçilince tüm liste. Kartsız, kâğıt zeminde.
struct ExercisePickerView: View {
    let viewModel: ExerciseViewModel
    /// Arama boşken öneri yoksa "Son yaptıkların" olarak gösterilir.
    var recent: [ExerciseTemplate] = []
    /// En üstte büyük gösterilen öneriler (ilk öğe "Sıradaki").
    var suggestions: [ExerciseSuggestion] = []
    var title = "Egzersiz seç"
    let onSelect: (ExerciseTemplate) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var category: ExerciseCategory?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                baslik
                if let ownerID = viewModel.currentUserID {
                    PickerList(
                        ownerID: ownerID,
                        searchText: $searchText,
                        category: $category,
                        viewModel: viewModel,
                        recent: recent,
                        suggestions: suggestions,
                        onSelect: { template in
                            Haptics.selection()
                            onSelect(template)
                            dismiss()
                        }
                    )
                } else {
                    ProgressView().frame(maxHeight: .infinity)
                }
            }
            .ftScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .tint(KlasikRenk.vurgu)
        }
        .presentationBackground { ThemeBackground() }
    }

    private var baslik: some View {
        ZStack {
            Text(title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.ftText)
            HStack {
                Button("Kapat") { dismiss() }
                    .font(.system(size: 17))
                    .foregroundStyle(KlasikRenk.vurgu)
                    .frame(minHeight: 44)
                Spacer()
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 58)
        .padding(.top, 6)
    }
}

private struct PickerList: View {
    @Query private var custom: [Exercise]

    @Binding var searchText: String
    @Binding var category: ExerciseCategory?
    let viewModel: ExerciseViewModel
    let recent: [ExerciseTemplate]
    let suggestions: [ExerciseSuggestion]
    let onSelect: (ExerciseTemplate) -> Void
    @FocusState private var aramada: Bool

    init(
        ownerID: String,
        searchText: Binding<String>,
        category: Binding<ExerciseCategory?>,
        viewModel: ExerciseViewModel,
        recent: [ExerciseTemplate],
        suggestions: [ExerciseSuggestion],
        onSelect: @escaping (ExerciseTemplate) -> Void
    ) {
        _custom = Query(filter: #Predicate<Exercise> { $0.ownerID == ownerID }, sort: \.name)
        _searchText = searchText
        _category = category
        self.viewModel = viewModel
        self.recent = recent
        self.suggestions = suggestions
        self.onSelect = onSelect
    }

    private var aramaYok: Bool { searchText.trimmed.isEmpty && category == nil }

    private func matches(_ template: ExerciseTemplate) -> Bool {
        let query = searchText.trimmed
        let matchesCategory = category.map { $0 == template.category } ?? true
        let matchesSearch = query.isEmpty || template.name.localizedCaseInsensitiveContains(query)
        return matchesCategory && matchesSearch
    }

    var body: some View {
        let mine = custom.filter { matches($0.template) }
        let library = ExerciseLibrary.presets.filter(matches)

        KlasikAyarKaydirma {
            if aramaYok, let ilk = suggestions.first {
                siradaki(ilk)
                if suggestions.count > 1 {
                    AyarBolumu(metin: "Başka öneriler")
                    ForEach(suggestions.dropFirst().prefix(3)) { oneri in
                        satir(oneri.template, alt: oneri.detay)
                    }
                }
                AyarAyiraci(tohum: 41)
            }

            arama
                .padding(.top, aramaYok && !suggestions.isEmpty ? 18 : 4)
            ScrollView(.horizontal) {
                KlasikSekmeler(
                    secenekler: [(ExerciseCategory?.none, "Hepsi")] + ExerciseCategory.allCases.map { (Optional($0), $0.title) },
                    secili: $category,
                    renk: KlasikRenk.vurgu
                )
            }
            .scrollIndicators(.hidden)
            .padding(.top, 10)

            if aramaYok && suggestions.isEmpty && !recent.isEmpty {
                AyarBolumu(metin: "Son yaptıkların")
                ForEach(recent) { satir($0) }
            }

            if !mine.isEmpty {
                AyarBolumu(metin: "Özel egzersizlerim")
                ForEach(mine) { exercise in
                    satir(exercise.template)
                        .contextMenu {
                            Button(role: .destructive) {
                                viewModel.deleteCustomExercise(exercise)
                            } label: {
                                Label("Sil", systemImage: "trash")
                            }
                        }
                }
            }

            if !library.isEmpty {
                AyarBolumu(metin: aramaYok ? "Bütün egzersizler" : "Sonuçlar")
                ForEach(library) { satir($0) }
            }

            if mine.isEmpty && library.isEmpty {
                Text("“\(searchText.trimmed)” adında egzersiz yok.")
                    .font(.system(size: 15))
                    .foregroundStyle(Color.ftTextSecondary)
                    .padding(.top, 16)
            }

            NavigationLink {
                CreateExerciseView(viewModel: viewModel, onCreated: onSelect)
            } label: {
                AyarGecisSatiri(baslik: "Kendi egzersizini yaz", renk: KlasikRenk.vurgu)
            }
            .buttonStyle(.plain)
            .padding(.top, 14)
        }
    }

    // MARK: Parçalar

    /// Tek büyük öneri: simge, ad, geçen sefer, Ekle.
    private func siradaki(_ oneri: ExerciseSuggestion) -> some View {
        let t = oneri.template
        return VStack(spacing: 0) {
            Text("SIRADAKİ")
                .font(.system(size: 12.5, weight: .semibold))
                .tracking(1.2)
                .foregroundStyle(KlasikRenk.eksen)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                onSelect(t)
            } label: {
                VStack(spacing: 0) {
                    KalemHalkaliSimge(simge: t.category.systemImage, renk: t.category.tint, boy: 92)
                        .murekkepGolgesi(hafif: true)
                    Text(t.name)
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(Color.ftText)
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)
                    Text(oneri.detay)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.ftTextSecondary)
                        .padding(.top, 2)
                    HStack(spacing: 6) {
                        KlasikSimgeDugmesi(simge: .ekle, etiket: "\(t.name) ekle") {}
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        Text("Ekle").font(.system(size: 17, weight: .semibold)).foregroundStyle(KlasikRenk.vurgu)
                    }
                    .padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sıradaki: \(t.name), \(oneri.detay)")
            .accessibilityHint("Antrenmana ekler")
            .accessibilityAddTraits(.isButton)
            .padding(.top, 10)
        }
    }

    private var arama: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(KlasikRenk.eksen)
            TextField("Egzersiz ara", text: $searchText)
                .focused($aramada)
                .autocorrectionDisabled()
                .foregroundStyle(Color.ftText)
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(KlasikRenk.soluk)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Aramayı temizle")
            }
        }
        .font(.system(size: 17))
        .frame(minHeight: 46)
        .overlay(alignment: .bottom) {
            FircaCizgiSekli(kalinlik: 1, tohum: 261).fill(KlasikRenk.tik.opacity(0.7)).frame(height: 4)
        }
    }

    /// Kartsız satır: kalem çemberli simge, ad, alt bilgi, rehber, ekle.
    private func satir(_ template: ExerciseTemplate, alt: String? = nil) -> some View {
        HStack(spacing: 12) {
            Button {
                onSelect(template)
            } label: {
                HStack(spacing: 12) {
                    KalemHalkaliSimge(simge: template.category.systemImage, renk: template.category.tint, boy: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color.ftText)
                        Text(alt ?? "\(template.category.title) · \(template.mode.title.lowercased())")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.ftTextSecondary)
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Antrenmana ekler")

            // Rehber ayrı: dokunuş "ekle" ile karışmasın.
            ExerciseGuideButton(key: template.key, name: template.name, category: template.category)
            KlasikSimgeDugmesi(simge: .ekle, etiket: "\(template.name) ekle") { onSelect(template) }
                .padding(.trailing, -6)
        }
        .frame(minHeight: 60)
    }
}

// MARK: - Özel egzersiz oluşturma
struct CreateExerciseView: View {
    let viewModel: ExerciseViewModel
    let onCreated: (ExerciseTemplate) -> Void

    @State private var name = ""
    @State private var category: ExerciseCategory = .strength
    @State private var mode: TrackingMode = .sets
    @State private var intensity: ExerciseIntensity = .moderate
    @State private var errorMessage: String?

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    var body: some View {
        Form {
            Section("Egzersiz") {
                TextField("Ad", text: $name)
                    .textInputAutocapitalization(.sentences)

                Picker("Kategori", selection: $category) {
                    ForEach(ExerciseCategory.allCases) { item in
                        Label(item.title, systemImage: item.systemImage).tag(item)
                    }
                }
            }

            Section {
                Picker("Takip şekli", selection: $mode) {
                    ForEach(TrackingMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Nasıl takip edilsin?")
            } footer: {
                Text(mode == .sets
                     ? "Her set için tekrar sayısı ve ağırlık girersin."
                     : "Yalnızca süreyi girersin.")
            }

            Section {
                Picker("Yoğunluk", selection: $intensity) {
                    ForEach(ExerciseIntensity.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Yoğunluk")
            } footer: {
                Text("Yakılan kalori tahmininde kullanılır.")
            }
        }
        .scrollContentBackground(.hidden)
        .ftScreenBackground()
        .navigationTitle("Yeni Egzersiz")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet") { save() }
                    .fontWeight(.semibold)
                    .disabled(name.trimmed.count < 2)
            }
        }
        .alert("Kaydedilemedi", isPresented: errorBinding) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func save() {
        do {
            let template = try viewModel.createCustomExercise(
                name: name,
                category: category,
                mode: mode,
                intensity: intensity
            )
            onCreated(template)
        } catch {
            errorMessage = AppError.map(error).errorDescription
            Haptics.error()
        }
    }
}
