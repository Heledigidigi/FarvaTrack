import SwiftUI
import SwiftData

/// Yiyecek ekle (klasik tasarım, 2026-12-03): kartsız, kâğıt zeminde. Üstte öğün sekmeleri; altında o öğünde
/// en çok yenenler yana kaydırılır; listede seçili öğüne yakışanlar önde gelir (diğerleri gizlenmez).
struct AddMealView: View {
    let viewModel: NutritionViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var mealType: MealType
    @State private var searchText = ""

    init(viewModel: NutritionViewModel, initialMealType: MealType) {
        self.viewModel = viewModel
        _mealType = State(initialValue: initialMealType)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                baslik
                if let ownerID = viewModel.currentUserID {
                    FoodPickerList(
                        ownerID: ownerID,
                        searchText: $searchText,
                        mealType: $mealType,
                        viewModel: viewModel,
                        onAdded: { dismiss() }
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
            Text("Yiyecek ekle").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.ftText)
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

// MARK: - Liste
private struct FoodPickerList: View {
    @Query private var favorites: [FavoriteFood]
    @Query private var customFoods: [CustomFood]
    @Query private var gecmis: [MealEntry]

    @Binding var searchText: String
    @Binding var mealType: MealType
    let viewModel: NutritionViewModel
    let onAdded: () -> Void
    @FocusState private var aramada: Bool

    init(
        ownerID: String,
        searchText: Binding<String>,
        mealType: Binding<MealType>,
        viewModel: NutritionViewModel,
        onAdded: @escaping () -> Void
    ) {
        _favorites = Query(filter: #Predicate<FavoriteFood> { $0.ownerID == ownerID }, sort: \.name)
        _customFoods = Query(filter: #Predicate<CustomFood> { $0.ownerID == ownerID }, sort: \.name)

        // Sık tercihler için son 90 gün yeter.
        let since = Calendar.current.date(byAdding: .day, value: -90, to: Date.now.startOfDay) ?? .distantPast
        var descriptor = FetchDescriptor<MealEntry>(
            predicate: #Predicate { $0.ownerID == ownerID && $0.date >= since },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        descriptor.fetchLimit = 600
        _gecmis = Query(descriptor)

        _searchText = searchText
        _mealType = mealType
        self.viewModel = viewModel
        self.onAdded = onAdded
    }

    /// Seçili öğüne yakışanlar önde, sonra diğerleri; her grup kendi içinde ada göre.
    private func sirala(_ sablonlar: [FoodTemplate]) -> [FoodTemplate] {
        sablonlar.sorted { a, b in
            let ua = a.ogunler.contains(mealType), ub = b.ogunler.contains(mealType)
            if ua != ub { return ua }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    var body: some View {
        let query = searchText.trimmed
        let hepsi = customFoods.map(\.template) + FoodLibrary.temel
        let liste = sirala(query.isEmpty ? hepsi : hepsi.filter { $0.name.localizedCaseInsensitiveContains(query) })
        let sik = query.isEmpty ? SikTercihler.hesapla(gecmis, ogun: mealType) : []

        KlasikAyarKaydirma {
            ScrollView(.horizontal) {
                KlasikSekmeler(
                    secenekler: MealType.allCases.map { ($0, $0.shortTitle) },
                    secili: $mealType,
                    renk: KlasikRenk.vurgu
                )
            }
            .scrollIndicators(.hidden)
            .padding(.top, 2)

            if !sik.isEmpty {
                AyarBolumu(metin: "Sık tercihlerin")
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(sik) { sikKart($0) }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
            }

            arama
                .padding(.top, sik.isEmpty ? 14 : 22)

            if query.isEmpty && !favorites.isEmpty {
                AyarBolumu(metin: "Favoriler")
                ForEach(favorites.map(\.template)) { satir($0) }
            }

            if query.isEmpty {
                AyarBolumu(metin: "Yiyecekler")
            }
            ForEach(liste) { satir($0) }

            NavigationLink {
                CreateFoodView(viewModel: viewModel, baslangicAdi: query, ogun: mealType)
            } label: {
                AyarGecisSatiri(baslik: "Kendi yiyeceğini yaz", renk: KlasikRenk.vurgu)
            }
            .buttonStyle(.plain)
            .padding(.top, 14)
        }
        .animation(.easeInOut(duration: 0.2), value: mealType)
    }

    // MARK: Parçalar

    private var arama: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(KlasikRenk.eksen)
            TextField("Yiyecek ara", text: $searchText)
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
            FircaCizgiSekli(kalinlik: 1, tohum: 263).fill(KlasikRenk.tik.opacity(0.7)).frame(height: 4)
        }
    }

    /// Yana kaydırılan sık tercih: ad ve kalori, ince mürekkep çerçevede.
    private func sikKart(_ sablon: FoodTemplate) -> some View {
        NavigationLink {
            detay(sablon)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(sablon.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.ftText)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                Text("\(Int(sablon.calories.rounded())) kcal")
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(Color.ftTextSecondary)
            }
            .frame(width: 118, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(KlasikRenk.hedefCizgisi.opacity(0.8), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }

    /// Kartsız satır: ad, porsiyon, kalori. Özel yiyecek basılı tutunca silinir.
    @ViewBuilder
    private func satir(_ sablon: FoodTemplate) -> some View {
        let ozel = sablon.isCustom ? customFoods.first { $0.template.key == sablon.key } : nil
        NavigationLink {
            detay(sablon)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(sablon.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.ftText)
                    Text(sablon.servingLabel)
                        .font(.system(size: 13))
                        .foregroundStyle(Color.ftTextSecondary)
                }
                Spacer(minLength: 8)
                Text("\(Int(sablon.calories.rounded())) kcal")
                    .font(.system(size: 14).monospacedDigit())
                    .foregroundStyle(Color.ftTextSecondary)
                KlasikOk()
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .contextMenu {
            if let ozel {
                Button(role: .destructive) {
                    viewModel.deleteCustomFood(ozel)
                } label: {
                    Label("Sil", systemImage: "trash")
                }
            }
        }
    }

    private func detay(_ sablon: FoodTemplate) -> some View {
        FoodDetailView(
            template: sablon,
            viewModel: viewModel,
            quantity: 1,
            mealType: mealType,
            submitTitle: "Ekle",
            showsMealPicker: false,
            onDelete: nil,
            onSubmit: { quantity, type in
                try viewModel.addMeal(
                    template: sablon, quantity: quantity, mealType: type, day: viewModel.selectedDate
                )
                onAdded()
            }
        )
    }
}

// MARK: - Yiyecek detayı (ekleme ve düzenleme için ortak)
struct FoodDetailView: View {
    let template: FoodTemplate
    let viewModel: NutritionViewModel
    let submitTitle: String
    let showsMealPicker: Bool
    var onDelete: (() -> Void)?
    let onSubmit: (Double, MealType) throws -> Void

    @State private var quantity: Double
    @State private var mealType: MealType
    @State private var errorMessage: String?

    private static let quickAmounts: [Double] = [0.5, 1, 1.5, 2]

    init(
        template: FoodTemplate,
        viewModel: NutritionViewModel,
        quantity: Double,
        mealType: MealType,
        submitTitle: String,
        showsMealPicker: Bool,
        onDelete: (() -> Void)?,
        onSubmit: @escaping (Double, MealType) throws -> Void
    ) {
        self.template = template
        self.viewModel = viewModel
        self.submitTitle = submitTitle
        self.showsMealPicker = showsMealPicker
        self.onDelete = onDelete
        self.onSubmit = onSubmit
        _quantity = State(initialValue: quantity)
        _mealType = State(initialValue: mealType)
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private var quantityText: String {
        quantity.formatted(.number.precision(.fractionLength(0...2)))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(template.name).font(.title2.bold())
                    Text("1 porsiyon = \(template.servingLabel)")
                        .font(.subheadline)
                        .foregroundStyle(Color.ftTextSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                quantityCard
                nutritionCard

                if showsMealPicker {
                    HStack {
                        Text("Öğün").font(.headline)
                        Spacer()
                        Picker("Öğün", selection: $mealType) {
                            ForEach(MealType.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    .cardStyle()
                }

                Button {
                    submit()
                } label: {
                    Text("\(submitTitle) · \(Int((template.calories * quantity).rounded())) kcal")
                }
                .buttonStyle(PrimaryButtonStyle())

                if let onDelete {
                    Button("Kaydı Sil", role: .destructive, action: onDelete)
                        .font(.subheadline.weight(.semibold))
                }
            }
            .padding(Constants.Layout.screenPadding)
        }
        .ftScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let ownerID = viewModel.currentUserID {
                    FavoriteButton(template: template, ownerID: ownerID, viewModel: viewModel)
                }
            }
        }
        .alert("Kaydedilemedi", isPresented: errorBinding) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var quantityCard: some View {
        VStack(spacing: 12) {
            Stepper(value: $quantity, in: 0.25...20, step: 0.25) {
                HStack {
                    Text("Miktar").font(.headline)
                    Spacer()
                    Text("\(quantityText) porsiyon")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(Color.ftAccentLight)
                }
            }
            .accessibilityValue("\(quantityText) porsiyon")

            HStack(spacing: 8) {
                ForEach(Self.quickAmounts, id: \.self) { value in
                    Button {
                        Haptics.selection()
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { quantity = value }
                    } label: {
                        Text(value.formatted(.number.precision(.fractionLength(0...1))))
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .background(
                                quantity == value ? Color.ftAccent : Color.ftCardElevated,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .cardStyle()
    }

    private var nutritionCard: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(Int((template.calories * quantity).rounded()).formatted())
                    .font(.system(size: 40, weight: .bold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                Text("kcal").foregroundStyle(Color.ftTextSecondary)
            }
            HStack {
                ForEach(MacroKind.allCases) { kind in
                    VStack(spacing: 4) {
                        Text("\((template.grams(of: kind) * quantity).formatted(.number.precision(.fractionLength(0...1)))) g")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(kind.color)
                        Text(kind.title).font(.caption).foregroundStyle(Color.ftTextSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .cardStyle(padding: 18)
        .animation(.easeInOut(duration: 0.2), value: quantity)
    }

    private func submit() {
        do {
            try onSubmit(quantity, mealType)
        } catch {
            errorMessage = AppError.map(error).errorDescription
            Haptics.error()
        }
    }
}

private struct FavoriteButton: View {
    @Query private var matches: [FavoriteFood]
    let template: FoodTemplate
    let viewModel: NutritionViewModel

    init(template: FoodTemplate, ownerID: String, viewModel: NutritionViewModel) {
        let key = "\(ownerID)|\(template.key)"
        _matches = Query(filter: #Predicate<FavoriteFood> { $0.compositeKey == key })
        self.template = template
        self.viewModel = viewModel
    }

    var body: some View {
        Button {
            viewModel.toggleFavorite(template)
        } label: {
            Image(systemName: matches.isEmpty ? "star" : "star.fill")
                .foregroundStyle(Color.ftStats)
        }
        .accessibilityLabel(matches.isEmpty ? "Favorilere ekle" : "Favorilerden çıkar")
    }
}

// MARK: - Kendi yiyeceğini oluştur
struct CreateFoodView: View {
    let viewModel: NutritionViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var servingLabel = "1 porsiyon"
    @State private var calories: Double?
    @State private var protein: Double?
    @State private var carbs: Double?
    @State private var fat: Double?
    @State private var ogunler: Set<MealType>
    @State private var errorMessage: String?

    /// Aramada bulunamayan ad ve açık öğün hazır gelir.
    init(viewModel: NutritionViewModel, baslangicAdi: String = "", ogun: MealType? = nil) {
        self.viewModel = viewModel
        _name = State(initialValue: baslangicAdi)
        _ogunler = State(initialValue: ogun.map { [$0] } ?? [])
    }

    private var errorBinding: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
    }

    private var canSave: Bool {
        name.trimmed.count >= 2 && (calories != nil || protein != nil || carbs != nil || fat != nil)
    }

    var body: some View {
        Form {
            Section("Yiyecek") {
                TextField("Ad", text: $name)
                    .textInputAutocapitalization(.sentences)
                TextField("Porsiyon (örn. 1 dilim, 100 g)", text: $servingLabel)
            }

            Section("Öğün") {
                HStack(spacing: 8) {
                    ForEach(MealType.allCases) { tur in
                        ogunDugmesi(tur)
                    }
                }
            }

            Section {
                numberRow("Kalori (kcal)", value: $calories)
                numberRow("Protein (g)", value: $protein)
                numberRow("Karbonhidrat (g)", value: $carbs)
                numberRow("Yağ (g)", value: $fat)
            } header: {
                Text("1 porsiyondaki değerler")
            } footer: {
                Text("Kalori boşsa makrolardan hesaplanır.")
            }
        }
        .scrollContentBackground(.hidden)
        .ftScreenBackground()
        .navigationTitle("Yeni Yiyecek")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Kaydet") { save() }
                    .fontWeight(.semibold)
                    .disabled(!canSave)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Bitti") { hideKeyboard() }
            }
        }
        .alert("Kaydedilemedi", isPresented: errorBinding) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    /// Birden fazla seçilebilir; seçim yalnız Yiyecek ekle'deki sıralamayı etkiler.
    private func ogunDugmesi(_ tur: MealType) -> some View {
        let secili = ogunler.contains(tur)
        return Button {
            Haptics.selection()
            if secili { ogunler.remove(tur) } else { ogunler.insert(tur) }
        } label: {
            Text(tur.shortTitle)
                .font(.subheadline.weight(secili ? .semibold : .regular))
                .foregroundStyle(secili ? KlasikRenk.vurgu : Color.ftTextSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(secili ? KlasikRenk.vurgu.opacity(0.1) : Color.clear, in: Capsule())
                .overlay(Capsule().stroke(secili ? KlasikRenk.vurgu : KlasikRenk.soluk.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(secili ? [.isSelected] : [])
    }

    private func numberRow(_ title: String, value: Binding<Double?>) -> some View {
        LabeledContent(title) {
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
        }
    }

    private func save() {
        let p = protein ?? 0, c = carbs ?? 0, f = fat ?? 0
        let kcal = calories ?? (p * 4 + c * 4 + f * 9)
        do {
            try viewModel.createCustomFood(
                name: name, servingLabel: servingLabel,
                calories: kcal, protein: p, carbs: c, fat: f, ogunler: ogunler
            )
            dismiss()
        } catch {
            errorMessage = AppError.map(error).errorDescription
            Haptics.error()
        }
    }
}
