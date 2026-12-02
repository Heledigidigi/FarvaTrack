# Klasik tema ve Özet ekranları (tamamlandı)

Klasik tasarımlı bir ekranda çalışırken oku.

- Özet ekranı (klasik tasarım, 2026-11-26): kart yok, çizimler doğrudan kâğıt zeminde ve `murekkepGolgesi()` ile gölgeli. Parçalar `Features/Dashboard/Views/OzetCizimleri.swift` (fırça halkası `FircaHalka`, `BulutluHilal`, `SuzulenTuy`, modül simgeleri `ModulSimgesi`/`OzetModulOgesi`) ve `BuyuyenCicekler.swift` (haftalık adım: hedefin %45'ine kadar tohum, sonra kademeli açılan örümcek zambağı). Kaydırma kenarları maskeyle erir (`kenarErimesi`). Modül şeridinde kısa adlar `AppRoute.ozetAdi` (Kaka, İstatik); diğer ekranlardaki adlar değişmedi. Tasarım tuvali: "Özet — sıradan dışı denemeler".
- Özet'ten açılan ekranlar (klasik tasarım, 2026-11-27; önizleme https://claude.ai/artifact/PC1Mi5cJVdGqWfKX3hTJyR): Adım, Su, Uyku, Kilo, Kaka, İstatistik kartsız, kâğıt zeminde. Ortak parçalar `Core/Components/Klasik/` (`Firca`: fırça şekilleri; `.klasikEkran(_:sag:)` sistem çubuğunu saydam tutar, kenardan kaydırma çalışır; `KlasikAyarSayfasi` Vazgeç/Kaydet sayfası, `HedefSatiri`, `MinikDugme`, `UcluMetrik`, `KlasikSekmeler`). Her ekranın ayarları sağ üstteki sürgü simgesinde. Widget çizimleri ve yapılandırma seçenekleri `FarvaTrack/SharedArt/` altında, iki hedefte birden derlenir (widget düğme eylemleri yalnız `FarvaTrackWidget/WidgetActionIntents.swift`). Su: `CanliDamla` (CoreMotion eğimi), tüp sütunlar, maskot `water.mascot` ("widget" = ana ekrandaki Damla teması), dokunuş miktarı `water.tapAmount`. Uyku: `AyYuzeyi.metal` (gerçek ay dokusu `AyDokusu`, NASA kaynaklı; uyku/hedef arttıkça sağ üstten geçen örtü çekilir), şekerlemeler `SleepEntry.isNap` (gece günde tek, şekerleme ayrı kayıt). Kilo: `TuyunYolu`, `MezuraCetveli`. Kaka: gizli mod `SharedStore.wasteSecret` (widget'ın kendi ayarına ek). İstatistik: yalnız Hafta/Ay, tek tip `GunSutunlari`, program uyumu gün gün (`ProgramGunu`). Rozet tasarımı ve vücut ölçüleri (anatomi) ekranı sonraya kaldı.

## Klasik tema (2026-11-25)

- `AppTheme` (`Utilities/Theme/AppTheme.swift`): `.klasik` (varsayılan) / `.koyu`; `@AppStorage("app.theme")`, Ayarlar → Görünüm (bölümlü seçici). Koyu tema önceki görünümün aynısı.
- Klasik: zemin `Assets/VintageZemin` (parşömen, barok kıvrım, gül, orkide, kelebekler, kurdeleli tavşan pulu; Claude'un ürettiği görsel, telif sorunu yok) `ThemeBackground` ile; kartlar yarı saydam krem (`ftCard` #FBF0D4 %74) + ince sepya kenar (`ftCardBorder`, `cardStyle`); yazı koyu kahve, vurgu kiremit (#A23A2E), düğme dolgusu #8E2A22; modül renkleri soluk tonlar (adım #B0574A, kalori #B9772F, su #5F8796, uyku #7D6A93, kilo #6E8A6A).
- Sekme çubuğu klasikte saydam (`MainTabView.applyTabBarAppearance`, tema değişince `.id(theme)` ile yeniden kurulur). Arama ekranı her temada koyu. Widget'lar temadan etkilenmez.
- Sohbet: varsayılan baloncukta gelen mesaj yazısı ve sesli mesaj ikonları `ftText` (giden vurgu zeminde beyaz).

**Sohbet paneli ve galeri (2026-11-25)**
