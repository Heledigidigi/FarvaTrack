import SwiftUI
import PhotosUI

/// Profili düzenle (klasik tasarım, 2026-12-02): alttan açılan kâğıt sayfa, üstte Vazgeç · başlık · Kaydet.
/// Kartsız satırlar, sayılar elle çizilmiş ± düğmeleriyle, bölümler fırça ayırıcıyla.
struct EditProfileView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.dismiss) private var dismiss

    @State private var draft: ProfileDraft?
    @State private var photoItem: PhotosPickerItem?
    /// Seçilen fotoğraf: önce hizalama ekranı açılır, "Seç" denince yüklenir.
    @State private var cropCandidate: CropCandidate?
    @State private var isSaving = false
    @State private var localError: String?

    var body: some View {
        VStack(spacing: 0) {
            baslik
            Group {
                if let user = auth.currentUser, draft != nil {
                    form(user: user)
                } else {
                    ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .tint(KlasikRenk.vurgu)
        .presentationDragIndicator(.visible)
        .presentationBackground { ThemeBackground() }
        .alert("Kaydedilemedi", isPresented: Binding(get: { localError != nil }, set: { if !$0 { localError = nil } })) {
            Button("Tamam", role: .cancel) {}
        } message: {
            Text(localError ?? "")
        }
        .onAppear {
            if draft == nil, let user = auth.currentUser { draft = ProfileDraft(user: user) }
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task { await prepareCrop(item) }
        }
        .fullScreenCover(item: $cropCandidate) { candidate in
            ProfilePhotoCropView(
                image: candidate.image,
                onCancel: { cropCandidate = nil },
                onChoose: { jpeg in
                    cropCandidate = nil
                    Task {
                        await auth.updateProfilePhoto(jpeg)
                        _ = takeAuthError()
                    }
                }
            )
        }
    }

    private var baslik: some View {
        HStack {
            Button("Vazgeç") { dismiss() }
                .frame(minWidth: 70, alignment: .leading)
            Spacer()
            Text("Profili düzenle").font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.ftText)
            Spacer()
            Button {
                Task { await save() }
            } label: {
                if isSaving { ProgressView().controlSize(.small) } else { Text("Kaydet").fontWeight(.semibold) }
            }
            .disabled(isSaving || draft == nil)
            .frame(minWidth: 70, alignment: .trailing)
        }
        .font(.system(size: 17))
        .foregroundStyle(KlasikRenk.vurgu)
        .padding(.horizontal, 20)
        .frame(height: 58)
    }

    // MARK: - Form
    @ViewBuilder
    private func form(user: AppUser) -> some View {
        let binding = Binding<ProfileDraft>(get: { draft ?? ProfileDraft(user: user) }, set: { draft = $0 })
        let current = binding.wrappedValue

        KlasikAyarKaydirma {
            fotograf(user: user, ad: current.displayName)
                .padding(.top, -6)

            AyarAyiraci(tohum: 21)
            AyarBolumu(metin: "Kişisel")
            AyarSatiri(baslik: "Ad Soyad") {
                TextField("Ad Soyad", text: binding.displayName)
                    .textContentType(.name)
                    .multilineTextAlignment(.trailing)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.ftText)
                    .frame(maxWidth: 190)
                    .overlay(alignment: .bottom) {
                        FircaCizgiSekli(kalinlik: 1, tohum: 231).fill(KlasikRenk.tik.opacity(0.75)).frame(height: 4).offset(y: 8)
                    }
            }
            AyarSatiri(baslik: "Doğum tarihi") {
                DatePicker(
                    "Doğum tarihi",
                    selection: Binding(
                        get: { current.birthDate ?? Calendar.current.date(byAdding: .year, value: -25, to: .now) ?? .now },
                        set: { binding.wrappedValue.birthDate = $0 }
                    ),
                    in: ...Date.now,
                    displayedComponents: .date
                )
                .labelsHidden()
            }
            AyarSecimSatiri(
                baslik: "Cinsiyet",
                secenekler: [(Gender?.none, "Belirtilmedi")] + Gender.allCases.map { (Gender?.some($0), $0.title) },
                secili: binding.gender
            )
            HedefSatiri(
                baslik: "Boy",
                deger: current.heightCm.map { "\(Int($0))" } ?? "—",
                birim: "cm",
                azalt: { adim(binding, \.heightCm, -1) },
                artir: { adim(binding, \.heightCm, 1) }
            )

            AyarAyiraci(tohum: 22)
            AyarBolumu(metin: "Hedef ve aktivite")
            AyarSecimSatiri(baslik: "Hedef", secenekler: FitnessGoal.allCases.map { ($0, $0.title) }, secili: binding.goal)
            AyarSecimSatiri(baslik: "Aktivite", secenekler: ActivityLevel.allCases.map { ($0, $0.title) }, secili: binding.activity)
            if current.isMinor() {
                AyarDipnotu(metin: "18 yaşından küçükler için kilo verme hedefi seçilemez.")
            }

            AyarAyiraci(tohum: 23)
            AyarBolumu(metin: "Günlük hedefler")
            HedefSatiri(baslik: "Kalori", deger: current.dailyCalorieGoal.formatted(), birim: "kcal",
                        azalt: { sinirla(binding, \.dailyCalorieGoal, -50, ProfileDraft.calorieRange) },
                        artir: { sinirla(binding, \.dailyCalorieGoal, 50, ProfileDraft.calorieRange) })
            HedefSatiri(baslik: "Su", deger: current.dailyWaterGoalMl.formatted(), birim: "ml",
                        azalt: { sinirla(binding, \.dailyWaterGoalMl, -100, ProfileDraft.waterRange) },
                        artir: { sinirla(binding, \.dailyWaterGoalMl, 100, ProfileDraft.waterRange) })
            HedefSatiri(baslik: "Adım", deger: current.dailyStepGoal.formatted(), birim: "adım",
                        azalt: { sinirla(binding, \.dailyStepGoal, -500, ProfileDraft.stepRange) },
                        artir: { sinirla(binding, \.dailyStepGoal, 500, ProfileDraft.stepRange) })
            HedefSatiri(baslik: "Uyku", deger: current.sleepGoalHours.formatted(), birim: "saat",
                        azalt: { binding.wrappedValue.sleepGoalHours = max(ProfileDraft.sleepRange.lowerBound, current.sleepGoalHours - 0.5) },
                        artir: { binding.wrappedValue.sleepGoalHours = min(ProfileDraft.sleepRange.upperBound, current.sleepGoalHours + 0.5) })

            if let recommendation = current.recommendation(weightKg: user.weightKg) {
                Button {
                    Haptics.selection()
                    binding.wrappedValue.applyRecommendation(recommendation)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Önerilen hedefleri uygula")
                            .font(.system(size: 16))
                            .foregroundStyle(KlasikRenk.vurgu)
                        Text("\(recommendation.calorieGoal.formatted()) kcal · \(recommendation.waterGoalMl.formatted()) ml · \(recommendation.stepGoal.formatted()) adım · \(recommendation.sleepHours.formatted()) sa")
                            .font(.system(size: 12.5))
                            .foregroundStyle(Color.ftTextSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 8)
            }
            AyarDipnotu(metin: "Öneriler boy, kilo, yaş ve aktiviteye göre genel formüllerle hesaplanır; kişisel bir tavsiye değildir. Kilonu Kilo ekranından güncelleyebilirsin.")
                .padding(.top, 6)
        }
    }

    /// Fırça halkalı büyük avatar; yanında fotoğraf seç / kaldır.
    private func fotograf(user: AppUser, ad: String) -> some View {
        HStack(spacing: 18) {
            HalkaliAvatar(name: ad, photoURL: user.photoURL, boy: 88)
                .overlay {
                    if auth.isWorking { ProgressView() }
                }
            VStack(alignment: .leading, spacing: 0) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Text("Fotoğraf seç")
                        .font(.system(size: 16))
                        .foregroundStyle(KlasikRenk.vurgu)
                        .frame(minHeight: 40)
                }
                if user.photoURL != nil {
                    Button {
                        Task {
                            await auth.removeProfilePhoto()
                            _ = takeAuthError()
                        }
                    } label: {
                        Text("Fotoğrafı kaldır")
                            .font(.system(size: 15))
                            .foregroundStyle(KlasikRenk.eksen)
                            .frame(minHeight: 40)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func adim(_ binding: Binding<ProfileDraft>, _ yol: WritableKeyPath<ProfileDraft, Double?>, _ fark: Double) {
        let simdiki = binding.wrappedValue[keyPath: yol] ?? 170
        binding.wrappedValue[keyPath: yol] = min(max(simdiki + fark, ProfileDraft.heightRange.lowerBound), ProfileDraft.heightRange.upperBound)
    }

    private func sinirla(_ binding: Binding<ProfileDraft>, _ yol: WritableKeyPath<ProfileDraft, Int>, _ fark: Int, _ aralik: ClosedRange<Int>) {
        binding.wrappedValue[keyPath: yol] = min(max(binding.wrappedValue[keyPath: yol] + fark, aralik.lowerBound), aralik.upperBound)
    }

    // MARK: - Aksiyonlar
    private func save() async {
        guard let draft, let user = auth.currentUser else { return }
        if let error = draft.validationError() {
            localError = error
            Haptics.error()
            return
        }
        isSaving = true
        defer { isSaving = false }
        await auth.updateUser(draft.applied(to: user))
        if !takeAuthError() { dismiss() }
    }

    /// Hata ana ekranda değil bu sayfada gösterilsin (sayfa açıkken üst görünüm uyarı gösteremez).
    private func takeAuthError() -> Bool {
        guard let message = auth.errorMessage else { return false }
        localError = message
        auth.errorMessage = nil
        return true
    }

    /// Seçilen fotoğraf okunur ve hizalama ekranı açılır.
    private func prepareCrop(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            localError = "Fotoğraf okunamadı."
            return
        }
        let image = await Task.detached(priority: .userInitiated) { ProfilePhotoRenderer.prepared(from: data) }.value
        guard let image else {
            localError = "Fotoğraf okunamadı."
            return
        }
        cropCandidate = CropCandidate(image: image)
    }
}
