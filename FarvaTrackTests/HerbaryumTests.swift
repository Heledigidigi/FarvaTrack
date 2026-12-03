import XCTest
@testable import FarvaTrack

final class HerbaryumTests: XCTestCase {
    private var takvim: Calendar = {
        var t = Calendar(identifier: .gregorian)
        t.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        t.firstWeekday = 2
        return t
    }()

    private func gun(_ y: Int, _ m: Int, _ d: Int) -> Date {
        takvim.date(from: DateComponents(year: y, month: m, day: d))!
    }

    func testArdArdaGunlerButunCiceklerDolasir() {
        let bas = gun(2026, 11, 1)
        let secilen = (0..<Herbaryum.cicekler.count).map {
            Herbaryum.cicek(takvim.date(byAdding: .day, value: $0, to: bas)!, takvim: takvim).dosya
        }
        XCTAssertEqual(Set(secilen).count, Herbaryum.cicekler.count)
    }

    func testAyniGunHepAyniCicekVeAci() {
        let t = gun(2026, 12, 3)
        let ogle = takvim.date(byAdding: .hour, value: 13, to: t)!
        XCTAssertEqual(Herbaryum.cicek(t, takvim: takvim), Herbaryum.cicek(ogle, takvim: takvim))
        XCTAssertEqual(Herbaryum.aci(t, takvim: takvim), Herbaryum.aci(ogle, takvim: takvim))
        XCTAssertTrue((-20...20).contains(Herbaryum.aci(t, takvim: takvim)))
    }

    func testAyIzgarasiPazartesidenBaslar() {
        // 1 Aralık 2026 Salı: önünde bir boş hücre
        let ay = Herbaryum.ay(gun(2026, 12, 1), gunluk: [:], hedef: 10_000, bugun: gun(2026, 12, 3), takvim: takvim)
        XCTAssertEqual(ay.bosluk, 1)
        XCTAssertEqual(ay.gunler.count, 31)
        XCTAssertEqual(ay.gecenGun, 3)
    }

    func testHedefGunleriCicekOlurGelecekBos() {
        let gunluk: [Date: Double] = [gun(2026, 12, 1): 10_840, gun(2026, 12, 2): 8_120, gun(2026, 12, 4): 12_000]
        let ay = Herbaryum.ay(gun(2026, 12, 1), gunluk: gunluk, hedef: 10_000, bugun: gun(2026, 12, 3), takvim: takvim)
        XCTAssertTrue(ay.gunler[0].hedefte)
        XCTAssertFalse(ay.gunler[1].hedefte)
        XCTAssertTrue(ay.gunler[2].bugun)
        XCTAssertNil(ay.gunler[3].adim, "gelecek gün gösterilmez")
        XCTAssertEqual(ay.cicekSayisi, 1)
        XCTAssertEqual(ay.enIyi?.gun, 1)
    }

    func testGecmisAydaGecenGunAyinTamami() {
        let ay = Herbaryum.ay(gun(2026, 11, 1), gunluk: [:], hedef: 10_000, bugun: gun(2026, 12, 3), takvim: takvim)
        XCTAssertEqual(ay.gecenGun, 30)
        XCTAssertEqual(ay.bosluk, 6) // 1 Kasım 2026 Pazar
    }

    func testKediAnahtarKareleri() {
        XCTAssertEqual(KediHareketi.anahtar(0, [(0, 0), (1, 1)]), 0)
        XCTAssertEqual(KediHareketi.anahtar(1, [(0, 0), (1, 1)]), 1)
        XCTAssertEqual(KediHareketi.anahtar(0.5, [(0, 0), (1, 1)]), 0.5, accuracy: 0.0001)
    }
}
