import SwiftUI

/// Uyku hedefi tutunca 3B ayın tepesinde yatan tekir kedi (2026-12-04; önizleme https://claude.ai/artifact/G3c5Fj37ZTmrkn2aQ6AoCW).
///
/// Ay (`UykuAyi`) değişmez; kedi onun üstüne katmandır. Kedi kullanıcının çizimi: gövde `AyKediGovde`,
/// kuyruk ayrı katman `AyKediKuyruk` (sallanabilsin diye; ikisi aynı tuvalde). Biçimi korunsun diye bükülmez:
/// 130 pt genişlikte, yatış çizgisi ayın tepesine 5 pt gömülü, 4° sağa eğik ve 2 pt aşağıda durur; böylece
/// çenesi de arka ayakları da aya değer. Altında aya düşen yumuşak bir temas gölgesi var.
///
/// Hareketler: hedef tutunca süzülüp konar (1 sn), nefes alır (4,2 sn), kuyruğu sallanır (3,8 sn), üstünde
/// küçük "z"ler uçar; hedefin altına inince kalkıp gider (0,55 sn). Ölçüler 200 pt'lik aya göre, `boy` ile ölçeklenir.
@MainActor
struct AyKedisi: View {
    let gorunur: Bool
    var boy: CGFloat = 200

    /// Kedinin ay kutusundaki yeri (200 pt'lik ayda): sol üst köşe ve boyut.
    static let cerceve = CGRect(x: 100 - 210 * 130.0 / 560, y: 11 - 250 * 130.0 / 560, width: 130, height: 390 * 130.0 / 560)
    /// Eğim ekseni: yatış çizgisinin ortası (ayın tepesi).
    static let egimEkseni = UnitPoint(x: 48.75 / 130, y: 58 / (390 * 130.0 / 560))
    static let kuyrukEkseni = UnitPoint(x: 490.0 / 560, y: 190.0 / 390)
    static let gelisSuresi = 1.0
    static let gidisSuresi = 0.55

    private enum Hal { case geliyor, gidiyor }

    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt
    @State private var hal: Hal?
    @State private var baslangic = Date.distantPast
    @State private var oynatma = 0

    var body: some View {
        let f = boy / 200
        let c = Self.cerceve
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: hal == nil || hareketiAzalt)) { ctx in
            let t = ctx.date.timeIntervalSince(baslangic)
            let g = gelis(t)
            ZStack(alignment: .topLeading) {
                temasGolgesi(f: f, t: t)
                ZStack(alignment: .topLeading) {
                    kedi(t: hareketiAzalt ? 0 : t, f: f)
                        .rotationEffect(.degrees(4), anchor: Self.egimEkseni)
                        .offset(x: -1 * f, y: 2 * f)
                    zler(t: t, f: f)
                }
                .frame(width: c.width * f, height: c.height * f, alignment: .topLeading)
                .scaleEffect(x: g.sx, y: g.sy, anchor: .center)
                .offset(x: c.minX * f, y: c.minY * f + g.ty)
                .opacity(g.opaklik)
            }
            .frame(width: boy, height: boy, alignment: .topLeading)
        }
        .frame(width: boy, height: boy)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { if gorunur { oynat(.geliyor) } }
        .onChange(of: gorunur) { _, yeni in oynat(yeni ? .geliyor : .gidiyor) }
    }

    private func kedi(t: Double, f: CGFloat) -> some View {
        let c = Self.cerceve
        // Kuyruk -3° … 5° arası; gövde nefes alır.
        let kuyruk = 1 - 4 * cos(2 * .pi * t / 3.8)
        let nefes = (1 - cos(2 * .pi * t / 4.2)) / 2
        return ZStack(alignment: .topLeading) {
            Image("AyKediKuyruk").resizable().interpolation(.high)
                .frame(width: c.width * f, height: c.height * f)
                .rotationEffect(.degrees(kuyruk), anchor: Self.kuyrukEkseni)
            Image("AyKediGovde").resizable().interpolation(.high)
                .frame(width: c.width * f, height: c.height * f)
                .scaleEffect(x: 1 + 0.012 * nefes, y: 1 + 0.028 * nefes, anchor: UnitPoint(x: 0.5, y: 0.64))
        }
    }

    /// Başının üstünden uçan üç "z" (4,2 sn döngü, 1,4 sn arayla).
    @ViewBuilder
    private func zler(t: Double, f: CGFloat) -> some View {
        if !hareketiAzalt, hal == .geliyor, t > Self.gelisSuresi {
            let yerler = [CGPoint(x: 56, y: -8), CGPoint(x: 64, y: -16), CGPoint(x: 71, y: -23)]
            let boylar: [CGFloat] = [17, 14, 12]
            ForEach(0..<3, id: \.self) { i in
                let yer = yerler[i]
                let u = ((t - Self.gelisSuresi - Double(i) * 1.4) / 4.2).truncatingRemainder(dividingBy: 1)
                let k = u < 0 ? 0 : u * u   // ease-in
                let opaklik = u < 0 ? 0 : (u < 0.25 ? u / 0.25 * 0.9 : 0.9 * (1 - (u - 0.25) / 0.75))
                Text("z")
                    .font(.system(size: boylar[i] * f, weight: .semibold, design: .serif).italic())
                    .foregroundStyle(Color(hex: "#8A6A4A"))
                    .opacity(opaklik)
                    .offset(x: (yer.x + 16 * k) * f, y: (yer.y - 34 * k) * f)
            }
        }
    }

    /// Kedinin altında aya düşen gölge; ayın dairesiyle kırpılır.
    private func temasGolgesi(f: CGFloat, t: Double) -> some View {
        let opaklik: Double = switch hal {
        case .geliyor: hareketiAzalt ? 1 : min(max((t - 0.45) / 0.5, 0), 1)
        case .gidiyor: max(0, 1 - t / Self.gidisSuresi)
        case nil: 0
        }
        return Ellipse()
            .fill(EllipticalGradient(colors: [Color(hex: "#28180C").opacity(0.55), Color(hex: "#28180C").opacity(0)],
                                     center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
            .frame(width: 112 * f, height: 26 * f)
            .position(x: 100 * f, y: 13 * f)
            .frame(width: boy, height: boy)
            .mask(Circle().frame(width: 187 * f, height: 187 * f))
            .opacity(opaklik)
    }

    // MARK: - Geliş / gidiş

    private struct Gelis { var ty = 0.0, sx = 1.0, sy = 1.0, opaklik = 1.0 }

    private func gelis(_ t: Double) -> Gelis {
        guard let hal else { return Gelis(opaklik: 0) }
        if hareketiAzalt { return hal == .geliyor ? Gelis() : Gelis(opaklik: 0) }
        switch hal {
        case .geliyor:
            let u = t / Self.gelisSuresi
            if u >= 1 { return Gelis() }
            let opaklik = min(u / 0.25, 1)
            let f = boy / 200
            if u < 0.62 {
                let k = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.3, y: 0), endControlPoint: UnitPoint(x: 0.6, y: 1)).value(at: u / 0.62)
                return Gelis(ty: -90 * f * (1 - k), sx: 1 + 0.05 * k, sy: 1 - 0.07 * k, opaklik: opaklik)
            }
            if u < 0.8 {
                let k = (u - 0.62) / 0.18
                return Gelis(ty: -5 * f * k, sx: 1.05 - 0.07 * k, sy: 0.93 + 0.09 * k, opaklik: 1)
            }
            let k = (u - 0.8) / 0.2
            return Gelis(ty: -5 * f * (1 - k), sx: 0.98 + 0.02 * k, sy: 1.02 - 0.02 * k, opaklik: 1)
        case .gidiyor:
            let u = min(t / Self.gidisSuresi, 1)
            return Gelis(ty: -40 * (boy / 200) * u, sx: 1 - 0.1 * u, sy: 1 - 0.1 * u, opaklik: 1 - u)
        }
    }

    private func oynat(_ yeni: Hal) {
        if yeni == .gidiyor, hal == nil { return }
        hal = yeni
        baslangic = .now
        oynatma += 1
        guard yeni == .gidiyor else { return }
        let kimlik = oynatma
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.gidisSuresi))
            if oynatma == kimlik { hal = nil }
        }
    }
}
