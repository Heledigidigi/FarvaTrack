# Egzersiz / antrenman

Yalnız `Features/Exercise` veya `Features/Training` üzerinde çalışırken oku.

## Bugünkü kod (2026-12-02)

- Sekme: `ExerciseListView` (üstte `TodayTrainingCard`, kategori çipleri, günlere göre antrenman listesi, haftalık özet). Antrenman kaydı `Workout` (SwiftData) → `ExerciseViewModel.save(WorkoutDraft)`.
- Canlı mod: `LiveWorkoutView` (tam ekran) + `LiveWorkoutViewModel` (ortamda, `MainTabView`'da kurulur). Durum `LiveSession` (`LiveExercise` → `LiveSet`), her değişiklikte `UserDefaultsLiveSessionStore`'a yazılır. Dinlenme: `restEndsAt`/`restTotalSeconds`, `adjustRest(by:)` (±15), `skipRest()`, bildirim `RestTimerScheduling`.
- Dinlenme süresi egzersiz başına `TemplateExercise.restSeconds` (şablonda). Programlar/şablonlar: `TrainingViewModel`, `ProgramsView`, `ProgramPlanner.lastPerformance` (geçen sefer).

## Klasik "Bugün" ekranı (karar 2026-12-02, henüz kodda değil)

Tuval: https://claude.ai/artifact/8Jf8pMMTcfErwDNmEMzkYz ("Bugün" panosu + turuncu not). `ExerciseListView` + `LiveWorkoutView` yerine tek tarihli gün ekranı:
- Her açılışta Bugün; ‹ › ile geçmiş günler (salt görüntüleme); dinlenme günü boş durumu ("Yine de antrenman ekle").
- "Başla" yok: bugünün egzersizleri alt alta. Aynı anda tek egzersiz açık; küçük satır = tik halkası + ad.
- Set satırı: no · kg × tekrar · fırça tik. Kiloya dokununca yalnız kilo ±(2,5), tekrara dokununca yalnız tekrar ±(1).
- Egzersiz ⋯: başka egzersizle değiştir, yukarı/aşağı taşı, bugünden çıkar. Altta "Set ekle", listenin sonunda "Egzersiz ekle".
- Dinlenme sayacı yok (2026-12-02: set sırasında bakılmıyor); `restEndsAt`, ±15, dinlenme bildirimi kaldırılacak.
- Setler anında kaydedilir; "Antrenmanı bitir" yok. Başlıkta gün türü, "Geçen sefer", süre ve "3/5 set" özetleri yok.
- Egzersiz ekle: alttan açılan kâğıt (arama, son yaptıkların, bölge çipleri); dokununca bugünün sonuna eklenir.
