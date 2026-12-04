import SwiftUI
import SwiftData
import Charts

struct AddMealTarget: Identifiable {
    let mealType: MealType
    var id: String { mealType.rawValue }
}

struct NutritionView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.modelContext) private var modelContext
    @Environment(DietStore.self) private var dietStore

    @State private var viewModel = NutritionViewModel()
    @State private var addTarget: AddMealTarget?
    @State private var editingEntry: MealEntry?

    private var errorBinding: Binding<Bool> {
        Binding(get: { viewModel.hasError }, set: { viewModel.hasError = $0 })
    }

    private var dietErrorBinding: Binding<Bool> {
        Binding(get: { dietStore.hasError }, set: { dietStore.hasError = $0 })
    }

    var body: some View {
        NavigationStack {
            // Diyet programı (Aşama 9) 2026-12-02'de kullanımdan kaldırıldı: girişleri gizli, kodu ve kayıtlı veriler duruyor.
            // Geri açmak için: aktif programda `DietHomeView`, sol üstte diyet menüsü ve "Diyet programın var mı?" kartı.
            freeLogging
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ftScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .sheet(item: $addTarget) { target in
                AddMealView(viewModel: viewModel, initialMealType: target.mealType)
            }
            .sheet(item: $editingEntry) { entry in
                EditMealSheet(entry: entry, viewModel: viewModel)
            }
            .alert("Bir sorun oluştu", isPresented: errorBinding) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .alert("Bir sorun oluştu", isPresented: dietErrorBinding) {
                Button("Tamam", role: .cancel) {}
            } message: {
                Text(dietStore.errorMessage ?? "")
            }
            .overlay(alignment: .bottom) {
                if let toast = dietStore.toast {
                    DietToastView(text: toast).padding(.bottom, 16)
                }
            }
            .animation(.snappy, value: dietStore.toast)
        }
        .onChange(of: auth.currentUser, initial: true) { _, user in
            if let user {
                viewModel.configure(context: modelContext, user: user)
                dietStore.configure(context: modelContext, user: user)
            }
        }
        .task(id: auth.currentUser?.id) {
            if let user = auth.currentUser {
                viewModel.configure(context: modelContext, user: user)
                dietStore.configure(context: modelContext, user: user)
            }
            await viewModel.syncAll()
            await dietStore.syncAll()
        }
        .onAppear { dietStore.reload() }
    }

    @ViewBuilder
    private var freeLogging: some View {
        if let user = auth.currentUser {
            NutritionDayContent(
                ownerID: user.id,
                day: viewModel.selectedDate,
                viewModel: viewModel,
                onAdd: { addTarget = AddMealTarget(mealType: $0) },
                onEdit: { editingEntry = $0 }
            ) {
                BeslenmeBasligi(
                    date: viewModel.selectedDate,
                    canGoForward: viewModel.canGoForward,
                    onShift: { viewModel.shiftDay(by: $0) },
                    onAdd: { addTarget = AddMealTarget(mealType: .suggested()) }
                )
            }
        } else {
            ProgressView().frame(maxHeight: .infinity)
        }
    }
}

// MARK: - Başlık
/// Egzersiz'deki gibi tarihli başlık: üstte tarih, altında "Bugün" / "Dün" / gün adı; sağda gün okları ve ekle.
private struct BeslenmeBasligi: View {
    let date: Date
    let canGoForward: Bool
    let onShift: (Int) -> Void
    let onAdd: () -> Void

    private static let tr = Locale(identifier: "tr_TR")

    private var ust: String {
        if Calendar.current.isDateInToday(date) { return "Bugün" }
        if Calendar.current.isDateInYesterday(date) { return "Dün" }
        return date.formatted(.dateTime.weekday(.wide).locale(Self.tr)).capitalized(with: Self.tr)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Text(date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Self.tr)))
                    .font(.system(size: 15))
                    .foregroundStyle(Color.ftTextSecondary)
                Text(ust)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(Color.ftText)
                    .accessibilityAddTraits(.isHeader)
            }
            .padding(.top, 6)
            Spacer(minLength: 8)
            dugme("chevron.left", etiket: "Önceki gün") { onShift(-1) }
            dugme("chevron.right", etiket: "Sonraki gün", kapali: !canGoForward) { onShift(1) }
            dugme("plus", etiket: "Yiyecek ekle") {
                Haptics.impact(.light)
                onAdd()
            }
        }
    }

    private func dugme(_ simge: String, etiket: String, kapali: Bool = false, eylem: @escaping () -> Void) -> some View {
        Button(action: eylem) {
            Image(systemName: simge)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(kapali ? KlasikRenk.bosNokta : KlasikRenk.vurgu)
                .frame(width: 40, height: 44)
        }
        .disabled(kapali)
        .accessibilityLabel(etiket)
    }
}

// MARK: - Seçili günün içeriği (@Query burada)
private struct NutritionDayContent<Baslik: View>: View {
    @Query private var entries: [MealEntry]

    let viewModel: NutritionViewModel
    let onAdd: (MealType) -> Void
    let onEdit: (MealEntry) -> Void
    let baslik: Baslik
    /// Gösterilen gün (gün başı); tabak tavşanının "o gün gönderildi" kaydı buna göre.
    let gun: Date

    init(
        ownerID: String,
        day: Date,
        viewModel: NutritionViewModel,
        onAdd: @escaping (MealType) -> Void,
        onEdit: @escaping (MealEntry) -> Void,
        @ViewBuilder baslik: () -> Baslik
    ) {
        let start = Calendar.current.startOfDay(for: day)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start
        _entries = Query(
            filter: #Predicate<MealEntry> { $0.ownerID == ownerID && $0.date >= start && $0.date < end },
            sort: \.date
        )
        self.viewModel = viewModel
        self.onAdd = onAdd
        self.onEdit = onEdit
        self.baslik = baslik()
        self.gun = start
    }

    /// Beslenme (klasik tasarım, 2026-12-03): süslü tabakta kalori ve öğün yayları, altında üç makro halkası,
    /// sonra kartsız öğünler. Kaydırılan içerik kenarlarda erir.
    var body: some View {
        let totals = NutritionTotals(entries: entries)

        KlasikAyarKaydirma {
            baslik

            HStack(alignment: .center, spacing: 4) {
                GumusTakim(bicak: false, boy: 176)
                SusluTabak(
                    kalori: totals.calories,
                    hedef: viewModel.calorieGoal,
                    ogunler: MealType.allCases.map { tur in (tur, entries.filter { $0.mealType == tur }.reduce(0) { $0 + $1.calories }) }
                )
                // Kalori hedefin %130'unu geçince tabağa düşen tavşan (dokununca gider).
                .overlay {
                    TabakTavsani(kalori: totals.calories, hedef: viewModel.calorieGoal, gun: gun)
                }
                .zIndex(1)
                GumusTakim(bicak: true, boy: 176)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 18)

            MakroHalkalari(totals: totals, targets: viewModel.macroTargets)
                .padding(.top, 20)

            AyarAyiraci(tohum: 81)

            ForEach(MealType.allCases) { type in
                mealSection(type)
            }
        }
        .animation(.easeOut(duration: 0.25), value: entries.map(\.id))
        .onChange(of: entries.count) { eski, yeni in
            // Yeni eklenen kaydın öğünü kendiliğinden açılır (gün değişince açılmaz: kayıtlar yeni değil).
            guard yeni > eski else { return }
            let sinir = Date.now.addingTimeInterval(-15)
            for entry in entries where entry.createdAt > sinir {
                acikOgunler.insert(entry.mealType)
            }
        }
    }

    /// Öğün başlığı tek satırdır; dokununca yiyecekler açılır. Açılışta yalnız saatine göre şimdiki öğün açık.
    @State private var acikOgunler: Set<MealType> = [MealType.suggested()]

    @ViewBuilder
    private func mealSection(_ type: MealType) -> some View {
        let items = entries.filter { $0.mealType == type }
        let kcal = Int(items.reduce(0) { $0 + $1.calories }.rounded())
        let acik = acikOgunler.contains(type)

        HStack(spacing: 10) {
            Button {
                guard !items.isEmpty else { return }
                Haptics.selection()
                withAnimation(.easeInOut(duration: 0.25)) {
                    if acik { acikOgunler.remove(type) } else { acikOgunler.insert(type) }
                }
            } label: {
                HStack(spacing: 10) {
                    FircaCemberSekli(kalinlik: 3.5, tohum: type.title.count)
                        .fill(type.tabakRengi)
                        .frame(width: 10, height: 10)
                        .accessibilityHidden(true)
                    Text(type.shortTitle)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.ftText)
                    Spacer(minLength: 8)
                    Text(kcal > 0 ? "\(kcal) kcal" : "henüz yok")
                        .font(.system(size: 14))
                        .foregroundStyle(kcal > 0 ? Color.ftTextSecondary : KlasikRenk.soluk)
                        .monospacedDigit()
                    if !items.isEmpty {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(KlasikRenk.soluk)
                            .rotationEffect(.degrees(acik ? 0 : -90))
                            .accessibilityHidden(true)
                    }
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(items.isEmpty ? "" : (acik ? "açık" : "kapalı"))
            .accessibilityHint(items.isEmpty ? "" : "Yiyecekleri göstermek ya da gizlemek için çift dokun")

            KlasikSimgeDugmesi(simge: .ekle, etiket: "\(type.title) için yiyecek ekle") { onAdd(type) }
                .padding(.trailing, -6)
        }
        .padding(.top, 14)

        if acik {
            ForEach(items) { entry in
                Button { onEdit(entry) } label: {
                    MealRow(entry: entry)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button(role: .destructive) {
                        viewModel.delete(entry)
                    } label: {
                        Label("Sil", systemImage: "trash")
                    }
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

// MARK: - Satır
private struct MealRow: View {
    let entry: MealEntry

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.system(size: 16))
                    .foregroundStyle(Color.ftText)
                    .lineLimit(1)
                Text("\(entry.quantity.formatted(.number.precision(.fractionLength(0...2)))) × \(entry.servingLabel)")
                    .font(.caption)
                    .foregroundStyle(Color.ftTextSecondary)
                    .lineLimit(1)
                Text("P \(Int(entry.protein.rounded())) g · K \(Int(entry.carbs.rounded())) g · Y \(Int(entry.fat.rounded())) g")
                    .font(.caption2)
                    .foregroundStyle(Color.ftTextSecondary)
            }
            Spacer()
            Text("\(Int(entry.calories.rounded())) kcal")
                .font(.system(size: 15, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.ftText)
        }
        .padding(.leading, 20)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Düzenlemek için çift dokun; silmek için basılı tut")
    }
}

// MARK: - Düzenleme sayfası
private struct EditMealSheet: View {
    let entry: MealEntry
    let viewModel: NutritionViewModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            FoodDetailView(
                template: entry.template,
                viewModel: viewModel,
                quantity: entry.quantity,
                mealType: entry.mealType,
                submitTitle: "Kaydet",
                showsMealPicker: true,
                onDelete: deleteAndClose,
                onSubmit: { quantity, mealType in
                    try viewModel.updateMeal(entry, quantity: quantity, mealType: mealType)
                    dismiss()
                }
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Kapat") { dismiss() }
                }
            }
        }
    }

    /// Önce sayfayı kapatır, silmeyi kapanış animasyonundan sonra yapar (silinmiş SwiftData nesnesine erişim çökertebilir).
    private func deleteAndClose() {
        let target = entry
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            viewModel.delete(target)
        }
    }
}
