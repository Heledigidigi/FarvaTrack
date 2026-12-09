import SwiftUI

/// Özet'teki "Bu Hafta · Adım"ın "Tümü"sü: İstatistik'teki adım grafiği (Hafta / Ay) ve
/// herbaryuma geçiş satırı. Herbaryum kendi tam ekranında açılır (`HerbaryumView`).
/// Yalnız adım okunur (`loadSteps`); diğer metrikler ve rozetler bu ekranda hesaplanmaz.
struct AdimHerbaryumView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = StatisticsViewModel()

    private var donem: Binding<StatsPeriod> {
        Binding(get: { viewModel.period == .year ? .month : viewModel.period }, set: { viewModel.setPeriod($0) })
    }

    var body: some View {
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

                NavigationLink {
                    HerbaryumView(gunluk: viewModel.gunlukAdim, hedef: viewModel.adimHedefi)
                } label: {
                    HerbaryumSatiri(gunluk: viewModel.gunlukAdim, hedef: viewModel.adimHedefi)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Constants.Layout.screenPadding)
            .padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .kenarErimesi()
        .refreshable {
            if let user = auth.currentUser { await viewModel.loadSteps(context: modelContext, user: user) }
        }
        .klasikEkran("Adım")
        .task(id: auth.currentUser?.id) {
            if viewModel.period == .year { viewModel.setPeriod(.month) }
            if let user = auth.currentUser { await viewModel.loadSteps(context: modelContext, user: user) }
        }
    }
}

/// Herbaryuma geçiş: son bastırılan çiçek, ad ve bu ayın çiçek sayısı.
private struct HerbaryumSatiri: View {
    let gunluk: [Date: Double]
    let hedef: Double

    var body: some View {
        let ay = Herbaryum.ay(.now, gunluk: gunluk, hedef: hedef)
        let son = ay.gunler.last(where: \.hedefte)
        HStack(spacing: 12) {
            Group {
                if let son {
                    Image(Herbaryum.cicek(son.tarih).gorsel)
                        .resizable()
                        .scaledToFit()
                        .rotationEffect(.degrees(Herbaryum.aci(son.tarih)))
                        .murekkepGolgesi(hafif: true)
                } else {
                    Image(systemName: "leaf")
                        .font(.system(size: 20))
                        .foregroundStyle(KlasikRenk.soluk)
                }
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Herbaryum").font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.ftText)
                Text(ay.cicekSayisi > 0 ? "Bu ay \(ay.cicekSayisi) çiçek" : "Hedefi tutturduğun her gün bir çiçek")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.ftTextSecondary)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(KlasikRenk.soluk)
        }
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ay.cicekSayisi > 0 ? "Herbaryum, bu ay \(ay.cicekSayisi) çiçek" : "Herbaryum")
        .accessibilityAddTraits(.isButton)
    }
}
