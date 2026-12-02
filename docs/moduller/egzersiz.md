# Egzersiz / antrenman

Yalnız `Features/Exercise` veya `Features/Training` üzerinde çalışırken oku.

## "Bugün" ekranı (klasik tasarım, 2026-12-02)

Tuval: https://claude.ai/artifact/8Jf8pMMTcfErwDNmEMzkYz ("Bugün" panosu + turuncu not).

- Sekme: `EgzersizBugunView` (`Features/Training/Views`). Eski `ExerciseListView`, `LiveWorkoutView`, `TodayTrainingCard`, `WorkoutDetailView`, `CreateWorkoutView` kaldırıldı.
- Her açılışta Bugün; ‹ › ile geçmiş günler (salt görüntüleme, o günün `Workout` kayıtlarından `LiveSession.make(from:)`). Boş gün: hilal + "Dinlenme günü" / "Yine de antrenman ekle".
- Bugünün kaynağı `LiveWorkoutViewModel.session` (`LiveSession`, `UserDefaultsLiveSessionStore`): bugün kaydı varsa `resume(from:)`, yoksa programdaki şablon (`ProgramPlanner.plan`) `start(...)`. Gün değişince `closeIfStale()`.
- "Başla"/"Bitir" yok: her değişiklik `commit` → `WorkoutAutosaving.persist` (`ExerciseViewModel`): işaretli setler `Workout` kaydına yazılır (`session.workoutID`), hiç işaretli set kalmazsa kayıt silinir.
- Aynı anda tek egzersiz açık. Set satırı: no · kg × tekrar · `FircaTik`. Kiloya dokununca yalnız kilo ±2,5, tekrara dokununca yalnız tekrar ±1 (`SetAlani`). Süre modunda ±5 dk.
- Egzersiz ⋯ (`Menu`): başka egzersizle değiştir (işaretler korunur), yukarı/aşağı taşı, bugünden çıkar. "Set ekle", "Egzersiz ekle".
- Egzersiz ekle: alttan açılan `ExercisePickerView` (`recent`: son yaptıkların, arama, bölge çipleri; `.medium/.large`).
- Dinlenme sayacı ve dinlenme bildirimi yok (set sırasında bakılmıyor). Başlıkta gün türü, "Geçen sefer", süre yok.
- Programlar/şablonlar: başlıktaki sürgü simgesi → `ProgramsView`.
- Kayıt: `Workout` (SwiftData) ↔ Firestore `ExerciseViewModel.syncAll`; "geçen sefer" ağırlıkları `ProgramPlanner.lastPerformance`.
