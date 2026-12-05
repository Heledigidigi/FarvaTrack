import XCTest
@testable import FarvaTrack

/// Kişi ekranının temalı hali (`ProfilTemasi`).
final class ProfilTemasiTests: XCTestCase {
    private func secim(_ id: ChatThemeID, _ variant: String? = nil) -> ChatThemeChoice {
        ChatThemeChoice(id: id, variant: variant, by: "a", at: .now)
    }

    func testVarsayilanTemadaKlasikKalir() {
        XCTAssertNil(ProfilTemasi.secim(nil))
        XCTAssertNil(ProfilTemasi.secim(secim(.plain)))
    }

    func testTemalarEslesir() {
        XCTAssertEqual(ProfilTemasi.secim(secim(.rainbow)), .gokkusagi)
        XCTAssertEqual(ProfilTemasi.secim(secim(.skyCats)), .gokten)
        XCTAssertEqual(ProfilTemasi.secim(secim(.hillCat, "gul")), .tepe(.rose))
        XCTAssertEqual(ProfilTemasi.secim(secim(.hillCat)), .tepe(.golden))
        guard case .cayir = ProfilTemasi.secim(secim(.pixelMeadow)) else { return XCTFail("piksel çayır") }
        // Renkler sohbet çubuklarıyla aynı.
        XCTAssertEqual(ProfilTemasi.tepe(.fire).look, .hillFire)
        XCTAssertEqual(ProfilTemasi.cayir(gece: true).look, .pixelNight)
    }

    func testGokkusagiYayiSatirinIcindeKalir() {
        // Yayın tepesi avatar merkezinin üstünde; başlığın üst boşluğu bunu karşılar.
        let tema = ProfilTemasi.gokkusagi
        let avatarMerkezi = tema.ustBosluk + ProfilTemasi.avatarBoyu / 2
        let yayTepesi = avatarMerkezi - (ProfilTemasi.susAvatarMerkezi.y - ProfilTemasi.gokkusagiTepesi)
        XCTAssertGreaterThanOrEqual(yayTepesi, 0)
        XCTAssertLessThan(yayTepesi, 10)
        // Yay avatarın dışından geçer.
        XCTAssertGreaterThan(ProfilTemasi.gokkusagiYaricap.lowerBound, ProfilTemasi.avatarBoyu / 2)
    }

    func testPikselBloklarKareKoseli() {
        XCTAssertEqual(ProfilTemasi.cayir(gece: false).kose, 3)
        XCTAssertEqual(ProfilTemasi.gokten.kose, 16)
        XCTAssertNotNil(ProfilTemasi.cayir(gece: false).dugmeCercevesi)
        XCTAssertNil(ProfilTemasi.gokkusagi.dugmeCercevesi)
    }

    func testCayirKedisiAraSiraGecer() {
        let w: CGFloat = 390
        // 3. saniyede soldan girer, 9 sn'de sağdan çıkar, döngünün kalanında görünmez.
        XCTAssertEqual(PikselCimenSeridi.kediKonumu(zaman: 3, genislik: w) ?? 0, -50, accuracy: 0.001)
        XCTAssertEqual(PikselCimenSeridi.kediKonumu(zaman: 7.5, genislik: w) ?? 0, -50 + (w + 100) / 2, accuracy: 0.001)
        XCTAssertNil(PikselCimenSeridi.kediKonumu(zaman: 3 + 9.5, genislik: w))
        XCTAssertNil(PikselCimenSeridi.kediKonumu(zaman: 2, genislik: w))
        XCTAssertNotNil(PikselCimenSeridi.kediKonumu(zaman: 3 + 28 + 1, genislik: w))
    }

    func testPikselKediCizimiTutarli() {
        let satirlar = PikselCizim.kediGovde + PikselCizim.kediBacak[0]
        XCTAssertEqual(satirlar.count, 8)
        XCTAssertTrue(satirlar.allSatisfy { $0.count == 12 })
        XCTAssertTrue(PikselCizim.kediBacak[1].allSatisfy { $0.count == 12 })
    }
}
