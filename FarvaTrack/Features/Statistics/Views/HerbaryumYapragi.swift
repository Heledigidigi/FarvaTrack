import SwiftUI

// Adım herbaryumu (önizleme: https://claude.ai/artifact/5wUCkZWdBqo57W8nSjEEKc).
// Açık görünümde damask kâğıt + damask çerçeve, koyu görünümde "gece" yaprağı; ölçüler iki görünümde aynı.

/// Herbaryumun renkleri; açık = damask, koyu = gece.
struct HerbRenk {
    let koyu: Bool

    var murekkep: Color { koyu ? Color(hex: "#EADCC0") : Color(hex: "#46352F") }
    var sepya: Color { koyu ? Color(hex: "#D2B07A") : Color(hex: "#6D4419") }
    var altin: Color { koyu ? Color(hex: "#C9A66B") : Color(hex: "#A87E47") }
    /// Yaprağın içindeki kurşun kalem ve çizgi.
    var kalem: Color { koyu ? Color(hex: "#A08877") : Color(hex: "#857560") }
    var cizgi: Color { koyu ? Color(hex: "#6A4636") : Color(hex: "#B3A07E") }
    /// Etiketteki kurşun kalem.
    var etiketKalem: Color { koyu ? Color(hex: "#A89080") : Color(hex: "#857560") }
    /// Kart (ayrıntı) içindeki kurşun kalem ve çizgi.
    var kartKalem: Color { koyu ? Color(hex: "#A08877") : Color(hex: "#9A8C7C") }
    var kartCizgi: Color { koyu ? Color(hex: "#5E3E32") : Color(hex: "#C5B89E") }
    var karartma: Color { koyu ? Color(red: 8 / 255, green: 2 / 255, blue: 3 / 255).opacity(0.62)
                               : Color(red: 70 / 255, green: 53 / 255, blue: 47 / 255).opacity(0.4) }
    var golge: Color { koyu ? .black : Color(red: 70 / 255, green: 53 / 255, blue: 47 / 255) }
}

extension Font {
    /// Herbaryumun el yazısı havası: serif, isteğe bağlı italik.
    static func herb(_ boy: CGFloat, _ agirlik: Font.Weight = .medium, italik: Bool = false) -> Font {
        let f = Font.system(size: boy, weight: agirlik, design: .serif)
        return italik ? f.italic() : f
    }
}

/// Dokulu 9 dilimli çerçeve (CSS border-image gibi): görselin köşeleri `dilim` piksel, ekranda `kalinlik` punto.
/// Köşeler hiç kırpılmaz, kenarlar uzar. Ortası içerikle örtülür.
struct DokuCerceve: View {
    let ad: String
    let dilim: CGFloat
    let kalinlik: CGFloat

    var body: some View {
        if let ui = UIImage(named: ad), let cg = ui.cgImage {
            let k = kalinlik
            Image(uiImage: UIImage(cgImage: cg, scale: dilim / k, orientation: .up))
                .resizable(capInsets: EdgeInsets(top: k, leading: k, bottom: k, trailing: k), resizingMode: .stretch)
        }
    }
}

/// Bir görseli çerçeveyi dolduracak şekilde (CSS cover) yerleştirir.
struct DolduranGorsel: View {
    let ad: String
    var body: some View {
        Color.clear
            .overlay { Image(ad).resizable().scaledToFill() }
            .clipped()
    }
}

// MARK: - Yaprak

struct HerbaryumYapragi: View {
    let ay: Herbaryum.Ay
    let oncekiVar: Bool
    let sonrakiVar: Bool
    var onceki: () -> Void
    var sonraki: () -> Void
    var cicegeDokun: (Herbaryum.Gun) -> Void

    @Environment(\.colorScheme) private var sema
    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt
    /// Bugünün çiçeği bir kez "bastırılır"; hangi gün bastırıldığı burada tutulur.
    @AppStorage("herbaryum.basilanGun") private var basilanGun = 0
    @State private var basiliyor: Int?

    private var renk: HerbRenk { HerbRenk(koyu: sema == .dark) }
    private let kenar: CGFloat = 20

    var body: some View {
        let r = renk
        VStack(spacing: 0) {
            ayBasligi(r)
            haftaGunleri(r)
            izgara(r)
            EtiketYeri {
                HerbaryumEtiketi(ay: ay, koyu: r.koyu)
                    .overlay(alignment: .topLeading) {
                        GeometryReader { g in KediMisafiri(L: g.size.width, koyu: r.koyu) }
                    }
            }
        }
        .padding(.top, 14)
        .padding(.horizontal, 2)
        .padding(.bottom, 16)
        .padding(kenar)
        .background { zemin(r) }
        .shadow(color: r.golge.opacity(r.koyu ? 0.5 : 0.18), radius: 0.5, y: 1)
        .shadow(color: r.golge.opacity(r.koyu ? 0.45 : 0.3), radius: 12, y: 12)
        .onAppear(perform: bugunuBastir)
        .onChange(of: ay) { _, _ in bugunuBastir() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Herbaryum yaprağı")
    }

    // MARK: Zemin

    @ViewBuilder
    private func zemin(_ r: HerbRenk) -> some View {
        if r.koyu {
            Image("HerbGece").resizable()
        } else {
            ZStack {
                DolduranGorsel(ad: "HerbDamaskIc").padding(kenar)
                EllipticalGradient(colors: [Color(red: 1, green: 246 / 255, blue: 226 / 255).opacity(0.9), .clear],
                                   center: UnitPoint(x: 0.85, y: 0), startRadiusFraction: 0, endRadiusFraction: 0.55)
                    .opacity(0.45)
                    .padding(kenar)
                    .allowsHitTesting(false)
                DokuCerceve(ad: "HerbDamaskCerceve", dilim: 64, kalinlik: kenar)
            }
        }
    }

    // MARK: Ay başlığı

    private func ayBasligi(_ r: HerbRenk) -> some View {
        HStack {
            okDugmesi(sol: true, etkin: oncekiVar, r: r, eylem: onceki)
            Spacer()
            Text(HerbaryumBicim.ayAdi(ay.baslangic))
                .font(.herb(20, .semibold))
                .foregroundStyle(r.sepya)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            okDugmesi(sol: false, etkin: sonrakiVar, r: r, eylem: sonraki)
        }
        .padding(.horizontal, 2)
        .padding(.bottom, 12)
    }

    private func okDugmesi(sol: Bool, etkin: Bool, r: HerbRenk, eylem: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            eylem()
        } label: {
            Path { p in
                p.move(to: CGPoint(x: sol ? 8 : 2, y: 2))
                p.addLine(to: CGPoint(x: sol ? 2 : 8, y: 9))
                p.addLine(to: CGPoint(x: sol ? 8 : 2, y: 16))
            }
            .stroke(r.sepya, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .frame(width: 10, height: 18)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!etkin)
        .opacity(etkin ? 1 : 0.25)
        .accessibilityLabel(sol ? "Önceki ay" : "Sonraki ay")
    }

    private func haftaGunleri(_ r: HerbRenk) -> some View {
        HStack(spacing: 0) {
            ForEach(["Pt", "Sa", "Ça", "Pe", "Cu", "Ct", "Pz"], id: \.self) { g in
                Text(g)
                    .font(.herb(13.5, italik: true))
                    .foregroundStyle(r.kalem)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 8)
        .accessibilityHidden(true)
    }

    // MARK: Izgara

    private func izgara(_ r: HerbRenk) -> some View {
        let sutunlar = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
        return LazyVGrid(columns: sutunlar, spacing: 2) {
            ForEach(0..<ay.bosluk, id: \.self) { _ in
                Color.clear.aspectRatio(1 / 1.3, contentMode: .fit)
            }
            ForEach(ay.gunler) { gun in
                hucre(gun, r)
            }
        }
    }

    @ViewBuilder
    private func hucre(_ gun: Herbaryum.Gun, _ r: HerbRenk) -> some View {
        let govde = Color.clear
            .aspectRatio(1 / 1.3, contentMode: .fit)
            .overlay { HerbaryumHucresi(gun: gun, renk: r, basiliyor: basiliyor == Herbaryum.gunNo(gun.tarih)) }
        if gun.hedefte {
            Button {
                Haptics.impact(.light)
                cicegeDokun(gun)
            } label: { govde.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(HerbaryumBicim.erisim(gun))
            .accessibilityHint("Çiçeği açmak için çift dokun")
        } else {
            govde
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(HerbaryumBicim.erisim(gun))
        }
    }

    /// Bugünün hedefi tutturulduysa ve çiçeği daha önce bastırılmadıysa bastırılma anını oynatır.
    private func bugunuBastir() {
        guard let bugun = ay.gunler.first(where: { $0.bugun && $0.hedefte }) else { return }
        let no = Herbaryum.gunNo(bugun.tarih)
        guard basilanGun != no else { return }
        basilanGun = no
        guard !hareketiAzalt else { return }
        basiliyor = no
        Haptics.impact(.soft)
        Task {
            try? await Task.sleep(for: .seconds(1.3))
            basiliyor = nil
        }
    }
}

/// Etiket yaprağın sağında, genişliğin %64'ü; üstünde kedi için boşluk (genişliğin %13,4'ü + 10).
private struct EtiketYeri: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        let h = subviews.first?.sizeThatFits(ProposedViewSize(width: w * 0.64, height: nil)).height ?? 0
        return CGSize(width: w, height: w * 0.134 + 10 + h)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let L = b.width * 0.64
        subviews.first?.place(at: CGPoint(x: b.maxX - L, y: b.minY + b.width * 0.134 + 10), anchor: .topLeading,
                              proposal: ProposedViewSize(width: L, height: nil))
    }
}

// MARK: - Hücre

private struct HerbaryumHucresi: View {
    let gun: Herbaryum.Gun
    let renk: HerbRenk
    let basiliyor: Bool

    @State private var basildi = false

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .topLeading) {
                if gun.bugun {
                    BugunHalkasi(renk: renk.kartKalem)
                        .frame(width: 28, height: 22)
                        .position(x: w / 2, y: -4 + 11)
                }
                if gun.hedefte {
                    cicek(w: w, h: h)
                } else if let adim = gun.adim {
                    if gun.bugun {
                        Text(HerbaryumBicim.sayi(adim))
                            .font(.herb(12, italik: true))
                            .foregroundStyle(renk.kalem)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(width: w)
                            .position(x: w / 2, y: h * 0.56 + 6)
                    } else if adim > 0 {
                        Circle().fill(renk.cizgi).frame(width: 4, height: 4).position(x: w / 2, y: h * 0.64)
                    }
                }
                Text("\(gun.gun)")
                    .font(.herb(12, gun.hedefte ? .semibold : .medium))
                    .foregroundStyle(gun.hedefte ? renk.sepya : renk.kalem)
                    .frame(width: w)
                    .position(x: w / 2, y: 2 + 6.5)
            }
        }
    }

    private func cicek(w: CGFloat, h: CGFloat) -> some View {
        let c = Herbaryum.cicek(gun.tarih)
        let aci = Herbaryum.aci(gun.tarih)
        let boy = w * 0.9
        // Bastırılma: yukarıdan, büyük ve dönük gelir; kâğıda oturur.
        let oturdu = !basiliyor || basildi
        return Image(c.gorsel)
            .resizable()
            .scaledToFit()
            .frame(width: boy, height: boy)
            .rotationEffect(.degrees(oturdu ? aci : aci + 25))
            .scaleEffect(oturdu ? 1 : 1.35)
            .offset(y: oturdu ? 0 : -18)
            .opacity(oturdu ? 1 : 0)
            .shadow(color: renk.golge.opacity(renk.koyu ? 0.6 : 0.38), radius: 0.3, y: 0.5)
            .shadow(color: renk.golge.opacity(renk.koyu ? 0.35 : 0.14), radius: 2.5, y: 3)
            .position(x: w / 2, y: h * 0.30 + boy / 2)
            .onChange(of: basiliyor, initial: true) { _, yeni in
                guard yeni else { return }
                basildi = false
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(40))
                    withAnimation(.timingCurve(0.2, 0.8, 0.25, 1, duration: 1.1)) { basildi = true }
                }
            }
    }
}

/// Bugünün sayısının çevresine kurşun kalemle çizilmiş, tam kapanmayan halka.
private struct BugunHalkasi: View {
    let renk: Color
    var body: some View {
        ZStack {
            Ellipse()
                .trim(from: 0.02, to: 0.97)
                .stroke(renk, style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
                .rotationEffect(.degrees(-100))
            Ellipse()
                .trim(from: 0.6, to: 0.95)
                .stroke(renk.opacity(0.7), style: StrokeStyle(lineWidth: 0.7, lineCap: .round))
                .scaleEffect(x: 0.93, y: 0.9)
                .rotationEffect(.degrees(-96))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Etiket

struct HerbaryumEtiketi: View {
    let ay: Herbaryum.Ay
    let koyu: Bool

    var body: some View {
        let r = HerbRenk(koyu: koyu)
        let enIyi = ay.enIyi
        VStack(spacing: 0) {
            Text("FarvaTrack Herbaryumu")
                .font(.herb(14, .semibold))
                .foregroundStyle(r.sepya)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 5)
                .overlay(alignment: .bottom) { Rectangle().fill(r.cizgi).frame(height: 1) }
                .padding(.bottom, 6)
                .accessibilityAddTraits(.isHeader)
            satir("Koleksiyon", "Adım", r)
            satir("Dönem", HerbaryumBicim.ayAdi(ay.baslangic), r)
            satir("Örnek", "\(ay.cicekSayisi) çiçek · \(ay.gecenGun) gün", r)
            satir("En uzun", enIyi.map { "\($0.gun) \(HerbaryumBicim.ayKisaAdi(ay.baslangic)) · \(HerbaryumBicim.sayi($0.adim ?? 0))" } ?? "—", r)
        }
        .padding(EdgeInsets(top: 8, leading: 10, bottom: 7, trailing: 10))
        .background { DolduranGorsel(ad: koyu ? "HerbEtiketKoyu" : "HerbEtiketAcik") }
        .padding(10)
        .background {
            if koyu {
                DokuCerceve(ad: "HerbGeceCerceve", dilim: 74, kalinlik: 10)
            } else {
                DokuCerceve(ad: "HerbDamaskCerceve", dilim: 64, kalinlik: 10)
            }
        }
        .shadow(color: r.golge.opacity(koyu ? 0.5 : 0.22), radius: 0.5, y: 0.5)
        .shadow(color: r.golge.opacity(koyu ? 0.5 : 0.3), radius: 5, y: 5)
        .accessibilityElement(children: .combine)
    }

    private func satir(_ ad: String, _ deger: String, _ r: HerbRenk) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(ad)
                .font(.system(size: 11))
                .foregroundStyle(r.etiketKalem)
            Text(deger)
                .font(.herb(13.5, .semibold, italik: true))
                .foregroundStyle(r.sepya)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .overlay(alignment: .bottom) {
                    Line()
                        .stroke(r.cizgi, style: StrokeStyle(lineWidth: 1, dash: [1, 2]))
                        .frame(height: 1)
                        .offset(y: 1)
                }
        }
        .frame(minHeight: 21)
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: rect.minX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}

// MARK: - Kedi misafiri

/// Etiketin üstünde uyuyan kedi: açıkta krem kedi, koyuda tekir; kuyruk sağ köşeden etiketin dışına sarkar.
/// Ölçüler etiket genişliğine (L) bağlı; 480 piksellik görselde --y karın çizgisi, (px, py) kuyruk ekseni.
/// Hafifçe nefes alır, kuyruğu arada bir kıpırdar; dokununca kısa bir gerinme ve kuyruk sallama.
private struct KediMisafiri: View {
    let L: CGFloat
    let koyu: Bool

    @Environment(\.accessibilityReduceMotion) private var hareketiAzalt
    @State private var dokunus: Date?

    private struct Olcu {
        let govde: String, kuyruk: String
        let g: CGFloat, x: CGFloat, y: CGFloat, yukseklik: CGFloat
        let g0: CGFloat, g1: CGFloat, nefesY: CGFloat, px: CGFloat, py: CGFloat, ka: Double, gecikme: Double
    }

    private var olcu: Olcu {
        if koyu {
            let g = (L + 2) * 1.11628
            return Olcu(govde: "HerbKediTekirGovde", kuyruk: "HerbKediTekirKuyruk", g: g, x: -g * 0.058333, y: 84,
                        yukseklik: g * 267 / 480, g0: 45, g1: 440, nefesY: 0.3146, px: 0.9417, py: 0.3296, ka: -4, gecikme: 0)
        }
        let g = (L - 3) * 1.25654
        return Olcu(govde: "HerbKediKremGovde", kuyruk: "HerbKediKremKuyruk", g: g, x: 3 - g * 0.008333, y: 76,
                    yukseklik: g * 180 / 480, g0: 10, g1: 384, nefesY: 0.4222, px: 0.8042, py: 0.3333, ka: -3, gecikme: 4)
    }

    var body: some View {
        let o = olcu
        let karin = o.g * o.y / 480
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: hareketiAzalt)) { zaman in
            let a = KediHareketi.an(zaman: zaman.date, dokunus: dokunus, gecikme: o.gecikme, ka: o.ka, hareketsiz: hareketiAzalt)
            ZStack(alignment: .topLeading) {
                temasGolgesi(o, karin: karin)
                ZStack(alignment: .topLeading) {
                    Image(o.govde).resizable()
                    Image(o.kuyruk).resizable()
                        .rotationEffect(.degrees(a.kuyruk), anchor: UnitPoint(x: o.px, y: o.py))
                }
                .frame(width: o.g, height: o.yukseklik)
                .scaleEffect(x: a.enX, y: a.enY, anchor: UnitPoint(x: 0.5, y: o.nefesY))
                .modifier(KoyuKediFiltresi(koyu: koyu))
            }
            .frame(width: o.g, height: o.yukseklik, alignment: .topLeading)
        }
        .contentShape(Rectangle().path(in: CGRect(x: 0, y: -4, width: o.g, height: max(44, karin + 8))))
        .onTapGesture {
            Haptics.impact(.soft)
            dokunus = .now
        }
        .offset(x: o.x, y: -karin + 1.5)
        .accessibilityElement()
        .accessibilityLabel("Uyuyan kedi")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { dokunus = .now }
    }

    /// Kedinin etiketin üst kenarına bastığı yerde kenarı karartan yumuşak gölge.
    private func temasGolgesi(_ o: Olcu, karin: CGFloat) -> some View {
        let sol = o.g0 / 480 * o.g, sag = o.g1 / 480 * o.g
        let renk = koyu ? Color.black.opacity(0.7) : Color(red: 70 / 255, green: 45 / 255, blue: 30 / 255).opacity(0.42)
        return EllipticalGradient(colors: [renk, .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
            .frame(width: sag - sol, height: 18)
            .mask(alignment: .bottom) { Rectangle().frame(height: 9) }
            .offset(x: sol, y: karin - 1.5 - 1 - 9)
            .allowsHitTesting(false)
    }
}

private struct KoyuKediFiltresi: ViewModifier {
    let koyu: Bool
    func body(content: Content) -> some View {
        if koyu {
            content
                .colorMultiply(Color(red: 0.82, green: 0.78, blue: 0.71))
                .saturation(0.85)
                .shadow(color: .black.opacity(0.6), radius: 0.3, y: 0.5)
                .shadow(color: .black.opacity(0.4), radius: 3, y: 4)
        } else {
            content
                .shadow(color: Color(red: 70 / 255, green: 53 / 255, blue: 47 / 255).opacity(0.3), radius: 0.3, y: 0.5)
                .shadow(color: Color(red: 70 / 255, green: 53 / 255, blue: 47 / 255).opacity(0.16), radius: 2.5, y: 4)
        }
    }
}

/// Kedinin anlık duruşu: nefes (4,6 sn), kuyruk (11 sn'de bir kıpırtı), dokununca 0,9 sn gerinme.
enum KediHareketi {
    struct An { var enX = 1.0, enY = 1.0, kuyruk = 0.0 }

    static func an(zaman: Date, dokunus: Date?, gecikme: Double, ka: Double, hareketsiz: Bool) -> An {
        if hareketsiz { return An() }
        if let d = dokunus {
            let e = zaman.timeIntervalSince(d) / 0.9
            if e >= 0 && e < 1 {
                let en = anahtar(e, [(0, 0), (0.35, 1), (0.6, 0.5), (1, 0)])
                let boy = anahtar(e, [(0, 0), (0.35, 0.05), (0.6, -0.01), (1, 0)])
                return An(enX: 1 + 0.012 * en, enY: 1 + boy,
                          kuyruk: ka * anahtar(e, [(0, 0), (0.2, 1.8), (0.45, -0.8), (0.7, 0.9), (1, 0)]))
            }
        }
        let t = zaman.timeIntervalSinceReferenceDate
        let n = (t.truncatingRemainder(dividingBy: 4.6)) / 4.6
        let nefes = anahtar(n, [(0, 0), (0.45, 1), (1, 0)])
        let k = ((t + gecikme).truncatingRemainder(dividingBy: 11)) / 11
        let kuyruk = ka * anahtar(k, [(0, 0), (0.84, 0), (0.88, 1), (0.92, -0.4), (0.96, 0.5), (1, 0)])
        return An(enX: 1 + 0.004 * nefes, enY: 1 + 0.016 * nefes, kuyruk: kuyruk)
    }

    /// Anahtar kareler arasında yumuşak geçiş (ease-in-out).
    static func anahtar(_ x: Double, _ kareler: [(Double, Double)]) -> Double {
        guard let ilk = kareler.first else { return 0 }
        if x <= ilk.0 { return ilk.1 }
        for i in 1..<kareler.count {
            let (x0, y0) = kareler[i - 1], (x1, y1) = kareler[i]
            if x <= x1 {
                let u = x1 > x0 ? (x - x0) / (x1 - x0) : 1
                let yumusak = (1 - cos(.pi * u)) / 2
                return y0 + (y1 - y0) * yumusak
            }
        }
        return kareler.last?.1 ?? 0
    }
}

// MARK: - Çiçek kartı

/// Çiçeğe dokununca açılan kart: büyük çiçek, Latince ve Türkçe adı, tarih ve adım.
struct HerbaryumCicekKarti: View {
    let gun: Herbaryum.Gun
    var kapat: () -> Void

    @Environment(\.colorScheme) private var sema
    @State private var gorunur = false

    var body: some View {
        let r = HerbRenk(koyu: sema == .dark)
        let c = Herbaryum.cicek(gun.tarih)
        ZStack {
            r.karartma
                .ignoresSafeArea()
                .onTapGesture(perform: kapan)
                .accessibilityHidden(true)
            VStack(spacing: 0) {
                Image(c.gorsel)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 210, height: 210)
                    .rotationEffect(.degrees(Herbaryum.aci(gun.tarih)))
                    .shadow(color: r.golge.opacity(r.koyu ? 0.6 : 0.4), radius: 0.4, y: 1)
                    .shadow(color: r.golge.opacity(r.koyu ? 0.4 : 0.16), radius: 4, y: 6)
                    .padding(.bottom, 14)
                    .accessibilityHidden(true)
                Text(c.latince)
                    .font(.herb(20, .semibold, italik: true))
                    .foregroundStyle(r.sepya)
                    .multilineTextAlignment(.center)
                Text(c.turkce)
                    .font(.system(size: 14))
                    .foregroundStyle(r.kartKalem)
                    .padding(.top, 2)
                    .padding(.bottom, 12)
                HStack(alignment: .top) {
                    meta("Tarih", HerbaryumBicim.tarih(gun.tarih), r, sag: false)
                    Spacer()
                    meta("Adım", HerbaryumBicim.sayi(gun.adim ?? 0), r, sag: true)
                }
                .padding(.top, 10)
                .overlay(alignment: .top) { Rectangle().fill(r.kartCizgi).frame(height: 1) }
            }
            .frame(maxWidth: .infinity)
            .padding(EdgeInsets(top: 22, leading: 18, bottom: 16, trailing: 18))
            .background { kartZemini(r) }
            .padding(16)
            .background {
                if r.koyu {
                    DokuCerceve(ad: "HerbGeceCerceve", dilim: 74, kalinlik: 16)
                } else {
                    DokuCerceve(ad: "HerbDamaskCerceve", dilim: 64, kalinlik: 16)
                }
            }
            .overlay(alignment: .topTrailing) {
                Button(action: kapan) {
                    Text("×")
                        .font(.system(size: 22))
                        .foregroundStyle(r.kartKalem)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .padding(4)
                .accessibilityLabel("Kapat")
            }
            .shadow(color: r.golge.opacity(r.koyu ? 0.6 : 0.25), radius: 1, y: 1)
            .shadow(color: (r.koyu ? Color.black : Color(red: 40 / 255, green: 25 / 255, blue: 20 / 255)).opacity(r.koyu ? 0.7 : 0.4),
                    radius: 18, y: 20)
            .frame(maxWidth: 320)
            .padding(24)
            .offset(y: gorunur ? 0 : 14)
            .scaleEffect(gorunur ? 1 : 0.97)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .accessibilityAction(.escape, kapan)
        }
        .opacity(gorunur ? 1 : 0)
        .onAppear {
            withAnimation(.timingCurve(0.2, 0.8, 0.25, 1, duration: 0.45)) { gorunur = true }
        }
    }

    @ViewBuilder
    private func kartZemini(_ r: HerbRenk) -> some View {
        if r.koyu {
            // Gece yaprağının ortasından yakın bir parça (çerçevesi görünmesin)
            Color.clear
                .overlay { Image("HerbGece").resizable().scaledToFill().scaleEffect(3.2) }
                .clipped()
                .overlay { Color(red: 42 / 255, green: 14 / 255, blue: 16 / 255).opacity(0.25) }
        } else {
            DolduranGorsel(ad: "HerbDamaskIc")
                .overlay { Color(red: 247 / 255, green: 240 / 255, blue: 222 / 255).opacity(0.5) }
        }
    }

    private func meta(_ ad: String, _ deger: String, _ r: HerbRenk, sag: Bool) -> some View {
        VStack(alignment: sag ? .trailing : .leading, spacing: 0) {
            Text(ad).font(.system(size: 13)).foregroundStyle(r.kartKalem)
            Text(deger).font(.herb(17, .semibold).monospacedDigit()).foregroundStyle(r.murekkep)
        }
        .accessibilityElement(children: .combine)
    }

    private func kapan() {
        withAnimation(.easeOut(duration: 0.3)) {
            gorunur = false
        } completion: {
            kapat()
        }
    }
}

// MARK: - Biçim

enum HerbaryumBicim {
    private static let tr = Locale(identifier: "tr_TR")
    private static let aylar = ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"]

    static func ayKisaAdi(_ tarih: Date, takvim: Calendar = .current) -> String {
        aylar[takvim.component(.month, from: tarih) - 1]
    }

    static func ayAdi(_ tarih: Date, takvim: Calendar = .current) -> String {
        "\(ayKisaAdi(tarih, takvim: takvim)) \(takvim.component(.year, from: tarih))"
    }

    static func tarih(_ tarih: Date, takvim: Calendar = .current) -> String {
        "\(takvim.component(.day, from: tarih)) \(ayKisaAdi(tarih, takvim: takvim))"
    }

    static func sayi(_ v: Double) -> String {
        Int(v.rounded()).formatted(.number.locale(tr))
    }

    static func erisim(_ gun: Herbaryum.Gun) -> String {
        var s = tarih(gun.tarih)
        if gun.hedefte { s += ", \(Herbaryum.cicek(gun.tarih).turkce)" }
        if let a = gun.adim, a > 0 { s += ", \(sayi(a)) adım" }
        if gun.bugun { s += ", bugün" }
        return s
    }
}
