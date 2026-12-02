import SwiftUI

// Beslenme ekranının çizimleri (klasik tasarım, 2026-12-03; tuval Tur 9 · tabak 3, makro a):
// dalgalı kenarlı porselen tabak, kenarında el boyaması çelenk, altın filetolar; öğünler iç çemberde ince yaylar
// (leke yok, yazının önüne geçmez). Yanında gümüş çatal-bıçak. Makrolar üç küçük fırça halkası.

/// Öğün renkleri (tabaktaki yay ve listedeki nokta aynı).
extension MealType {
    var tabakRengi: Color {
        switch self {
        case .breakfast: return Color(hex: "#C9973F")
        case .lunch: return Color(hex: "#A8584C")
        case .dinner: return Color(hex: "#7D6A93")
        case .snack: return Color(hex: "#6E8A6A")
        }
    }
}

struct SusluTabak: View {
    let kalori: Double
    let hedef: Int
    /// Öğün sırasıyla kaloriler (tabakta yay uzunluğu = kalori / hedef).
    let ogunler: [(MealType, Double)]
    var boy: CGFloat = 250

    private var kalan: Int { hedef - Int(kalori.rounded()) }

    var body: some View {
        ZStack {
            // Sırlı porselen: dalgalı kenar, hafif ışık.
            TabakKenari(dalga: 24, genlik: 0.009)
                .fill(RadialGradient(colors: [Color(hex: "#FFFDF7"), Color(hex: "#F6EEDC"), Color(hex: "#E6D8BC")],
                                     center: UnitPoint(x: 0.42, y: 0.38), startRadius: 0, endRadius: boy * 0.62))
            TabakKenari(dalga: 24, genlik: 0.009)
                .stroke(Color(hex: "#A8916F"), lineWidth: 0.9)
            TabakKenari(dalga: 24, genlik: 0.007)
                .stroke(Color(hex: "#C4A15E"), lineWidth: 1.4)
                .padding(boy * 0.035)
            Celenk(boy: boy)
            // İç çukur ve altın filetolar.
            Circle()
                .fill(RadialGradient(colors: [.clear, Color(hex: "#6B4E36").opacity(0.12)],
                                     center: .center, startRadius: boy * 0.27, endRadius: boy * 0.34))
                .frame(width: boy * 0.68, height: boy * 0.68)
            Circle().stroke(Color(hex: "#C4A15E"), lineWidth: 1).frame(width: boy * 0.68, height: boy * 0.68)
            Circle().stroke(Color(hex: "#C4A15E").opacity(0.5), lineWidth: 0.5).frame(width: boy * 0.655, height: boy * 0.655)
            ogunYaylari
            // Sır parlaması.
            Ellipse()
                .fill(.white.opacity(0.3))
                .frame(width: boy * 0.28, height: boy * 0.08)
                .rotationEffect(.degrees(-30))
                .offset(x: -boy * 0.15, y: -boy * 0.2)
                .blur(radius: 1.5)
            VStack(spacing: 2) {
                Text(Int(kalori.rounded()).formatted())
                    .font(.system(size: 30, weight: .bold).monospacedDigit())
                    .foregroundStyle(KlasikRenk.murekkep)
                    .contentTransition(.numericText())
                Text("/ \(hedef.formatted()) KCAL")
                    .font(.system(size: 11.5, weight: .medium))
                    .tracking(1.5)
                    .foregroundStyle(KlasikRenk.ikincil)
                Text(kalan >= 0 ? "\(kalan.formatted()) kaldı" : "\(abs(kalan).formatted()) fazla")
                    .font(.system(size: 12.5))
                    .italic()
                    .foregroundStyle(kalan >= 0 ? KlasikRenk.soluk : KlasikRenk.vurgu)
                    .padding(.top, 4)
            }
        }
        .frame(width: boy, height: boy)
        .compositingGroup()
        .shadow(color: Color(hex: "#46280F").opacity(0.3), radius: 1, x: 1, y: 2)
        .shadow(color: Color(hex: "#46280F").opacity(0.22), radius: 9, x: 3, y: 9)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Bugün \(Int(kalori.rounded())) kalori, hedef \(hedef)")
        .accessibilityValue(kalan >= 0 ? "\(kalan) kalori kaldı" : "\(abs(kalan)) kalori fazla")
    }

    /// Öğünler iç çemberin hemen içinde, saat 12'den başlayıp sırayla ilerleyen ince yaylar.
    private var ogunYaylari: some View {
        let toplam = Double(max(hedef, 1))
        var bas = 0.0
        let parcalar: [(MealType, Double, Double)] = ogunler.compactMap { tur, kcal in
            guard kcal > 0 else { return nil }
            let uzunluk = min(kcal / toplam, 1 - bas)
            defer { bas += uzunluk }
            return uzunluk > 0 ? (tur, bas, bas + uzunluk) : nil
        }
        return ZStack {
            ForEach(Array(parcalar.enumerated()), id: \.offset) { _, parca in
                Circle()
                    .trim(from: parca.1 + 0.006, to: max(parca.1 + 0.007, parca.2 - 0.006))
                    .stroke(parca.0.tabakRengi.opacity(0.8), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: boy * 0.58, height: boy * 0.58)
        .animation(.spring(response: 0.6, dampingFraction: 0.85), value: kalori)
    }
}

/// Dalgalı porselen kenarı.
private struct TabakKenari: Shape {
    let dalga: Int
    let genlik: CGFloat

    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY)
        let yaricap = Double(min(r.width, r.height)) / 2 * (1 - Double(genlik) * 2)
        var p = Path()
        for i in 0...360 {
            let a = Double(i) * Double.pi / 180
            let dalgaPayi: Double = Foundation.cos(Double(dalga) * a)
            let rr: Double = yaricap * (1 + Double(genlik) * 2 * dalgaPayi)
            let nokta = CGPoint(x: Double(c.x) + rr * Foundation.cos(a), y: Double(c.y) + rr * Foundation.sin(a))
            if i == 0 { p.move(to: nokta) } else { p.addLine(to: nokta) }
        }
        p.closeSubpath()
        return p
    }
}

/// Kenar çelengi: küçük güller, yapraklar ve mavi çiçekler.
private struct Celenk: View {
    let boy: CGFloat
    var body: some View {
        let r = boy * 0.395
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                let a = Double(i) / 10 * 2 * .pi - .pi / 2
                Gul()
                    .rotationEffect(.radians(a + .pi / 2))
                    .offset(x: r * CGFloat(Foundation.cos(a)), y: r * CGFloat(Foundation.sin(a)))
                let a2 = a + .pi / 10
                MaviCicek()
                    .offset(x: r * CGFloat(Foundation.cos(a2)), y: r * CGFloat(Foundation.sin(a2)))
            }
        }
        .frame(width: boy, height: boy)
        .accessibilityHidden(true)
    }
}

private struct Gul: View {
    var body: some View {
        ZStack {
            Ellipse().fill(Color(hex: "#8E9C74").opacity(0.8)).frame(width: 7, height: 3.4).offset(x: -6.5, y: 1).rotationEffect(.degrees(-20))
            Ellipse().fill(Color(hex: "#8E9C74").opacity(0.8)).frame(width: 7, height: 3.4).offset(x: 6.5, y: -0.5).rotationEffect(.degrees(15))
            Circle().fill(Color(hex: "#D79A97").opacity(0.9)).frame(width: 6.6, height: 6.6)
            Circle().stroke(Color(hex: "#A9605E"), lineWidth: 0.6).frame(width: 3.4, height: 3.4).offset(x: 0.4, y: 0.2)
            Circle().fill(Color(hex: "#F6E3DA").opacity(0.8)).frame(width: 1.4, height: 1.4).offset(x: 0.6, y: -1)
        }
    }
}

private struct MaviCicek: View {
    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { k in
                Ellipse().fill(Color(hex: "#8AA0B8").opacity(0.8)).frame(width: 1.8, height: 3)
                    .offset(y: -1.8).rotationEffect(.degrees(Double(k) * 72))
            }
            Circle().fill(Color(hex: "#E8C77A")).frame(width: 1.4, height: 1.4)
        }
    }
}

/// Gümüş çatal ya da bıçak (tabağın iki yanında).
struct GumusTakim: View {
    let bicak: Bool
    var boy: CGFloat = 190

    var body: some View {
        let gumus = LinearGradient(colors: [Color(hex: "#9C9488"), Color(hex: "#E4DED2"), Color(hex: "#8E8578")],
                                   startPoint: .leading, endPoint: .trailing)
        Group {
            if bicak {
                BicakSekli().fill(gumus).overlay(BicakSekli().stroke(Color(hex: "#7C7366"), lineWidth: 0.7))
            } else {
                CatalSekli().fill(gumus).overlay(CatalSekli().stroke(Color(hex: "#7C7366"), lineWidth: 0.7))
            }
        }
        .frame(width: boy * 0.12, height: boy)
        .shadow(color: Color(hex: "#46280F").opacity(0.28), radius: 1, x: 1, y: 2)
        .accessibilityHidden(true)
    }
}

/// 24×200 tasarım ölçüsünden ölçeklenir.
private struct CatalSekli: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 24, sy = r.height / 200
        func n(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * sx, y: r.minY + y * sy) }
        var p = Path()
        // Dişler
        for x in [5.0, 9.6, 14.2, 18.8] {
            p.addRoundedRect(in: CGRect(origin: n(x - 0.9, 6), size: CGSize(width: 1.8 * sx, height: 34 * sy)), cornerSize: CGSize(width: 0.9 * sx, height: 0.9 * sx))
        }
        // Boyun ve sap
        p.move(to: n(4.2, 38))
        p.addCurve(to: n(19.8, 38), control1: n(4.2, 52), control2: n(19.8, 52))
        p.addLine(to: n(19.8, 40))
        p.addCurve(to: n(13.4, 54), control1: n(19.8, 48), control2: n(15, 50))
        p.addCurve(to: n(15.6, 163), control1: n(13.2, 100), control2: n(13.6, 140))
        p.addCurve(to: n(12, 196), control1: n(15.8, 176), control2: n(14, 188))
        p.addCurve(to: n(8.4, 163), control1: n(10, 188), control2: n(8.2, 176))
        p.addCurve(to: n(10.6, 54), control1: n(10.4, 140), control2: n(10.8, 100))
        p.addCurve(to: n(4.2, 40), control1: n(9, 50), control2: n(4.2, 48))
        p.closeSubpath()
        return p
    }
}

private struct BicakSekli: Shape {
    func path(in r: CGRect) -> Path {
        let sx = r.width / 24, sy = r.height / 200
        func n(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * sx, y: r.minY + y * sy) }
        var p = Path()
        p.move(to: n(10, 6))
        p.addCurve(to: n(18, 70), control1: n(18, 10), control2: n(21, 36))
        p.addLine(to: n(14, 70))
        p.addCurve(to: n(15.6, 163), control1: n(13.4, 110), control2: n(13.6, 140))
        p.addCurve(to: n(12, 196), control1: n(15.8, 176), control2: n(14, 188))
        p.addCurve(to: n(8.4, 163), control1: n(10, 188), control2: n(8.2, 176))
        p.addCurve(to: n(10, 70), control1: n(10.4, 140), control2: n(10.6, 110))
        p.closeSubpath()
        return p
    }
}

/// Protein, karbonhidrat, yağ: üç küçük fırça halkası, ortada gram.
struct MakroHalkalari: View {
    let totals: NutritionTotals
    let targets: CalorieCalculator.MacroTargets

    private func hedef(_ tur: MacroKind) -> Int {
        switch tur {
        case .protein: return targets.proteinG
        case .carbs: return targets.carbsG
        case .fat: return targets.fatG
        }
    }

    private func renk(_ tur: MacroKind) -> Color {
        switch tur {
        case .protein: return Color(hex: "#A8584C")
        case .carbs: return Color(hex: "#C9973F")
        case .fat: return Color(hex: "#6E8A6A")
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(MacroKind.allCases) { tur in
                let gram = totals.grams(of: tur)
                let oran = min(gram / Double(max(hedef(tur), 1)), 1)
                VStack(spacing: 6) {
                    ZStack {
                        EnsoGosterge(ilerleme: oran, renk: renk(tur), boy: 66, kalinlik: 4)
                        Text("\(Int(gram.rounded()))")
                            .font(.system(size: 16, weight: .bold).monospacedDigit())
                            .foregroundStyle(Color.ftText)
                    }
                    Text("\(tur.title.lowercased(with: Locale(identifier: "tr_TR"))) · g")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.ftTextSecondary)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(tur.title): \(Int(gram.rounded())) gram, hedef \(hedef(tur)) gram")
            }
        }
    }
}
