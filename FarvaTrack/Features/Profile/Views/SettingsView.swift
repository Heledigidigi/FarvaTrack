import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.modelContext) private var modelContext

    @AppStorage(ChatMediaPreferences.autoSaveKey) private var autoSaveChatMedia = true
    @AppStorage(ChatMediaPreferences.dataSaverKey) private var chatDataSaver = false
    @AppStorage(AppTheme.storageKey) private var themeRaw = AppTheme.default.rawValue
    @State private var exportURL: URL?
    @State private var exportError: String?

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    /// Ayarlar (klasik tasarım, 2026-12-02): kartsız satırlar, bölümler arasında fırça ayırıcı.
    /// Hatırlatıcılar Profil'den açıldığı için burada ayrıca yer almaz.
    var body: some View {
        KlasikAyarKaydirma {
            AyarBolumu(metin: "Görünüm").padding(.top, -10)
            AyarSatiri(baslik: "Tema") {
                KlasikSekmeler(secenekler: AppTheme.allCases.map { ($0.rawValue, $0.title) }, secili: $themeRaw)
            }
            AyarDipnotu(metin: "Klasik: kâğıt zemin, kartsız çizimler. Koyu: koyu zemin, bordo vurgu.")

            if let user = auth.currentUser {
                AyarAyiraci(tohum: 2)
                AyarBolumu(metin: "Hesap")
                AyarSatiri(baslik: "E-posta") {
                    Text(user.email).foregroundStyle(Color.ftTextSecondary).lineLimit(1)
                }
                if auth.usesPasswordSignIn {
                    AyarEylemSatiri(baslik: "Şifre sıfırlama bağlantısı gönder", yukleniyor: auth.isWorking) {
                        auth.email = user.email
                        Task { await auth.sendPasswordReset() }
                    }
                    .disabled(auth.isWorking)
                }

                AyarAyiraci(tohum: 3)
                AyarBolumu(metin: "Sohbet")
                Toggle("Sohbet bildirimleri", isOn: Binding(get: { !PushManager.shared.muted }, set: { PushManager.shared.muted = !$0 }))
                    .accessibilityHint(PushManager.shared.statusText)
                Toggle("Gelen fotoğrafları Fotoğraflar'a kaydet", isOn: $autoSaveChatMedia)
                Toggle("Veri tasarrufu", isOn: $chatDataSaver)
                    .accessibilityHint("Açıkken fotoğraf ve videolar küçültülerek daha hızlı gönderilir")
                NavigationLink {
                    ChatStorageView()
                } label: {
                    AyarGecisSatiri(baslik: "Bulut depolaması")
                }
                .buttonStyle(.plain)
                AyarDipnotu(metin: "\(PushManager.shared.statusText) Fotoğraf ve videolar orijinal kalitede gider; veri tasarrufu açıkken küçültülür (2048 px fotoğraf, 720p video).")

                AyarAyiraci(tohum: 4)
                AyarBolumu(metin: "Veriler")
                if let exportURL {
                    ShareLink(item: exportURL) {
                        AyarGecisSatiri(baslik: "Dışa aktarılan dosyayı paylaş", renk: KlasikRenk.vurgu)
                    }
                    .buttonStyle(.plain)
                } else {
                    AyarEylemSatiri(baslik: "Verilerimi dışa aktar") { export(user) }
                }
                AyarDipnotu(metin: exportError ?? "Antrenman, beslenme, su, uyku, kilo, ölçü ve sayaç kayıtlarının tamamı tek bir dosyaya yazılır.")
                NavigationLink {
                    DeleteAccountView()
                } label: {
                    AyarGecisSatiri(baslik: "Hesabı sil", renk: KlasikRenk.vurgu)
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }

            AyarAyiraci(tohum: 5)
            AyarBolumu(metin: "Hakkında")
            AyarSatiri(baslik: "Sürüm") {
                Text(appVersion).monospacedDigit().foregroundStyle(Color.ftTextSecondary)
            }
            AyarDipnotu(metin: "FarvaTrack sağlık verilerini genel takip amacıyla gösterir; tıbbi teşhis veya tedavi yerine geçmez.")
        }
        .toggleStyle(.klasik)
        .klasikEkran("Ayarlar")
    }

    private func export(_ user: AppUser) {
        do {
            exportURL = try DataExporter.writeFile(user: user, context: modelContext)
            exportError = nil
            Haptics.success()
        } catch {
            exportError = "Dışa aktarılamadı: \(error.localizedDescription)"
            Haptics.error()
        }
    }
}

// MARK: - Hesap silme
struct DeleteAccountView: View {
    @Environment(AuthViewModel.self) private var auth

    @State private var password = ""
    @State private var understood = false
    @State private var showConfirmation = false

    private var canDelete: Bool {
        understood && !auth.isWorking && (!auth.usesPasswordSignIn || !password.isEmpty)
    }

    var body: some View {
        KlasikAyarKaydirma {
            VStack(alignment: .leading, spacing: 10) {
                Label("Bu işlem geri alınamaz", systemImage: "exclamationmark.triangle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(KlasikRenk.vurgu)
                Text("Hesabınla birlikte şunlar kalıcı olarak silinir:")
                    .foregroundStyle(Color.ftText)
                Text("• Profilin ve profil fotoğrafın\n• Antrenman, beslenme, su, uyku, kilo ve ölçü kayıtların\n• Biyolojik atık sayacı kayıtların\n• Özel yiyecek ve egzersizlerin, favorilerin")
                    .font(.subheadline)
                    .foregroundStyle(Color.ftTextSecondary)
                AyarDipnotu(metin: "İstersen önce Ayarlar → Verilerimi dışa aktar ile bir kopyasını alabilirsin.")
            }
            .padding(.top, 4)

            if auth.usesPasswordSignIn {
                AyarAyiraci(tohum: 6)
                AyarBolumu(metin: "Kimliğini doğrula")
                SecureField("Şifren", text: $password)
                    .textContentType(.password)
                    .font(.system(size: 16))
                    .foregroundStyle(Color.ftText)
                    .frame(minHeight: 44)
                    .overlay(alignment: .bottom) {
                        FircaCizgiSekli(kalinlik: 1, tohum: 231).fill(KlasikRenk.tik.opacity(0.75)).frame(height: 4)
                    }
            }

            AyarAyiraci(tohum: 7)
            Toggle("Verilerimin geri alınamayacak şekilde silineceğini anlıyorum", isOn: $understood)
                .padding(.top, 8)

            Button(role: .destructive) {
                showConfirmation = true
            } label: {
                HStack {
                    Spacer()
                    if auth.isWorking {
                        ProgressView()
                    } else {
                        Text("Hesabımı kalıcı olarak sil").font(.system(size: 17, weight: .semibold))
                    }
                    Spacer()
                }
                .foregroundStyle(KlasikRenk.vurgu)
                .frame(minHeight: 50)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canDelete)
            .opacity(canDelete ? 1 : 0.4)
            .padding(.top, 18)
        }
        .toggleStyle(.klasik)
        .klasikEkran("Hesabı Sil")
        .confirmationDialog("Hesabın ve tüm verilerin silinecek.", isPresented: $showConfirmation, titleVisibility: .visible) {
            Button("Sil", role: .destructive) {
                Task {
                    let deleted = await auth.deleteAccount(password: password)
                    if !deleted { password = "" }
                }
            }
            Button("Vazgeç", role: .cancel) {}
        }
    }
}
