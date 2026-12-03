import Foundation

/// Adım herbaryumu: hedefin tutturulduğu her gün için bastırılmış bir çiçek.
/// Hangi günün hangi çiçeği alacağı ve hangi açıyla duracağı tarihten türetilir (her açılışta aynı).
enum Herbaryum {
    struct Cicek: Equatable {
        /// Görsel adı: `HerbCicek_<dosya>`.
        let dosya: String
        let latince: String
        let turkce: String

        var gorsel: String { "HerbCicek_\(dosya)" }
    }

    static let cicekler: [Cicek] = [
        .init(dosya: "yabangulu", latince: "Rosa canina", turkce: "yaban gülü"),
        .init(dosya: "unutmabeni", latince: "Myosotis", turkce: "unutmabeni"),
        .init(dosya: "kozmos", latince: "Cosmos bipinnatus", turkce: "kozmos"),
        .init(dosya: "pegemberi", latince: "Centaurea cyanus", turkce: "peygamber çiçeği"),
        .init(dosya: "ortanca", latince: "Hydrangea", turkce: "ortanca"),
        .init(dosya: "duguncicegi", latince: "Ranunculus acris", turkce: "düğün çiçeği"),
        .init(dosya: "sakayik", latince: "Paeonia", turkce: "şakayık"),
        .init(dosya: "anemon", latince: "Anemone", turkce: "anemon"),
        .init(dosya: "hezaren", latince: "Delphinium", turkce: "hezaren"),
        .init(dosya: "cuhacicegi", latince: "Primula vulgaris", turkce: "çuha çiçeği"),
        .init(dosya: "klematis", latince: "Clematis", turkce: "klematis"),
        .init(dosya: "gelincik", latince: "Papaver rhoeas", turkce: "gelincik"),
        .init(dosya: "aynisefa", latince: "Calendula officinalis", turkce: "aynısefa"),
        .init(dosya: "hodan", latince: "Borago officinalis", turkce: "hodan"),
        .init(dosya: "corekotu", latince: "Nigella damascena", turkce: "çörekotu çiçeği"),
        .init(dosya: "sardunya", latince: "Geranium pratense", turkce: "çayır sardunyası"),
        .init(dosya: "noelgulu", latince: "Helleborus", turkce: "Noel gülü"),
        .init(dosya: "elmacicegi", latince: "Malus", turkce: "elma çiçeği"),
        .init(dosya: "minecicegi", latince: "Verbena", turkce: "mine çiçeği"),
        .init(dosya: "uyuzotu", latince: "Scabiosa columbaria", turkce: "uyuz otu"),
        .init(dosya: "yabanihavuc", latince: "Daucus carota", turkce: "yabani havuç")
    ]

    /// Çiçek sayısıyla aralarında asal adım: art arda günler bütün çiçekleri dolaşır, yan yana aynı çiçek gelmez.
    static let adim: Int = [7, 5, 11, 13, 17].first { ebob($0, cicekler.count) == 1 } ?? 1

    private static func ebob(_ a: Int, _ b: Int) -> Int { b == 0 ? a : ebob(b, a % b) }

    /// Günün sıra numarası (1970'ten bu yana gün); ay değişse de çiçekler kaymaz.
    static func gunNo(_ tarih: Date, takvim: Calendar = .current) -> Int {
        let b = takvim.dateComponents([.year, .month, .day], from: tarih)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let gun = utc.date(from: b) ?? tarih
        return Int((gun.timeIntervalSince1970 / 86_400).rounded())
    }

    static func cicek(_ tarih: Date, takvim: Calendar = .current) -> Cicek {
        let n = gunNo(tarih, takvim: takvim)
        let i = ((n * adim + 3) % cicekler.count + cicekler.count) % cicekler.count
        return cicekler[i]
    }

    /// Çiçeğin kâğıda bastırıldığı açı, -20…20 derece.
    static func aci(_ tarih: Date, takvim: Calendar = .current) -> Double {
        let n = gunNo(tarih, takvim: takvim)
        return Double(((n * 37) % 41 + 41) % 41 - 20)
    }

    // MARK: - Ay

    struct Gun: Identifiable, Equatable {
        let tarih: Date
        let gun: Int
        /// Kayıt yoksa nil (gelecek günler, veri olmayan günler).
        let adim: Double?
        let bugun: Bool
        let hedefte: Bool
        var id: Date { tarih }
    }

    struct Ay: Equatable {
        let baslangic: Date
        /// Ayın ilk gününden önceki boş hücre sayısı (Pazartesi başlar).
        let bosluk: Int
        let gunler: [Gun]
        /// Etiketteki "N gün": geçmiş aylarda ayın tamamı, bu ay bugüne kadar.
        let gecenGun: Int

        var cicekSayisi: Int { gunler.filter(\.hedefte).count }
        var enIyi: Gun? {
            gunler.filter { ($0.adim ?? 0) > 0 }.max { ($0.adim ?? 0) < ($1.adim ?? 0) }
        }
    }

    /// `ayBasi` ayının ızgarası. `gunluk` gün başı → o günün toplam adımı.
    static func ay(_ ayBasi: Date, gunluk: [Date: Double], hedef: Double, bugun: Date = .now, takvim: Calendar = .current) -> Ay {
        let bas = takvim.date(from: takvim.dateComponents([.year, .month], from: ayBasi)) ?? ayBasi
        let gunSayisi = takvim.range(of: .day, in: .month, for: bas)?.count ?? 30
        let haftaGunu = takvim.component(.weekday, from: bas) // 1 = Pazar
        let bosluk = (haftaGunu + 5) % 7
        let bugunBasi = takvim.startOfDay(for: bugun)
        var gunler: [Gun] = []
        for d in 0..<gunSayisi {
            guard let t = takvim.date(byAdding: .day, value: d, to: bas) else { continue }
            let gelecek = t > bugunBasi
            let adim = gelecek ? nil : gunluk[t]
            gunler.append(Gun(tarih: t, gun: d + 1, adim: adim, bugun: t == bugunBasi,
                              hedefte: hedef > 0 && (adim ?? 0) >= hedef))
        }
        let buAy = takvim.isDate(bas, equalTo: bugunBasi, toGranularity: .month)
        let gecen = buAy ? takvim.component(.day, from: bugunBasi) : gunSayisi
        return Ay(baslangic: bas, bosluk: bosluk, gunler: gunler, gecenGun: gecen)
    }
}
