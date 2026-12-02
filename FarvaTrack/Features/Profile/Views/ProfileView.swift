import SwiftUI

/// Profil: sekme değil, Özet'in sağ üstündeki halkalı avatardan açılan düz ekran (klasik tasarım, 2026-12-02).
/// Ortada büyük halkalı avatar, ad ve e-posta; altında kartsız satırlar ve çıkış.
/// Günlük hedefler burada gösterilmez (Özet'te zaten var); düzenleme ekranından değiştirilir.
struct ProfileView: View {
    @Environment(AuthViewModel.self) private var auth
    @State private var showSignOutConfirmation = false
    @State private var showEditor = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if let user = auth.currentUser {
                    kunye(user)
                        .padding(.top, 10)
                }

                FircaAyirici(tohum: 3)
                    .padding(.top, 26)

                VStack(spacing: 0) {
                    Button {
                        Haptics.impact(.light)
                        showEditor = true
                    } label: {
                        ProfilSatiri(baslik: "Profili düzenle", simge: "pencil", renk: Color(hex: "#8E2A22"))
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        StatisticsView()
                    } label: {
                        ProfilSatiri(baslik: "İstatistikler ve rozetler", simge: "chart.xyaxis.line", renk: Color(hex: "#8E6E2E"))
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        RemindersView()
                    } label: {
                        ProfilSatiri(baslik: "Hatırlatıcılar", simge: "bell", renk: Color(hex: "#A23A2E"))
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        SettingsView()
                    } label: {
                        ProfilSatiri(baslik: "Ayarlar", simge: "gearshape", renk: Color(hex: "#6E5A80"))
                    }
                    .buttonStyle(.plain)
                }

                FircaAyirici(tohum: 8)
                    .padding(.top, 4)

                Button {
                    showSignOutConfirmation = true
                } label: {
                    ProfilSatiri(baslik: "Çıkış yap", simge: "rectangle.portrait.and.arrow.right",
                                 renk: KlasikRenk.vurgu, yaziRengi: KlasikRenk.vurgu, ok: false)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Constants.Layout.screenPadding)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .kenarErimesi()
        .klasikEkran("Profil")
        .sheet(isPresented: $showEditor) {
            EditProfileView()
        }
        .authAlerts()
        .confirmationDialog("Çıkış yapmak istiyor musun?", isPresented: $showSignOutConfirmation, titleVisibility: .visible) {
            Button("Çıkış Yap", role: .destructive) { auth.signOut() }
            Button("Vazgeç", role: .cancel) {}
        }
    }

    private func kunye(_ user: AppUser) -> some View {
        VStack(spacing: 0) {
            Button {
                Haptics.impact(.light)
                showEditor = true
            } label: {
                HalkaliAvatar(name: user.displayName, photoURL: user.photoURL, boy: 104)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil fotoğrafı")
            .accessibilityHint("Profili düzenler")

            Text(user.displayName.isEmpty ? "Kullanıcı" : user.displayName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(KlasikRenk.murekkep)
                .padding(.top, 12)
            Text(user.email)
                .font(.system(size: 14))
                .foregroundStyle(KlasikRenk.ikincil)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Profil ekranının kartsız satırı: renkli ince simge, ad, sağda ok.
private struct ProfilSatiri: View {
    let baslik: String
    let simge: String
    let renk: Color
    var yaziRengi: Color = KlasikRenk.murekkep
    var ok = true

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: simge)
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(renk)
                .frame(width: 24)
            Text(baslik)
                .font(.system(size: 17))
                .foregroundStyle(yaziRengi)
            Spacer(minLength: 8)
            if ok {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(KlasikRenk.ikincil.opacity(0.6))
            }
        }
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }
}
