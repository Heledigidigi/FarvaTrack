# FarvaTrack: proje rehberi

iOS 17+ fitness ve sağlık takip uygulaması. Swift 5 dil modu, SwiftUI, MVVM, `@Observable`, async/await, SwiftData (çevrimdışı), Firebase (Auth, Firestore), dosyalar için Cloudflare R2 (medya sunucusu). Arayüz metinleri ve kod yorumları **Türkçe**.

## Derleme ve doğrulama

- Proje dosyası repoda yok; `project.yml` (XcodeGen) tek kaynaktır. Hedefler: `FarvaTrack` (uygulama), `FarvaTrackWidget` (WidgetKit uzantısı), `FarvaTrackTests`.
- Linux ortamında Swift/Xcode derlenemez. Doğrulama **GitHub Actions** ile yapılır (`.github/workflows/build.yml`): her push'ta cihaz için Release derlemesi, simülatörde testler, ad-hoc imzalı IPA.
- CI sonuçları her çalıştırmada **`ci-logs` branch'ine** yazılır: `STATUS.txt`, `build-errors.txt`, `test-summary.txt`, tam `build.log` / `test.log`. Okumak için: `git fetch --depth=1 origin ci-logs && git show FETCH_HEAD:STATUS.txt`.
- Çalışma akışı: özellik branch'inde çalış → push → `ci-logs`'ta o commit'in sonucunu bekle. Yeşilse **CI dalı kendisi `main`'e birleştirir** (önce hızlı ileri, olmazsa birleştirme commit'i + `main` derlemesini başlatır); `STATUS.txt`'deki `main:` satırı sonucu yazar. Çakışma (`CAKISMA`) ya da `HATA` varsa elle birleştir. `.github/workflows` dosyasını değiştiren dal CI jetonuyla birleştirilemez (`HATA`): onu elle birleştir. Birleştirilmesi istenmeyen deneme dalının adı `deneme/` ile başlasın.
- **Birden fazla sohbet (oturum) aynı anda çalışır.** Bu yüzden her oturumun başında, kod değiştirmeden önce: `git fetch origin` → `main`'e girmemiş dalları listele (`for b in $(git branch -r | grep -v -E 'HEAD|ci-logs|/main$'); do echo "$(git rev-list --count origin/main..$b) $b"; done`; 0'dan büyük olan varsa kullanıcıya söyle). Yeni dalı **her zaman güncel `origin/main`'den** aç; uzun süren işte push'tan önce `origin/main`'i dala birleştir. Kullanıcıya IPA verirken `STATUS.txt`'deki `main'in gerisinde: N commit` 0 değilse o dalın IPA'sı eksiktir: birleşik IPA `main`'in yeni derlemesindedir.
- `main`'e gelen commit bir dalda zaten başarıyla derlendiyse iş akışı (`check` işi, Linux, birkaç saniye) derlemeyi atlar; `ci-logs`'a yazmaz. IPA o dalın çalıştırmasındadır (Actions → en üstteki yeşil derleme, dal adı ne olursa olsun → Artifacts → `FarvaTrack-IPA`).

## Mimari kuralları

- Her modül: `Features/<Modül>/{Models,ViewModels,Views}`. ViewModel'ler `@MainActor @Observable final class`.
- Servisler protokol arkasında (`FirebaseServicing`, `WorkoutSyncing`, `HealthDataProviding`); testler sahte uygulamalarla yazılır.
- Kayıt deseni: SwiftData ana kaynak; `needsSync` bayrağı + arka planda Firestore yüklemesi; silmeler `PendingDeletionStore` ile kuyruklanır; çakışmada bekleyen yerel değişiklik kazanır, yoksa `updatedAt` daha yeni olan.
- Firestore yolları `users/{uid}/<koleksiyon>`; genel işlemler `FirestoreCollectionClient` üzerinden. Kurallar `firebase/firestore.rules`.
- TestFlight: `.github/workflows/testflight.yml` elle çalıştırılır; App Store Connect API anahtarıyla otomatik imzalar ve yükler (secret'lar README'de).
- Dosyalar (sohbet medyası, ses, sticker, baloncuk, profil fotoğrafı, diyet fotoğrafı) Firebase Storage'da değil, `cloudflare/media-worker` (Worker + R2) üzerinden; izinler `src/rules.js`, testler `node --test test/*.test.js`. Ayrıntı: `docs/moduller/sohbet.md`.
- Firebase yalnızca `GoogleService-Info.plist` varsa başlar (`FirebaseBootstrap`); yoksa uygulama kurulum ekranıyla açılır. Plist CI'da `GOOGLE_SERVICE_INFO_PLIST` secret'ından yazılır, repoya eklenmez.
- `SharedStore.swift` hem uygulama hem widget hedefinde derlenir; uygulamaya özel tiplere bağımlı olmamalı. App Group: `group.com.farvatrack.shared`.
- Renkler `Color.ft*`: her biri açık (klasik tema) ve koyu (koyu tema) değerle tanımlı (`Color.ftDynamic`); tema kökte `preferredColorScheme(AppTheme.colorScheme)` ile seçilir. Ekran zemini `.ftScreenBackground()` (klasikte vintage görsel, koyuda düz renk); kart dışı yazıda `Color.ftText`, silik dolgularda `Color.ftSubtle(_:)` kullan, `.white`/`Color.white.opacity` kullanma (klasik zeminde kaybolur). Önemli aksiyonlarda `Haptics`, VoiceOver etiketleri zorunlu.
- Klasik tasarım: kart yok, çizimler kâğıt zeminde, `murekkepGolgesi()`; ortak parçalar `Core/Components/Klasik/` (`Firca`, `.klasikEkran(_:sag:)`, `KlasikAyarSayfasi`, `MinikDugme`…). Ayrıntı: `docs/moduller/klasik.md`.
- Sağlık içeriğinde güvenlik: 18 yaş altına kilo verme hedefi yok, BMI 18,5 altı hedef engellenir, tıbbi tavsiye dili kullanılmaz.

## Modül notları

Bitmiş modüllerin ayrıntıları ayrı dosyalarda; **yalnız o modülde çalışırken oku**:
- `docs/moduller/sohbet.md`: sohbet (8A–8H, temalar, medya saklama, arama, push)
- `docs/moduller/diyet.md`: diyet programı (**2026-12-02'de kullanımdan kaldırıldı**: Beslenme'deki girişleri gizli; kod, Firestore/SwiftData kayıtları ve sohbetteki eski diyet kartları duruyor)
- `docs/moduller/klasik.md`: klasik tema, Özet ve Özet'ten açılan ekranlar
- `docs/moduller/egzersiz.md`: egzersiz / antrenman, "Bugün" ekranı

Aşama 1–10 tamam (giriş, egzersiz, beslenme/su/uyku/kilo, atık sayacı, istatistik/rozet, profil, antrenman programları ve canlı mod, sohbet, diyet, sohbet temaları). Sonraya kalanlar: rozet tasarımı, vücut ölçüleri (anatomi) ekranı.

Yeni modül eklerken: `AppRoute` (Özet'ten açılan sayfa) veya `AppTab`, SwiftData şeması (`FarvaTrackApp`), `LiveDashboardDataSource`, Firestore kuralları, `Constants.Collection.userSubcollections` (hesap silme), `LocalDataCleaner` ve `DataExporter` güncellenir.
