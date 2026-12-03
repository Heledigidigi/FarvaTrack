import SwiftUI

/// Özet'teki "Bu Hafta · Adım"ın "Tümü"sü: İstatistik'teki adım grafiği (Hafta / Ay) ve altında adım herbaryumu.
struct AdimHerbaryumView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = StatisticsViewModel()
    @State private var ayBasi = AdimHerbaryumView.ayBasi(.now)
    @State private var secili: Herbaryum.Gun?

    private static func ayBasi(_ t: Date, takvim: Calendar = .current) -> Date {
        takvim.date(from: takvim.dateComponents([.year, .month], from: t)) ?? t
    }

    private var donem: Binding<StatsPeriod> {
        Binding(get: { viewModel.period == .year ? .month : viewModel.period }, set: { viewModel.setPeriod($0) })
    }

    /// Kaydı olan en eski ay; daha gerisine gidilmez.
    private var ilkAy: Date {
        let ilk = viewModel.gunlukAdim.filter { $0.value > 0 }.keys.min() ?? .now
        return Self.ayBasi(ilk)
    }

    private var buAy: Date { Self.ayBasi(.now) }

    var body: some View {
        let ay = Herbaryum.ay(ayBasi, gunluk: viewModel.gunlukAdim, hedef: viewModel.adimHedefi)
        ScrollView {
            VStack(spacing: 0) {
                KlasikSekmeler(secenekler: [(StatsPeriod.week, "Hafta"), (.month, "Ay")], secili: donem)
                    .scaleEffect(1.12)
                    .padding(.top, 2)

                if let kart = viewModel.cards.first(where: { $0.metric == .steps }) {
                    MetrikBlogu(kart: kart)
                        .padding(.top, 22)
                } else if !viewModel.isLoading {
                    Text("Bu dönemde henüz adım kaydı yok.")
                        .font(.system(size: 15))
                        .foregroundStyle(Color.ftTextSecondary)
                        .padding(.top, 32)
                }

                FircaAyirici(tohum: 812).padding(.vertical, 20)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Herbaryum")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.ftText)
                        .accessibilityAddTraits(.isHeader)
                    Text("Adım hedefini tutturduğun her gün, bir çiçek.")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.ftTextSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 12)

                HerbaryumYapragi(
                    ay: ay,
                    oncekiVar: ayBasi > ilkAy,
                    sonrakiVar: ayBasi < buAy,
                    onceki: { kaydir(-1) },
                    sonraki: { kaydir(1) },
                    cicegeDokun: { gun in
                        var t = Transaction()
                        t.disablesAnimations = true
                        withTransaction(t) { secili = gun }
                    }
                )
            }
            .padding(.horizontal, Constants.Layout.screenPadding)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .kenarErimesi()
        .refreshable {
            if let user = auth.currentUser { await viewModel.load(context: modelContext, user: user) }
        }
        .klasikEkran("Adım")
        .task(id: auth.currentUser?.id) {
            if viewModel.period == .year { viewModel.setPeriod(.month) }
            if let user = auth.currentUser { await viewModel.load(context: modelContext, user: user) }
        }
        // Kart kendi içinde solup belirir; sistem geçişi kapalı.
        .fullScreenCover(item: $secili) { gun in
            HerbaryumCicekKarti(gun: gun) {
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) { secili = nil }
            }
            .presentationBackground(.clear)
        }
    }

    private func kaydir(_ yon: Int) {
        guard let yeni = Calendar.current.date(byAdding: .month, value: yon, to: ayBasi) else { return }
        ayBasi = min(max(yeni, ilkAy), buAy)
    }
}
