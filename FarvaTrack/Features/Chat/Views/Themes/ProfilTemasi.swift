import SwiftUI

// MARK: - Kişi ekranının temalı hali

/// Sohbette isme dokununca açılan kişi ekranı, sohbetin temasına göre (2026-12-05; önizleme
/// https://claude.ai/artifact/G3c5Fj37ZTmrkn2aQ6AoCW, 3. bölüm "Seçimlerin").
///
/// Sohbetin kopyası değil, ayrı bir ekran: duvar kâğıdı yok; temadan yalnız tepede bir renk geçişi, renkler ve birkaç küçük iz.
/// - Gökkuşağı Cenneti: pastel pembe-lila gök, avatarın arkasında ışıltılı yay, uçlarında bulutlar, parlayan pırıltılar.
/// - Piksel Çayır: gök geçişi, kare avatar ve köşelerinde piksel çiçekler, gündüz güneş ve kelebekler / gece ay, yıldız ve
///   ateş böcekleri; düğmelerin altında piksel çimen şeridi, üstünden ara sıra bir kedi geçer.
/// - Tepedeki Kedi: yalnız gün batımı geçişi, avatarın arkasında alçak güneş ışığı, ince yumuşak halka.
/// - Gökten Kediler: açık mavi geçiş, belli belirsiz bulutlar, ince yumuşak halka.
/// Varsayılan temada ekran olduğu gibi kalır (klasik).
enum ProfilTemasi: Equatable {
    case gokkusagi
    case cayir(gece: Bool)
    case tepe(ChatHillSky)
    case gokten

    static func secim(_ choice: ChatThemeChoice?, date: Date = .now, clock: PixelMeadowClock = .init()) -> ProfilTemasi? {
        guard let choice else { return nil }
        switch choice.id {
        case .plain: return nil
        case .rainbow: return .gokkusagi
        case .pixelMeadow: return .cayir(gece: clock.isNight(at: date))
        case .hillCat: return .tepe(choice.hillSky)
        case .skyCats: return .gokten
        }
    }

    /// Yazı ve simge renkleri sohbet çubuklarıyla aynı.
    var look: ChatThemeLook {
        switch self {
        case .gokkusagi: return .rainbow
        case .cayir(let gece): return gece ? .pixelNight : .pixelDay
        case .tepe(.golden): return .hillGolden
        case .tepe(.rose): return .hillRose
        case .tepe(.fire): return .hillFire
        case .gokten: return .skyCats
        }
    }

    var metin: Color { look.chromeText.color }
    var ikincil: Color { look.secondaryText.color }
    var ikon: Color { look.icon.color }
    var colorScheme: ColorScheme { look.colorScheme }
    var piksel: Bool {
        if case .cayir = self { return true }
        return false
    }

    /// Ekranın düz zemini (geçiş buna söner).
    var zemin: Color {
        switch self {
        case .gokkusagi: Color(hex: "#FBF0F6")
        case .cayir(let gece): Color(hex: gece ? "#0D1330" : "#EFF0DA")
        case .tepe(.golden): Color(hex: "#F7EADF")
        case .tepe(.rose): Color(hex: "#2D2443")
        case .tepe(.fire): Color(hex: "#331A22")
        case .gokten: Color(hex: "#EAF2FC")
        }
    }

    /// Satırların ve düğmelerin zemini.
    var blok: Color {
        switch self {
        case .gokkusagi, .gokten: .white.opacity(0.78)
        case .cayir(let gece): Color(hex: gece ? "#161E3E" : "#FBFAEE")
        case .tepe(.golden): .white.opacity(0.6)
        case .tepe(.rose): .white.opacity(0.07)
        case .tepe(.fire): ThemeRGBA.rgb(255, 220, 190, 0.07).color
        }
    }

    /// Blok (kart) köşesi: piksel temada kare.
    var kose: CGFloat { piksel ? 3 : 16 }

    /// Satır ayırıcısı: sohbetteki çubuk ayırıcısıyla aynı (gökkuşağında renkli).
    var ayirici: (stil: AnyShapeStyle, kalinlik: CGFloat) {
        switch self {
        case .tepe(.golden): return (AnyShapeStyle(ThemeRGBA.rgb(184, 100, 46, 0.16).color), 1)
        case .gokten: return (AnyShapeStyle(ThemeRGBA.rgb(59, 120, 200, 0.14).color), 1)
        default: return (look.separator.style, look.separator.width)
        }
    }

    /// Piksel temada düğmelerin ince çerçevesi (gece yok).
    var dugmeCercevesi: Color? {
        if case .cayir(false) = self { return Color(hex: "#7B5A36") }
        return nil
    }

    /// Tepedeki geçiş ve yüksekliği.
    var sis: (stops: [Gradient.Stop], boy: CGFloat) {
        switch self {
        case .gokkusagi:
            return ([.init(color: Color(hex: "#FCDDEB"), location: 0), .init(color: Color(hex: "#F1DDF6"), location: 0.4),
                     .init(color: zemin, location: 1)], 460)
        case .cayir(let gece):
            return ([.init(color: Color(hex: gece ? "#070C26" : "#8DB5F2"), location: 0),
                     .init(color: Color(hex: gece ? "#141C44" : "#C4D8F0"), location: 0.45),
                     .init(color: zemin, location: 1)], 400)
        case .tepe(let gok):
            let p = HillSkyPreset.preset(gok)
            return ([.init(color: p.mid.color, location: 0), .init(color: p.mid.mixed(with: p.low, 0.5).color, location: 0.2),
                     .init(color: p.low.color, location: 0.42), .init(color: p.horizon.color.opacity(0.85), location: 0.66),
                     .init(color: zemin, location: 1)], 640)
        case .gokten:
            return ([.init(color: Color(hex: "#9CC2EE"), location: 0), .init(color: Color(hex: "#BFD7F4"), location: 0.35),
                     .init(color: Color(hex: "#DDEAFA"), location: 0.6), .init(color: zemin, location: 1)], 520)
        }
    }

    enum Halka { case renkli([Color]), kare(Color), ince([Color]) }

    var halka: Halka {
        switch self {
        case .gokkusagi: .renkli([Color(hex: "#FF8FC6"), Color(hex: "#C58CFF"), Color(hex: "#8FB6FF")])
        case .cayir(let gece): .kare(Color(hex: gece ? "#3E5FAE" : "#5F9B37"))
        case .tepe(.golden): .ince([ThemeRGBA.rgb(247, 190, 140, 0.75).color, ThemeRGBA.rgb(214, 150, 140, 0.45).color])
        case .tepe(.rose): .ince([ThemeRGBA.rgb(248, 182, 206, 0.6).color, ThemeRGBA.rgb(160, 120, 200, 0.4).color])
        case .tepe(.fire): .ince([ThemeRGBA.rgb(255, 196, 130, 0.6).color, ThemeRGBA.rgb(190, 90, 90, 0.4).color])
        case .gokten: .ince([ThemeRGBA.rgb(200, 225, 255, 0.85).color, ThemeRGBA.rgb(120, 165, 225, 0.45).color])
        }
    }

    /// Avatarın dış boyu (halka dahil).
    static let avatarBoyu: CGFloat = 112

    /// Başlığın üst boşluğu: gökkuşağı yayı avatarın üstüne taşar, satırın içinde kalsın.
    var ustBosluk: CGFloat {
        if case .gokkusagi = self { return Self.susAvatarMerkezi.y - Self.gokkusagiTepesi - Self.avatarBoyu / 2 + 4 }
        return 24
    }

    // Süslerin çizim alanı (önizlemedeki ölçüler): 390 × 320, avatarın merkezi (195, 150).
    static let susAlani = CGSize(width: 390, height: 320)
    static let susAvatarMerkezi = CGPoint(x: 195, y: 150)
    /// Gökkuşağı yayının merkezi ve yarıçapları; tepesi `gokkusagiTepesi`.
    static let gokkusagiMerkezi = CGPoint(x: 195, y: 164)
    static let gokkusagiYaricap: ClosedRange<CGFloat> = 92...126
    static var gokkusagiTepesi: CGFloat { gokkusagiMerkezi.y - gokkusagiYaricap.upperBound }
}

// MARK: - Zemin

/// Ekranın arkası: düz zemin, tepede temanın renk geçişi ve küçük ekler. Kaydırınca yerinde kalır.
struct ProfilTemaZemini: View {
    let tema: ProfilTemasi

    var body: some View {
        ZStack(alignment: .top) {
            tema.zemin
            LinearGradient(stops: tema.sis.stops, startPoint: .top, endPoint: .bottom)
                .frame(height: tema.sis.boy)
            ekler
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var ekler: some View {
        switch tema {
        case .gokkusagi:
            // Tepeden vuran sıcak ışık.
            RadialGradient(colors: [Color(hex: "#FFF4D6").opacity(0.95), .clear], center: .top, startRadius: 0, endRadius: 240)
                .frame(height: 260)
                .scaleEffect(x: 1, y: 0.75, anchor: .top)
        case .cayir(let gece):
            if gece {
                PikselYildizlar().frame(height: 300)
            } else {
                Image("TemaCayirBulut").resizable().scaledToFit()
                    .frame(width: 300)
                    .blur(radius: 22)
                    .opacity(0.5)
                    .offset(x: 110, y: 50)
            }
            PikselGokCismi(gece: gece)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, 46)
                .padding(.top, 112)
        case .gokten:
            Image("TemaGoktenBulut").resizable().scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 520, alignment: .top)
                .clipped()
                .blur(radius: 26)
                .opacity(0.45)
                .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom))
        case .tepe:
            EmptyView()
        }
    }
}

// MARK: - Avatar

/// Temaya göre çerçeveli avatar: gökkuşağı halkası, piksel kare çerçeve ya da ince yumuşak halka.
struct ProfilTemaAvatari: View {
    let tema: ProfilTemasi
    let name: String
    let photoURL: String?
    var presence: ChatPresenceStatus = .unknown

    private let boy = ProfilTemasi.avatarBoyu

    var body: some View {
        Group {
            switch tema.halka {
            case .renkli(let renkler):
                avatar(Circle(), boyu: boy - 16)
                    .padding(4)
                    .background(tema.zemin, in: Circle())
                    .padding(4)
                    .background(LinearGradient(colors: renkler, startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
            case .kare(let renk):
                avatar(Rectangle(), boyu: boy - 14)
                    .padding(3)
                    .background(tema.zemin)
                    .padding(4)
                    .background(renk)
            case .ince(let renkler):
                avatar(Circle(), boyu: boy - 11)
                    .padding(1.5)
                    .background(LinearGradient(colors: renkler, startPoint: UnitPoint(x: 0.3, y: 0), endPoint: UnitPoint(x: 0.7, y: 1)), in: Circle())
                    .frame(width: boy, height: boy)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if presence != .unknown {
                Circle()
                    .fill(presence.isOnline ? Color.ftOnline : Color.ftOffline)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().strokeBorder(tema.zemin, lineWidth: 4))
                    .offset(x: tema.piksel ? 4 : -4, y: tema.piksel ? 4 : -4)
                    .animation(.easeInOut(duration: 0.3), value: presence.isOnline)
            }
        }
        .accessibilityHidden(true)
    }

    private func avatar<S: Shape>(_ sekil: S, boyu: CGFloat) -> some View {
        ZStack {
            sekil.fill(tema.blok)
            sekil.fill(tema.ikon.opacity(0.12))
            if let url = photoURL.flatMap(URL.init(string:)) {
                RemoteAvatarImage(url: url) { basHarfler }
            } else {
                basHarfler
            }
        }
        .frame(width: boyu, height: boyu)
        .clipShape(sekil)
    }

    private var basHarfler: some View {
        let harfler = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
        return Group {
            if harfler.isEmpty {
                Image(systemName: "person.fill")
            } else {
                Text(harfler)
            }
        }
        .font(tema.piksel ? .system(size: 38, weight: .bold) : .system(size: 40, weight: .semibold, design: .serif))
        .foregroundStyle(tema.ikon)
    }
}

// MARK: - Avatarın çevresindeki süsler

/// Önizlemedeki ölçülerle 390 × 320'lik alanda çizilir; avatarın merkezi (195, 150). Hareketi azalt açıksa durur.
struct ProfilTemaSusleri: View {
    let tema: ProfilTemasi
    /// false: avatarın arkasındakiler (yay, güneş); true: önündekiler (çiçekler, kelebekler, ateş böcekleri).
    var on = false
    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: hareketiAzalt)) { ctx in
            let t = hareketiAzalt ? 0 : ctx.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .topLeading) {
                switch (tema, on) {
                case (.gokkusagi, false): gokkusagi(t)
                case (.cayir(let gece), true): cayir(gece: gece, t: t)
                case (.tepe(let gok), false): gunes(gok)
                default: EmptyView()
                }
            }
            .frame(width: ProfilTemasi.susAlani.width, height: ProfilTemasi.susAlani.height, alignment: .topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // Gökkuşağı: ışıltılı yay, uçlarında bulutlar, pırıltılar.
    @ViewBuilder
    private func gokkusagi(_ t: Double) -> some View {
        GokkusagiYayi().blur(radius: 9).opacity(0.55)
        GokkusagiYayi().blur(radius: 0.8).opacity(0.92)
        GokkusagiBulutu().frame(width: 86, height: 50).position(x: 76, y: 160)
        GokkusagiBulutu().frame(width: 86, height: 50).scaleEffect(x: -1).position(x: 314, y: 160)
        ForEach(0..<Self.piriltilar.count, id: \.self) { i in pirilti(i, t: t) }
    }

    private func pirilti(_ i: Int, t: Double) -> some View {
        let p = Self.piriltilar[i]
        let u: Double = (1 - cos(2 * Double.pi * (t / 3.2 + p.gecikme))) / 2
        let olcek: CGFloat = CGFloat(0.7 + 0.3 * u)
        return Pirilti()
            .fill(Color(hex: "#FFF6D8"))
            .frame(width: p.r * 2, height: p.r * 2)
            .shadow(color: Color(hex: "#F08CBE").opacity(0.95), radius: 2)
            .shadow(color: Color(hex: "#FFC878").opacity(0.6), radius: 5)
            .scaleEffect(olcek)
            .opacity(0.35 + 0.65 * u)
            .position(x: p.x, y: p.y)
    }

    private static let piriltilar: [(x: CGFloat, y: CGFloat, r: CGFloat, gecikme: Double)] = [
        (82, 70, 7, 0), (310, 76, 6, 0.4), (290, 44, 4, 0.66), (106, 112, 4, 0.22), (64, 106, 3, 0.56)
    ]

    // Piksel Çayır: avatarın köşelerinde çiçekler; gündüz kelebekler, gece ateş böcekleri.
    @ViewBuilder
    private func cayir(gece: Bool, t: Double) -> some View {
        Canvas { ctx, _ in PikselCizim.cicekler(&ctx, gece: gece) }
            .frame(width: ProfilTemasi.susAlani.width, height: ProfilTemasi.susAlani.height)
            .zIndex(2)
        if gece {
            ForEach(0..<Self.bocekler.count, id: \.self) { i in atesBocegi(i, t: t) }
        } else {
            ForEach(0..<Self.kelebekler.count, id: \.self) { i in kelebek(i, t: t) }
        }
    }

    private func atesBocegi(_ i: Int, t: Double) -> some View {
        let p: CGPoint = Self.bocekler[i]
        let faz: Double = t / 3.4 + Double(i) * 0.26
        let u: CGFloat = CGFloat((1 - cos(2 * Double.pi * faz)) / 2)
        return Rectangle()
            .fill(Color(hex: "#E8F59A"))
            .frame(width: 4, height: 4)
            .shadow(color: Color(hex: "#DCF58C").opacity(0.7), radius: 4)
            .opacity(Double(0.25 + 0.75 * u))
            .position(x: p.x + 3 * u, y: p.y - 6 * u)
    }

    private func kelebek(_ i: Int, t: Double) -> some View {
        let k = Self.kelebekler[i]
        let d: Double = Double(i)
        let kapali: Bool = Int((t + d * 0.8) / 0.8) % 2 == 0
        let x: CGFloat = k.x + 4 * CGFloat(sin(t / 2.3 + d))
        let y: CGFloat = k.y + 3 * CGFloat(sin(t / 1.7 + d * 2))
        return PikselKelebek(renk: k.renk, kapali: kapali).position(x: x, y: y)
    }

    private static let bocekler: [CGPoint] = [CGPoint(x: 70, y: 244), CGPoint(x: 322, y: 230), CGPoint(x: 44, y: 294),
                                              CGPoint(x: 352, y: 306), CGPoint(x: 292, y: 280)]
    private static let kelebekler: [(x: CGFloat, y: CGFloat, renk: Color)] = [(69, 122, Color(hex: "#F29BC2")),
                                                                            (323, 152, Color(hex: "#8FB8F0"))]

    // Tepedeki Kedi: avatarın arkasında alçak güneş ışığı.
    private func gunes(_ gok: ChatHillSky) -> some View {
        let renk: Color = switch gok {
        case .golden: ThemeRGBA.rgb(255, 214, 150, 0.95).color
        case .rose: ThemeRGBA.rgb(250, 178, 200, 0.7).color
        case .fire: ThemeRGBA.rgb(255, 176, 100, 0.7).color
        }
        return RadialGradient(colors: [renk, renk.opacity(0.35), .clear], center: .center, startRadius: 0, endRadius: 100)
            .frame(width: 200, height: 200)
            .position(ProfilTemasi.susAvatarMerkezi)
    }
}

/// Altı pastel bantlı yarım yay (dıştan içe pembe → lila).
struct GokkusagiYayi: View {
    static let bantlar = ["#FFA6C8", "#FFC7A0", "#FFE89A", "#B9EBB0", "#A7D3FA", "#C3B2FA"]

    var body: some View {
        Canvas { ctx, _ in
            let c = ProfilTemasi.gokkusagiMerkezi, r = ProfilTemasi.gokkusagiYaricap
            let bant = (r.upperBound - r.lowerBound) / CGFloat(Self.bantlar.count)
            for (i, hex) in Self.bantlar.enumerated() {
                var yol = Path()
                yol.addArc(center: c, radius: r.upperBound - bant * (CGFloat(i) + 0.5),
                           startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                ctx.stroke(yol, with: .color(Color(hex: hex)), lineWidth: bant + 0.6)
            }
        }
        .frame(width: ProfilTemasi.susAlani.width, height: ProfilTemasi.susAlani.height)
    }
}

/// Kabarık bulut: üstü beyaz, altı lila; üstte ışık, altta gölge çizgisi.
struct GokkusagiBulutu: View {
    var body: some View {
        ZStack {
            BulutSekli().fill(LinearGradient(stops: [.init(color: .white, location: 0), .init(color: Color(hex: "#FFF7FB"), location: 0.6),
                                                     .init(color: Color(hex: "#EBD6F0"), location: 1)],
                                             startPoint: .top, endPoint: .bottom))
            Path { p in
                p.move(to: CGPoint(x: 30, y: 26)); p.addCurve(to: CGPoint(x: 50, y: 19), control1: CGPoint(x: 33, y: 18), control2: CGPoint(x: 44, y: 15))
            }
            .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            .frame(width: 100, height: 58)
            .scaleEffect(0.86)
        }
        .shadow(color: ThemeRGBA.rgb(196, 120, 180, 0.32).color, radius: 6, y: 5)
    }
}

struct BulutSekli: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 100, sy = rect.height / 58
        func n(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var p = Path()
        p.move(to: n(15, 52))
        p.addCurve(to: n(12, 34), control1: n(4, 52), control2: n(1, 38))
        p.addCurve(to: n(33, 22), control1: n(9, 22), control2: n(24, 15))
        p.addCurve(to: n(66, 20), control1: n(37, 7), control2: n(60, 5))
        p.addCurve(to: n(86, 33), control1: n(75, 13), control2: n(90, 20))
        p.addCurve(to: n(85, 52), control1: n(98, 34), control2: n(99, 52))
        p.closeSubpath()
        return p
    }
}

/// Dört köşeli pırıltı.
struct Pirilti: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY), r = min(rect.width, rect.height) / 2
        func n(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * r / 10, y: c.y + y * r / 10) }
        var p = Path()
        p.move(to: n(0, -10))
        p.addCurve(to: n(10, 0), control1: n(1, -2), control2: n(2, -1))
        p.addCurve(to: n(0, 10), control1: n(2, 1), control2: n(1, 2))
        p.addCurve(to: n(-10, 0), control1: n(-1, 2), control2: n(-2, 1))
        p.addCurve(to: n(0, -10), control1: n(-2, -1), control2: n(-1, -2))
        p.closeSubpath()
        return p
    }
}

// MARK: - Piksel çizimler

enum PikselCizim {
    static func kare(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ renk: Color) {
        ctx.fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(renk))
    }

    /// 4 pt'lik kareli tek çiçek (3 × 8 hücre).
    static func cicek(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, yaprak: Color, orta: Color, sap: Color) {
        let h: [(CGFloat, CGFloat, CGFloat, CGFloat, Color)] = [
            (1, 3, 1, 5, sap), (0, 5, 1, 1, sap), (2, 6, 1, 1, sap),
            (1, 0, 1, 1, yaprak), (0, 1, 1, 1, yaprak), (2, 1, 1, 1, yaprak), (1, 2, 1, 1, yaprak), (1, 1, 1, 1, orta)
        ]
        for (a, b, w, hh, renk) in h { kare(&ctx, x + a * 4, y + b * 4, w * 4, hh * 4, renk) }
    }

    static func ot(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ renk: Color) {
        kare(&ctx, x, y + 3, 3, 6, renk); kare(&ctx, x + 3, y, 3, 9, renk); kare(&ctx, x + 6, y + 3, 3, 6, renk)
    }

    /// Avatarın iki alt köşesinde çiçek öbekleri (süs alanında).
    static func cicekler(_ ctx: inout GraphicsContext, gece: Bool) {
        let sap = Color(hex: gece ? "#2F5A3A" : "#4D7A2A"), orta = Color(hex: gece ? "#C9C08A" : "#F2D24B")
        let c = (gece ? ["#6E7BB8", "#9AA4D8", "#7F6AA8", "#8C94C8", "#6E7BB8"] : ["#D8443A", "#F4F1E6", "#E77DB0", "#5B7FD9", "#D8443A"])
            .map { Color(hex: $0) }
        cicek(&ctx, 110, 178, yaprak: c[0], orta: orta, sap: sap)
        cicek(&ctx, 124, 168, yaprak: c[1], orta: orta, sap: sap)
        ot(&ctx, 100, 200, sap)
        cicek(&ctx, 137, 184, yaprak: c[2], orta: orta, sap: sap)
        cicek(&ctx, 242, 172, yaprak: c[3], orta: orta, sap: sap)
        cicek(&ctx, 256, 182, yaprak: c[4], orta: orta, sap: sap)
        ot(&ctx, 268, 200, sap)
        cicek(&ctx, 232, 190, yaprak: c[1], orta: orta, sap: sap)
    }

    /// Çimen şeridinin 32 × 14'lük karosu.
    static func cimenKarosu(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, gece: Bool) {
        let g = Color(hex: gece ? "#2F5A3A" : "#5F9B37"), k = Color(hex: gece ? "#203F2A" : "#4D7A2A"),
            c = Color(hex: gece ? "#9FB4FF" : "#F2D24B")
        kare(&ctx, x, y + 8, 32, 6, g); kare(&ctx, x, y + 12, 32, 2, k)
        for (a, b, h) in [(2.0, 6.0, 2.0), (4, 4, 4), (12, 6, 2), (26, 4, 4), (28, 6, 2)] as [(CGFloat, CGFloat, CGFloat)] {
            kare(&ctx, x + a, y + b, 2, h, g)
        }
        kare(&ctx, x + 18, y + 4, 2, 4, k)
        kare(&ctx, x + 18, y + 2, 2, 2, c)
        kare(&ctx, x + 16, y + 2, 2, 2, c.opacity(0.55)); kare(&ctx, x + 20, y + 2, 2, 2, c.opacity(0.55))
    }

    /// Yürüyen piksel kedi (12 × 8 hücre, 3 pt); `adim` iki bacak karesinden hangisi.
    static let kediGovde = ["X........X.X", "X.......XXXX", "X.......XXEX", ".XXXXXXXXXXX", ".XXXXXXXXXX.", ".XSXXSXXSXX."]
    static let kediBacak = [[".X.X....X.X.", ".X.X....X.X."], ["..X.X..X.X..", "..X.X..X.X.."]]

    static func kedi(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, adim: Int, gece: Bool) {
        let renk: [Character: Color] = gece
            ? ["X": Color(hex: "#5B6178"), "S": Color(hex: "#3E4357"), "E": Color(hex: "#F2D24B")]
            : ["X": Color(hex: "#E8A25A"), "S": Color(hex: "#C07034"), "E": Color(hex: "#2F2A1E")]
        for (sy, satir) in (kediGovde + kediBacak[adim % 2]).enumerated() {
            for (sx, h) in satir.enumerated() where h != "." {
                if let r = renk[h] { kare(&ctx, x + CGFloat(sx) * 3, y + CGFloat(sy) * 3, 3, 3, r) }
            }
        }
    }
}

/// Gündüz kare güneş, gece kare ay (sağ üstte).
struct PikselGokCismi: View {
    let gece: Bool

    var body: some View {
        Canvas { ctx, _ in
            if gece {
                PikselCizim.kare(&ctx, 0, 0, 36, 36, Color(hex: "#E9E6CF").opacity(0.12))
                PikselCizim.kare(&ctx, 4, 4, 28, 28, Color(hex: "#E9E6CF"))
                for (x, y, s) in [(8.0, 8.0, 8.0), (20, 20, 4), (10, 22, 4)] as [(CGFloat, CGFloat, CGFloat)] {
                    PikselCizim.kare(&ctx, x, y, s, s, Color(hex: "#CFCBB0"))
                }
            } else {
                PikselCizim.kare(&ctx, 0, 0, 36, 36, Color(hex: "#FFE27A").opacity(0.18))
                PikselCizim.kare(&ctx, 4, 4, 28, 28, Color(hex: "#FFE27A"))
                PikselCizim.kare(&ctx, 8, 8, 20, 20, Color(hex: "#FFF3B8"))
            }
        }
        .frame(width: 36, height: 36)
    }
}

/// Gece göğündeki sabit piksel yıldızlar.
struct PikselYildizlar: View {
    private static let yerler: [(CGFloat, CGFloat, CGFloat)] = [(0.09, 0.30, 3), (0.18, 0.62, 2), (0.30, 0.18, 2), (0.53, 0.12, 2),
                                                               (0.67, 0.68, 2), (0.77, 0.24, 3), (0.88, 0.50, 2), (0.08, 0.86, 2),
                                                               (0.91, 0.90, 2), (0.42, 0.40, 2)]
    var body: some View {
        Canvas { ctx, size in
            for (x, y, s) in Self.yerler {
                PikselCizim.kare(&ctx, (x * size.width).rounded(), (y * size.height).rounded(), s, s, Color(hex: "#DDE4FF"))
            }
        }
    }
}

/// İki renkli piksel kelebek; kanatlar açılıp kapanır.
struct PikselKelebek: View {
    let renk: Color
    let kapali: Bool

    var body: some View {
        Canvas { ctx, _ in
            let k: CGFloat = kapali ? 4 : 8
            PikselCizim.kare(&ctx, 8 - k, 0, k, 8, renk)
            PikselCizim.kare(&ctx, 8 - k, 8, k, 8, renk.opacity(0.7))
            PikselCizim.kare(&ctx, 8, 4, 6, 12, Color(hex: "#3A2A1C"))
            PikselCizim.kare(&ctx, 14, 0, k, 8, renk)
            PikselCizim.kare(&ctx, 14, 8, k, 8, renk.opacity(0.7))
        }
        .frame(width: 22, height: 16)
    }
}

/// Düğmelerin altındaki piksel çimen şeridi; üstünden ara sıra bir kedi geçer
/// (28 sn'de bir: 9 sn'de soldan sağa yürür, sonra görünmez).
struct PikselCimenSeridi: View {
    let gece: Bool
    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt

    static let boy: CGFloat = 38
    static let dongu = 28.0
    static let yurume = 9.0

    /// Kedinin şeritteki sol kenarı; görünmüyorsa nil.
    static func kediKonumu(zaman t: Double, genislik: CGFloat) -> CGFloat? {
        let u = (t - 3).truncatingRemainder(dividingBy: dongu)
        let faz = u < 0 ? u + dongu : u
        guard faz < yurume else { return nil }
        return -50 + (genislik + 100) * CGFloat(faz / yurume)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: hareketiAzalt)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            Canvas { g, size in
                if !hareketiAzalt, let x = Self.kediKonumu(zaman: t, genislik: size.width) {
                    PikselCizim.kedi(&g, x: x.rounded(), y: 10, adim: Int(t / 0.25), gece: gece)
                }
                var x: CGFloat = 0
                while x < size.width {
                    PikselCizim.cimenKarosu(&g, x: x, y: 24, gece: gece)
                    x += 32
                }
            }
        }
        .frame(height: Self.boy)
        .accessibilityHidden(true)
    }
}

// MARK: - Ortak parçalar (kişi ekranı ve alt ekranları)

extension Optional where Wrapped == ProfilTemasi {
    var metinRengi: Color { self?.metin ?? Color.ftText }
    var ikincilRengi: Color { self?.ikincil ?? Color.ftTextSecondary }
    var ikonRengi: Color { self?.ikon ?? Color.ftAccentLight }
    var blokRengi: Color { self?.blok ?? Color.ftCard }
}

extension View {
    /// Temalıda `ProfilTemaZemini`, şeffaf üst çubuk ve tema rengi; varsayılanda uygulamanın zemini.
    @ViewBuilder
    func profilZemini(_ tema: ProfilTemasi?) -> some View {
        if let tema {
            background { ProfilTemaZemini(tema: tema) }
                .toolbarBackground(.hidden, for: .navigationBar)
                .toolbarColorScheme(tema.colorScheme, for: .navigationBar)
                .tint(tema.ikon)
                // Sistem denetimleri (bölümlü seçici, boş durum) temanın açık/koyu haline uysun.
                .environment(\.colorScheme, tema.colorScheme)
        } else {
            ftScreenBackground()
        }
    }

    /// Temanın blok zemini (piksel: kare köşe ve ince çerçeve).
    func profilBlogu(_ tema: ProfilTemasi) -> some View {
        background(tema.blok, in: RoundedRectangle(cornerRadius: tema.kose, style: .continuous))
            .overlay {
                if let cerceve = tema.dugmeCercevesi {
                    RoundedRectangle(cornerRadius: tema.kose).strokeBorder(cerceve, lineWidth: 2)
                }
            }
    }
}

/// Satırlar arası ayırıcı: temalıda temanın çizgisi, varsayılanda klasik fırça çizgisi.
struct ProfilAyirici: View {
    let tema: ProfilTemasi?
    var tohum = 1

    var body: some View {
        if let tema {
            Rectangle().fill(tema.ayirici.stil).frame(height: tema.ayirici.kalinlik).accessibilityHidden(true)
        } else {
            FircaAyirici(tohum: tohum)
        }
    }
}
