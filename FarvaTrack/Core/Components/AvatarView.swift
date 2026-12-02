import SwiftUI
import UIKit

/// Profil fotoğrafı; yoksa baş harfler (o da yoksa kişi simgesi).
struct AvatarView: View {
    let name: String
    let photoURL: String?

    private var initials: String {
        name.split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map(String.init)
            .joined()
            .uppercased()
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(
                    colors: [Color.ftAccent, Color.ftAccentLight],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))

            if let url = photoURL.flatMap(URL.init(string:)) {
                RemoteAvatarImage(url: url) { initialsView }
                    .clipShape(Circle())
            } else {
                initialsView
            }
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var initialsView: some View {
        if initials.isEmpty {
            Image(systemName: "person.fill").foregroundStyle(.white)
        } else {
            Text(initials)
                .font(.headline)
                .foregroundStyle(.white)
        }
    }
}

// MARK: - Önbellekli uzak fotoğraf

/// Profil fotoğrafları bellekte tutulur: sohbet başlığı, liste ve profil aynı adresi tekrar indirmez,
/// ekranlar arasında geçerken fotoğraf yanıp sönmez. Yeni fotoğraf yeni adresle geldiği için eski kayıt sorun olmaz.
@MainActor
enum AvatarImageCache {
    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.countLimit = 40
        return cache
    }()
    private static var inFlight: [URL: Task<UIImage?, Never>] = [:]

    static func cached(_ url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    static func load(_ url: URL) async -> UIImage? {
        if let image = cached(url) { return image }
        if let task = inFlight[url] { return await task.value }
        let task = Task<UIImage?, Never> {
            guard let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) ?? true else { return nil }
            return await Task.detached(priority: .userInitiated) {
                UIImage(data: data)?.preparingForDisplay()
            }.value
        }
        inFlight[url] = task
        let image = await task.value
        inFlight[url] = nil
        if let image { cache.setObject(image, forKey: url as NSURL) }
        return image
    }
}

struct RemoteAvatarImage<Placeholder: View>: View {
    let url: URL
    @ViewBuilder let placeholder: () -> Placeholder
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image = image ?? AvatarImageCache.cached(url) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                placeholder()
            }
        }
        .task(id: url) {
            image = AvatarImageCache.cached(url)
            if image == nil { image = await AvatarImageCache.load(url) }
        }
    }
}

// MARK: - Çevrimiçi göstergeli avatar (sohbet)

/// Sağ altta yeşil (çevrimiçi) ya da gri (çevrimdışı) nokta; durum bilinmiyorsa nokta yok.
struct PresenceAvatarView: View {
    let name: String
    let photoURL: String?
    var presence: ChatPresenceStatus = .unknown
    var size: CGFloat = 40

    var body: some View {
        AvatarView(name: name, photoURL: photoURL)
            .frame(width: size, height: size)
            .overlay(alignment: .bottomTrailing) {
                if presence != .unknown {
                    Circle()
                        .fill(presence.isOnline ? Color.ftOnline : Color.ftOffline)
                        .frame(width: max(8, size * 0.27), height: max(8, size * 0.27))
                        .overlay(Circle().strokeBorder(Color.ftBackground, lineWidth: max(1.5, size * 0.055)))
                        .offset(x: size * 0.02, y: size * 0.02)
                        .animation(.easeInOut(duration: 0.3), value: presence.isOnline)
                }
            }
    }
}

// MARK: - Fırça halkalı avatar (klasik tasarım, 2026-12-02)

/// Fotoğraf, çevresinde tek renk fırça halkasıyla. Halka bir anlam taşımaz (herkeste aynı);
/// çevrimiçi durumu yalnız sağ alttaki yeşil noktadır. Özet başlığı, profil ve sohbet listesinde kullanılır.
/// Halka çerçevedir (2026-12-03): fotoğraf halkanın ortasına kadar uzanır, arada kâğıt boşluğu kalmaz.
struct HalkaliAvatar: View {
    let name: String
    let photoURL: String?
    var boy: CGFloat = 52
    var cevrimici = false
    /// Fotoğraf yerine gösterilecek simge (ör. kendime not, fotoğraf yoksa).
    var simge: String?

    static let halkaRengi = Color(hex: "#7A3326")

    private var kalinlik: CGFloat { max(2, boy * 0.046) }
    /// Halkanın orta çizgisine kadar: fotoğrafın kenarı halkanın altında kalır.
    private var fotoBoyu: CGFloat { boy - kalinlik - 1 }

    var body: some View {
        ZStack {
            if let simge, photoURL == nil {
                Image(systemName: simge)
                    .font(.system(size: boy * 0.34, weight: .regular))
                    .foregroundStyle(KlasikRenk.kontur)
                    .frame(width: fotoBoyu, height: fotoBoyu)
                    .background(Color(hex: "#EADBBB"), in: Circle())
            } else {
                AvatarView(name: name, photoURL: photoURL)
                    .frame(width: fotoBoyu, height: fotoBoyu)
            }
            AvatarHalkasi(kalinlik: kalinlik)
                .fill(Self.halkaRengi)
                .murekkepGolgesi(hafif: true)
        }
        .frame(width: boy, height: boy)
        .overlay(alignment: .bottomTrailing) {
            if cevrimici {
                Circle()
                    .fill(Color(hex: "#4F7A4A"))
                    .frame(width: max(8, boy * 0.21), height: max(8, boy * 0.21))
                    .overlay(Circle().strokeBorder(Color(hex: "#F3E5C5"), lineWidth: max(1.5, boy * 0.04)))
                    .offset(x: -boy * 0.04, y: -boy * 0.06)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: cevrimici)
        .accessibilityHidden(true)
    }
}

/// Avatarın çevresindeki fırça halkası: saat 12'den başlar, küçük bir açıklıkla biter.
struct AvatarHalkasi: Shape {
    var kalinlik: Double
    var tohum = 91

    func path(in rect: CGRect) -> Path {
        let r = min(rect.width, rect.height) / 2 - CGFloat(kalinlik) / 2 - 0.5
        return Firca.halka(merkez: CGPoint(x: rect.midX, y: rect.midY), r: r, ilerleme: 0.94,
                           o: Firca.Ayar(w: kalinlik, tohum: tohum, basinc: 0.1, salinim: 0.08), yaricapSalinimi: 0.3)
    }
}

/// Mum mühür: okunmamış sayısı ve istek kabul düğmesi için hafif düzensiz bordo damla.
struct MumMuhurSekli: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var yol = Path()
        yol.move(to: p(12, 1.5))
        yol.addCurve(to: p(19, 4.8), control1: p(15, 1.8), control2: p(17.2, 2.7))
        yol.addCurve(to: p(21.3, 12.2), control1: p(20.9, 7.0), control2: p(21.6, 9.4))
        yol.addCurve(to: p(17.5, 18.9), control1: p(21.0, 15.0), control2: p(19.7, 17.2))
        yol.addCurve(to: p(9.9, 20.9), control1: p(15.2, 20.6), control2: p(12.6, 21.3))
        yol.addCurve(to: p(3.4, 16.9), control1: p(7.1, 20.5), control2: p(5.0, 19.1))
        yol.addCurve(to: p(1.6, 9.5), control1: p(1.8, 14.7), control2: p(1.2, 12.1))
        yol.addCurve(to: p(5.7, 3.2), control1: p(2.1, 6.8), control2: p(3.5, 4.7))
        yol.addCurve(to: p(12, 1.5), control1: p(7.7, 1.8), control2: p(9.7, 1.3))
        yol.closeSubpath()
        return yol
    }
}

/// Mühür + üstünde kısa yazı/simge (okunmamış sayısı, onay işareti).
struct MumMuhur<Icerik: View>: View {
    var boy: CGFloat = 24
    @ViewBuilder var icerik: () -> Icerik

    var body: some View {
        ZStack {
            MumMuhurSekli().fill(Color(hex: "#8E2A22"))
            icerik().foregroundStyle(Color(hex: "#FBF0D4"))
        }
        .frame(width: boy, height: boy)
        .murekkepGolgesi(hafif: true)
    }
}

extension Color {
    /// Çevrimiçi göstergesi (sosyal uygulamalardaki yeşil).
    static let ftOnline = Color(red: 0.20, green: 0.80, blue: 0.40)
    /// Çevrimdışı göstergesi.
    static let ftOffline = Color(white: 0.55)
}
