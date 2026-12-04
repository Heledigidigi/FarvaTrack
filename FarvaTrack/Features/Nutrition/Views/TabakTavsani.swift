import SwiftUI

/// Beslenme tabağına düşen tombul tavşan (2026-12-04; önizleme https://claude.ai/artifact/G3c5Fj37ZTmrkn2aQ6AoCW).
///
/// - Günün kalorisi hedefin %130'unu geçince yukarıdan tabağın ortasına düşer: tabağa çarpınca hafifçe ezilir,
///   bir kez seker, sonra yerinde nefes alır.
/// - Dokununca zıplayıp sağ kenardan gider; kalori okunur. O gün bir daha düşmez. Kalori %130'un altına inip
///   yeniden geçerse tekrar gelir.
/// - Görsel kullanıcının fotoğrafı (`TavsanTabak`, arka planı temizlendi); temadan bağımsız.
///
/// Kareler önizlemedekiyle aynı (CSS `dus`, `nefes`, `kac`). Ölçüler 250 pt'lik `SusluTabak`a göre.
@MainActor
struct TabakTavsani: View {
    let kalori: Double
    let hedef: Int
    /// Tabağın gösterdiği gün (gün başı). "O gün bir daha düşmez" bu güne göre tutulur.
    let gun: Date

    static let esik = 1.3
    static let boyut = CGSize(width: 204, height: 204 * 512.0 / 612.0)
    /// Görselin ağırlık merkezi (%51,8 · %53,3) tabağın merkezine gelsin diye kaydırma.
    static let kayma = CGSize(width: (0.5 - 0.518) * 204, height: (0.5 - 0.533) * 204 * 512.0 / 612.0)
    /// Tabaktaki gölgenin merkezi (tabak merkezinin altında).
    static let golgeY: CGFloat = 66
    static let dusmeSuresi = 1.15
    static let kacmaSuresi = 0.62

    static func gelmeli(kalori: Double, hedef: Int) -> Bool {
        hedef > 0 && kalori >= Double(hedef) * esik
    }

    enum Hal: Equatable { case geliyor, kaciyor }

    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt
    /// Tavşanın dokunularak gönderildiği gün (gün başının `timeIntervalSince1970` değeri; 0 = yok).
    @AppStorage("beslenme.tavsanGittigiGun") private var gittigiGun: Double = 0
    @State private var hal: Hal?
    @State private var baslangic = Date.distantPast
    @State private var oynatma = 0

    private var gunAnahtari: Double { gun.timeIntervalSince1970 }
    private var ustte: Bool { Self.gelmeli(kalori: kalori, hedef: hedef) }

    var body: some View {
        TimelineView(.animation(paused: hal == nil || hareketiAzalt)) { ctx in
            let p = poz(ctx.date)
            ZStack {
                Ellipse()
                    .fill(EllipticalGradient(colors: [OzetRenk.golge.opacity(0.42), OzetRenk.golge.opacity(0)],
                                             center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                    .frame(width: 176, height: 30)
                    .scaleEffect(x: p.golgeX, y: p.golgeY)
                    .opacity(p.golgeOpaklik)
                    .offset(y: Self.golgeY)
                    .allowsHitTesting(false)
                Image("TavsanTabak")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: Self.boyut.width, height: Self.boyut.height)
                    .scaleEffect(x: p.sx, y: p.sy, anchor: .bottom)
                    .shadow(color: OzetRenk.golge.opacity(0.28), radius: 1, x: 1, y: 2)
                    .shadow(color: OzetRenk.golge.opacity(0.2), radius: 9, x: 3, y: 9)
                    .opacity(p.opaklik)
                    .offset(x: Self.kayma.width + p.tx, y: Self.kayma.height + p.ty)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in kac() })
                    .allowsHitTesting(hal == .geliyor)
                    .accessibilityElement()
                    .accessibilityLabel("Tavşan tabağın üstünde")
                    .accessibilityHint("Kaloriyi görmek için tavşanı gönder")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { kac() }
                    .accessibilityHidden(hal != .geliyor)
            }
        }
        .frame(width: 250, height: 250)
        .onAppear(perform: guncelle)
        .onChange(of: ustte) { _, _ in guncelle() }
        .onChange(of: gun) { _, _ in hal = nil; guncelle() }
    }

    // MARK: - Oynatma

    private func guncelle() {
        if ustte {
            if hal == nil, gittigiGun != gunAnahtari { oynat(.geliyor) }
        } else {
            hal = nil
            // Eşiğin altına inince o günün "gönderildi" kaydı silinir: yeniden geçerse tekrar düşer.
            if gittigiGun == gunAnahtari { gittigiGun = 0 }
        }
    }

    private func kac() {
        guard hal == .geliyor else { return }
        Haptics.impact(.soft)
        gittigiGun = gunAnahtari
        oynat(.kaciyor)
        let kimlik = oynatma
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.kacmaSuresi))
            if oynatma == kimlik { hal = nil }
        }
    }

    private func oynat(_ yeni: Hal) {
        hal = yeni
        baslangic = .now
        oynatma += 1
    }

    private func poz(_ an: Date) -> TavsanPozu {
        guard let hal else { return TavsanPozu(opaklik: 0, golgeOpaklik: 0) }
        if hareketiAzalt { return hal == .geliyor ? TavsanPozu() : TavsanPozu(opaklik: 0, golgeOpaklik: 0) }
        return Self.poz(hal: hal, sure: an.timeIntervalSince(baslangic))
    }

    /// Hal başladıktan `sure` saniye sonraki duruş (testlerde de kullanılır).
    static func poz(hal: Hal, sure: Double) -> TavsanPozu {
        switch hal {
        case .geliyor:
            if sure < dusmeSuresi { return TavsanKare.ornek(dusme, sure / dusmeSuresi) }
            // Yerleştikten sonra nefes (3,6 sn).
            let s = (1 - cos(2 * .pi * (sure - dusmeSuresi) / 3.6)) / 2
            return TavsanPozu(sx: 1 + 0.014 * s, sy: 1 - 0.014 * s)
        case .kaciyor:
            var p = TavsanKare.ornek(kacma, min(sure / kacmaSuresi, 1))
            p.golgeOpaklik = max(0, 1 - sure / 0.4)
            p.golgeX = 1 - 0.6 * min(sure / 0.4, 1)
            p.golgeY = p.golgeX
            return p
        }
    }

    // MARK: - Kareler (CSS önizlemesiyle aynı)

    private static let yercekimi = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.45, y: 0), endControlPoint: UnitPoint(x: 0.9, y: 0.55))
    private static let cikis = UnitCurve.easeOut
    private static let giris = UnitCurve.easeIn
    private static let kacis = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.5, y: 0), endControlPoint: UnitPoint(x: 0.9, y: 0.5))

    private static let dusme: [TavsanKare] = [
        TavsanKare(0, TavsanPozu(ty: -470, sx: 0.95, sy: 1.06, golgeOpaklik: 0, golgeX: 0.3, golgeY: 0.3), yercekimi),
        TavsanKare(0.46, TavsanPozu(sx: 0.97, sy: 1.04), cikis),
        TavsanKare(0.56, TavsanPozu(sx: 1.06, sy: 0.92, golgeX: 1.12), cikis),
        TavsanKare(0.70, TavsanPozu(ty: -12, sx: 0.98, sy: 1.03, golgeOpaklik: 0.7, golgeX: 0.9, golgeY: 0.9), giris),
        TavsanKare(0.82, TavsanPozu(sx: 1.02, sy: 0.98, golgeOpaklik: 0.85, golgeX: 0.95, golgeY: 0.95), cikis),
        TavsanKare(1, TavsanPozu(), cikis),
    ]

    private static let kacma: [TavsanKare] = [
        TavsanKare(0, TavsanPozu(), kacis),
        TavsanKare(0.18, TavsanPozu(sx: 1.08, sy: 0.88), kacis),
        TavsanKare(0.40, TavsanPozu(tx: 40, ty: -70, sx: 0.92, sy: 1.05), kacis),
        TavsanKare(1, TavsanPozu(tx: 190, ty: -40, sx: 0.55, sy: 0.55, opaklik: 0), kacis),
    ]
}

/// Tavşanın ve tabaktaki gölgesinin o anki duruşu. Kaydırmalar pt.
struct TavsanPozu: Equatable {
    var tx = 0.0, ty = 0.0, sx = 1.0, sy = 1.0, opaklik = 1.0
    var golgeOpaklik = 1.0, golgeX = 1.0, golgeY = 1.0

    func karis(_ o: TavsanPozu, _ k: Double) -> TavsanPozu {
        func m(_ a: Double, _ b: Double) -> Double { a + (b - a) * k }
        return TavsanPozu(tx: m(tx, o.tx), ty: m(ty, o.ty), sx: m(sx, o.sx), sy: m(sy, o.sy), opaklik: m(opaklik, o.opaklik),
                          golgeOpaklik: m(golgeOpaklik, o.golgeOpaklik), golgeX: m(golgeX, o.golgeX), golgeY: m(golgeY, o.golgeY))
    }
}

/// Bir anahtar kare: zaman (0–1), duruş ve bir sonraki kareye geçişin eğrisi.
struct TavsanKare {
    let t: Double
    let poz: TavsanPozu
    let egri: UnitCurve
    init(_ t: Double, _ poz: TavsanPozu, _ egri: UnitCurve) { self.t = t; self.poz = poz; self.egri = egri }

    static func ornek(_ kareler: [TavsanKare], _ ilerleme: Double) -> TavsanPozu {
        guard let ilk = kareler.first else { return TavsanPozu() }
        if ilerleme <= ilk.t { return ilk.poz }
        for i in 0..<(kareler.count - 1) {
            let a = kareler[i], b = kareler[i + 1]
            if ilerleme <= b.t {
                let yerel = b.t > a.t ? (ilerleme - a.t) / (b.t - a.t) : 1
                return a.poz.karis(b.poz, a.egri.value(at: yerel))
            }
        }
        return kareler.last?.poz ?? ilk.poz
    }
}
