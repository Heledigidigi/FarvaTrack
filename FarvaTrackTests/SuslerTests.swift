import XCTest
@testable import FarvaTrack

/// Beslenme tabağı tavşanı ve uyku ayı kedisi.
@MainActor
final class SuslerTests: XCTestCase {
    func testTavsanYalnizYuzdeYuzOtuzdaGelir() {
        XCTAssertFalse(TabakTavsani.gelmeli(kalori: 2599, hedef: 2000))
        XCTAssertTrue(TabakTavsani.gelmeli(kalori: 2600, hedef: 2000))
        XCTAssertFalse(TabakTavsani.gelmeli(kalori: 5000, hedef: 0))
    }

    func testTavsanEkranUstundenDuserVeTabagaYerlesir() {
        let bas = TabakTavsani.poz(hal: .geliyor, sure: 0)
        XCTAssertEqual(bas.ty, -470, accuracy: 0.001)
        XCTAssertEqual(bas.golgeOpaklik, 0, accuracy: 0.001)
        // Çarpma anı: tabanda, hafif ezik.
        let carpma = TabakTavsani.poz(hal: .geliyor, sure: TabakTavsani.dusmeSuresi * 0.56)
        XCTAssertEqual(carpma.ty, 0, accuracy: 0.001)
        XCTAssertGreaterThan(carpma.sx, 1)
        XCTAssertLessThan(carpma.sy, 1)
        // Yerleşince düz durur, sonra nefes alır (sıçrama yok).
        XCTAssertEqual(TabakTavsani.poz(hal: .geliyor, sure: TabakTavsani.dusmeSuresi), TavsanPozu())
        let nefes = TabakTavsani.poz(hal: .geliyor, sure: TabakTavsani.dusmeSuresi + 1.8)
        XCTAssertEqual(nefes.ty, 0, accuracy: 0.001)
        XCTAssertEqual(nefes.sx, 1.014, accuracy: 0.001)
    }

    func testTavsanKacincaKaybolur() {
        let son = TabakTavsani.poz(hal: .kaciyor, sure: TabakTavsani.kacmaSuresi)
        XCTAssertEqual(son.opaklik, 0, accuracy: 0.001)
        XCTAssertEqual(son.golgeOpaklik, 0, accuracy: 0.001)
        XCTAssertGreaterThan(son.tx, 100)
    }

    func testTavsanTabaginOrtasinda() {
        // Görselin ağırlık merkezi (%51,8 · %53,3) tabak merkezine gelir.
        let b = TabakTavsani.boyut, k = TabakTavsani.kayma
        XCTAssertEqual(125 + k.width - b.width / 2 + b.width * 0.518, 125, accuracy: 0.01)
        XCTAssertEqual(125 + k.height - b.height / 2 + b.height * 0.533, 125, accuracy: 0.01)
    }

    func testKediAyinTepesindeYatar() {
        let c = AyKedisi.cerceve
        // Yatış çizgisi (görselde y = 250/390) ayın tepesinin (y = 6) 5 pt altında, gövdenin ortası ayın ortasında.
        XCTAssertEqual(c.minY + c.height * 250 / 390, 11, accuracy: 0.01)
        XCTAssertEqual(c.minX + c.width * 210 / 560, 100, accuracy: 0.01)
        XCTAssertEqual(c.width, 130, accuracy: 0.001)
    }
}
