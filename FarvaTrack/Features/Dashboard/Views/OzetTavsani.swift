import SwiftUI

/// Özet'te nadiren görünen tavşan (sürpriz). Sulu boya görsel, temadan bağımsız: iki temada da aynı.
///
/// - Özet açıkken her 5 dakikada bir %10 olasılıkla çıkar; yarı yarıya alttaki sekme çubuğunun kenarından
///   ya da ekranın ortasında sağ kenardan bakar.
/// - Dokunulmazsa çıkar, etrafa bakar, hafifçe çöküp yavaşça saklanır (4,8 sn).
/// - Dokunulursa ürker ve bir anda kaçar (alttaki 0,5 sn, yandaki 0,45 sn).
///
/// Görsel yalnız saklandığı kenardan kesilidir. Kesik kenar hiçbir an görünmesin diye dönme ve ölçek ekseni
/// kesik kenardadır; alttaki tavşan yukarı kaymaz (sıçrarken kenarından uzanır), yandaki sola kaymaz.
/// Kareler önizlemedekiyle aynıdır (Tavşan Önizleme, her animasyon 40 anda ölçüldü).
@MainActor
struct OzetTavsani: View {
    enum Yer { case alt, yan }
    private enum Hal { case bakiyor, kaciyor }

    static let kontrolAraligi: Duration = .seconds(300)
    static let olasilik = 0.10

    // Alttaki: 96 pt genişlik; görselin 845/871. satırı (patilerin altı) sekme çubuğunun üst çizgisine denk.
    private static let altBoyut = CGSize(width: 96, height: 96 * 295.0 / 288.0)
    private static let altGizli = altBoyut.height * (871.0 - 845.0) / 871.0
    // Yandaki: 140 pt yükseklik; görselin 200,1/212. sütunu (kesik kenar) ekranın sağ kenarına denk.
    private static let yanBoyut = CGSize(width: 140 * 212.0 / 420.0, height: 140)
    private static let yanGizli = yanBoyut.width * (212.0 - 200.1) / 212.0

    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt
    @Environment(\.scenePhase) private var scenePhase
    @State private var yer: Yer = .alt
    @State private var hal: Hal?
    @State private var baslangic = Date.distantPast
    @State private var oynatma = 0

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear
            if hal != nil, yer == .alt { altTavsan }
        }
        // Yalnız alt kenardan (sekme çubuğunun çizgisi) kesilir; kulaklar ve bıyıklar hiçbir yönden kesilmez.
        .clipShape(AltKenarKesimi())
        .overlay(alignment: .trailing) {
            if hal != nil, yer == .yan { yanTavsan }
        }
        .allowsHitTesting(hal != nil)
        .accessibilityHidden(true)
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.kontrolAraligi)
                guard !Task.isCancelled else { return }
                if hal == nil, !hareketiAzalt, scenePhase == .active,
                   Double.random(in: 0..<1) < Self.olasilik {
                    goster(Bool.random() ? .alt : .yan)
                }
            }
        }
    }

    // MARK: - Görünümler

    private var altTavsan: some View {
        TimelineView(.animation) { ctx in
            let p = poz(ctx.date)
            Image("TavsanAlt")
                .resizable()
                .interpolation(.high)
                .frame(width: Self.altBoyut.width, height: Self.altBoyut.height)
                .scaleEffect(x: p.sx, y: p.sy, anchor: .bottom)
                .rotationEffect(.degrees(p.aci), anchor: .bottom)
                .offset(y: p.ty * Self.altBoyut.height + Self.altGizli)
                .golge()
                .contentShape(Rectangle())
                .gesture(dokunus)
        }
        .padding(.trailing, 14)
    }

    private var yanTavsan: some View {
        TimelineView(.animation) { ctx in
            let p = poz(ctx.date)
            Image("TavsanYan")
                .resizable()
                .interpolation(.high)
                .frame(width: Self.yanBoyut.width, height: Self.yanBoyut.height)
                .scaleEffect(x: p.sx, y: p.sy, anchor: .topTrailing)
                .rotationEffect(.degrees(p.aci), anchor: .topTrailing)
                .offset(x: p.tx * Self.yanBoyut.width + Self.yanGizli)
                .golge()
                .contentShape(Rectangle())
                .gesture(dokunus)
        }
    }

    /// Parmak değdiği anda tepki verir (dokunup kaldırmayı beklemez).
    private var dokunus: some Gesture {
        DragGesture(minimumDistance: 0).onChanged { _ in kac() }
    }

    // MARK: - Oynatma

    private func goster(_ yeni: Yer) {
        yer = yeni
        oynat(.bakiyor)
    }

    private func kac() {
        guard hal == .bakiyor else { return }
        Haptics.impact(.soft)
        oynat(.kaciyor)
    }

    private func oynat(_ yeni: Hal) {
        hal = yeni
        baslangic = .now
        oynatma += 1
        let kimlik = oynatma
        let sure = Self.sure(yer: yer, hal: yeni)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(sure))
            if oynatma == kimlik { hal = nil }
        }
    }

    private func poz(_ an: Date) -> Poz {
        guard let hal else { return Poz(tx: 1.05, ty: 1.05) }
        let sure = Self.sure(yer: yer, hal: hal)
        let ilerleme = min(max(an.timeIntervalSince(baslangic) / sure, 0), 1)
        return Self.kareler(yer: yer, hal: hal).ornek(ilerleme)
    }

    private static func sure(yer: Yer, hal: Hal) -> Double {
        switch hal {
        case .bakiyor: return 4.8
        case .kaciyor: return yer == .alt ? 0.5 : 0.45
        }
    }

    // MARK: - Kareler (CSS önizlemesiyle aynı; kaydırmalar görselin kendi boyunun oranı)

    private static let ease = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.25, y: 0.1), endControlPoint: UnitPoint(x: 0.25, y: 1))
    private static let cikis = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.25, y: 0.8), endControlPoint: UnitPoint(x: 0.35, y: 1))
    private static let saklanis = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.55, y: 0), endControlPoint: UnitPoint(x: 0.75, y: 0.5))
    private static let urkme = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0, y: 0), endControlPoint: UnitPoint(x: 0.58, y: 1))
    private static let firlayis = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.6, y: 0), endControlPoint: UnitPoint(x: 0.9, y: 0.4))

    private static func kareler(yer: Yer, hal: Hal) -> [Kare] {
        switch (yer, hal) {
        case (.alt, .bakiyor):
            return [
                Kare(0, Poz(ty: 1.05), cikis),
                Kare(0.14, Poz(), ease),
                Kare(0.26, Poz(aci: -2.5), ease),
                Kare(0.36, Poz(aci: 1.5), ease),
                Kare(0.46, Poz(), ease),
                Kare(0.74, Poz(), ease),
                Kare(0.80, Poz(ty: 0.04, sy: 0.97), saklanis),
                Kare(1, Poz(ty: 1.05), ease),
            ]
        case (.yan, .bakiyor):
            return [
                Kare(0, Poz(tx: 1.05), cikis),
                Kare(0.14, Poz(), ease),
                Kare(0.28, Poz(aci: -3), ease),
                Kare(0.40, Poz(), ease),
                Kare(0.74, Poz(), ease),
                Kare(0.80, Poz(tx: 0.05, aci: -1), saklanis),
                Kare(1, Poz(tx: 1.05), ease),
            ]
        case (.alt, .kaciyor):
            // Büzülür, kenarından yukarı uzanarak sıçrar, sonra aşağı dalar.
            return [
                Kare(0, Poz(), urkme),
                Kare(0.22, Poz(ty: 0.03, sx: 1.04, sy: 0.9), ease),
                Kare(0.40, Poz(sx: 0.96, sy: 1.1), firlayis),
                Kare(1, Poz(ty: 1.10, aci: 1.5), ease),
            ]
        case (.yan, .kaciyor):
            // Kenarına doğru büzülüp başını kaldırır, sonra sağa kaçar.
            return [
                Kare(0, Poz(), urkme),
                Kare(0.25, Poz(aci: -4, sx: 0.92, sy: 1.03), ease),
                Kare(0.42, Poz(aci: -5, sx: 0.9, sy: 1.04), firlayis),
                Kare(1, Poz(tx: 1.10, aci: -3), ease),
            ]
        }
    }
}

// MARK: - Yardımcılar

/// Tavşanın o anki duruşu. `tx`/`ty` görselin kendi genişlik/yüksekliğinin oranı.
private struct Poz {
    var tx = 0.0, ty = 0.0, aci = 0.0, sx = 1.0, sy = 1.0

    func karis(_ o: Poz, _ k: Double) -> Poz {
        Poz(tx: tx + (o.tx - tx) * k, ty: ty + (o.ty - ty) * k, aci: aci + (o.aci - aci) * k,
            sx: sx + (o.sx - sx) * k, sy: sy + (o.sy - sy) * k)
    }
}

/// Bir anahtar kare: zaman (0–1), duruş ve bir sonraki kareye geçişin eğrisi.
private struct Kare {
    let t: Double
    let poz: Poz
    let egri: UnitCurve
    init(_ t: Double, _ poz: Poz, _ egri: UnitCurve) { self.t = t; self.poz = poz; self.egri = egri }
}

private extension Array where Element == Kare {
    func ornek(_ ilerleme: Double) -> Poz {
        guard let ilk = first else { return Poz() }
        if ilerleme <= ilk.t { return ilk.poz }
        for i in 0..<(count - 1) {
            let a = self[i], b = self[i + 1]
            if ilerleme <= b.t {
                let yerel = b.t > a.t ? (ilerleme - a.t) / (b.t - a.t) : 1
                return a.poz.karis(b.poz, a.egri.value(at: yerel))
            }
        }
        return last?.poz ?? ilk.poz
    }
}

/// Alt kenar dışında her yöne taşabilen kesim: yalnız sekme çubuğunun çizgisinin altını keser.
private struct AltKenarKesimi: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - 400, y: rect.minY - 400, width: rect.width + 800, height: rect.height + 400))
    }
}

private extension View {
    /// Önizlemedeki iki katlı yumuşak gölge (yakında keskin, uzakta dağılan).
    func golge() -> some View {
        let murekkep = Color(red: 59 / 255, green: 47 / 255, blue: 42 / 255)
        return shadow(color: murekkep.opacity(0.25), radius: 0.5, y: 1)
            .shadow(color: murekkep.opacity(0.12), radius: 3, y: 4)
    }
}
