import SwiftUI
import UserNotifications

/// Tüm hatırlatıcıları tek yerden yönetir. Ayarlar ilgili modüllerin ViewModel'leriyle aynı depoyu kullanır.
struct RemindersView: View {
    @Environment(AuthViewModel.self) private var auth
    @Environment(WaterViewModel.self) private var water
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase

    @State private var sleep = SleepViewModel()
    @State private var metrics = BodyMetricsViewModel()
    @State private var training = TrainingViewModel()
    @State private var status: UNAuthorizationStatus = .notDetermined
    @State private var showDenied = false

    private static let weekdays: [(name: String, value: Int)] = [
        ("Pazartesi", 2), ("Salı", 3), ("Çarşamba", 4), ("Perşembe", 5),
        ("Cuma", 6), ("Cumartesi", 7), ("Pazar", 1)
    ]

    /// Hatırlatıcılar (klasik tasarım, 2026-12-02): kartsız, bölümler fırça ayırıcıyla; başlıkta modül renginde nokta.
    var body: some View {
        KlasikAyarKaydirma {
            if status == .denied {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Bildirim izni kapalı", systemImage: "bell.slash")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(KlasikRenk.vurgu)
                    AyarDipnotu(metin: "Hatırlatıcıların çalışması için iPhone ayarlarından FarvaTrack bildirimlerini açman gerekiyor.")
                    AyarEylemSatiri(baslik: "Ayarları Aç") { openSettings() }
                }
                .padding(.bottom, 4)
            }

            workoutSection
            AyarAyiraci(tohum: 11)
            waterSection
            AyarAyiraci(tohum: 12)
            sleepSection
            AyarAyiraci(tohum: 13)
            weighInSection
        }
        .toggleStyle(.klasik)
        .klasikEkran("Hatırlatıcılar")
        .alert("Bildirim izni gerekli", isPresented: $showDenied) {
            Button("Ayarları Aç") { openSettings() }
            Button("Vazgeç", role: .cancel) {}
        } message: {
            Text("Hatırlatıcıyı açmak için bildirimlere izin vermelisin.")
        }
        .task(id: auth.currentUser?.id) {
            if let user = auth.currentUser {
                sleep.configure(context: modelContext, user: user)
                metrics.configure(context: modelContext, user: user)
                training.configure(context: modelContext, user: user)
            }
            water.reloadReminderSettings()
            await refreshStatus()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshStatus() } }
        }
    }

    // MARK: - Antrenman
    @ViewBuilder
    private var workoutSection: some View {
        let program = training.activeProgram()
        let slots = training.reminderSlots()
        HatirlaticiBasligi(metin: "Antrenman", renk: KlasikRenk.tik)
        Toggle("Antrenman hatırlatıcısı", isOn: Binding(
            get: { training.reminderSettings.isEnabled },
            set: { enabled in update(workout: { $0.isEnabled = enabled }) }
        ))
        .disabled(program == nil && !training.reminderSettings.isEnabled)

        if training.reminderSettings.isEnabled {
            saatSatiri(Binding(
                get: {
                    Calendar.current.date(bySettingHour: training.reminderSettings.hour,
                                          minute: training.reminderSettings.minute, second: 0, of: .now) ?? .now
                },
                set: { date in
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                    update(workout: {
                        $0.hour = parts.hour ?? 18
                        $0.minute = parts.minute ?? 0
                    })
                }
            ))
        }
        if let program {
            let days = slots.map { ProgramPlanner.weekdayShortNames[($0.weekday + 5) % 7] }.joined(separator: ", ")
            AyarDipnotu(metin: "\(program.name): \(days.isEmpty ? "planlı gün yok" : days). Günleri programdan değiştirebilirsin.")
        } else {
            AyarDipnotu(metin: "Önce Egzersiz → Programlar'dan bir programı aktif yap.")
        }
    }

    // MARK: - Su
    @ViewBuilder
    private var waterSection: some View {
        let ayar = water.reminderSettings
        HatirlaticiBasligi(metin: "Su", renk: Color(hex: "#5F8796"))
        Toggle("Su hatırlatıcısı", isOn: Binding(
            get: { ayar.isEnabled },
            set: { enabled in update(water: { $0.isEnabled = enabled }) }
        ))

        if ayar.isEnabled {
            AyarSecimSatiri(
                baslik: "Sıklık",
                secenekler: [(60, "Saatte bir"), (90, "1,5 saatte bir"), (120, "2 saatte bir"), (180, "3 saatte bir")],
                secili: Binding(
                    get: { ayar.intervalMinutes },
                    set: { value in update(water: { $0.intervalMinutes = value }) }
                )
            )
            HedefSatiri(
                baslik: "Başlangıç",
                deger: String(format: "%02d:00", ayar.startHour),
                birim: "",
                azalt: { update(water: { $0.startHour = max(5, $0.startHour - 1) }) },
                artir: { update(water: { $0.startHour = min(20, $0.startHour + 1, $0.endHour - 1) }) }
            )
            HedefSatiri(
                baslik: "Bitiş",
                deger: String(format: "%02d:00", ayar.endHour),
                birim: "",
                azalt: { update(water: { $0.endHour = max(9, $0.endHour - 1, $0.startHour + 1) }) },
                artir: { update(water: { $0.endHour = min(23, $0.endHour + 1) }) }
            )
        }
    }

    // MARK: - Uyku
    @ViewBuilder
    private var sleepSection: some View {
        HatirlaticiBasligi(metin: "Uyku", renk: Color(hex: "#7D6A93"))
        Toggle("Yatma hatırlatıcısı", isOn: Binding(
            get: { sleep.settings.reminderEnabled },
            set: { enabled in update(sleep: { $0.reminderEnabled = enabled }) }
        ))

        if sleep.settings.reminderEnabled {
            AyarSecimSatiri(
                baslik: "Ne kadar önce",
                secenekler: [(0, "Tam saatinde"), (15, "15 dk önce"), (30, "30 dk önce"), (60, "1 saat önce")],
                secili: Binding(
                    get: { sleep.settings.reminderLeadMinutes },
                    set: { value in update(sleep: { $0.reminderLeadMinutes = value }) }
                )
            )
        }
        NavigationLink {
            SleepView()
        } label: {
            AyarGecisSatiri(baslik: "Önerilen yatış", deger: SleepAnalyzer.timeText(minutes: sleep.recommendedBedtimeMinutes))
        }
        .buttonStyle(.plain)
        AyarDipnotu(metin: "Uyanış saatini ve uyku hedefini Uyku ekranındaki ayarlardan değiştirebilirsin.")
    }

    // MARK: - Tartı
    @ViewBuilder
    private var weighInSection: some View {
        HatirlaticiBasligi(metin: "Kilo", renk: Color(hex: "#6E8A6A"))
        Toggle("Haftalık tartı", isOn: Binding(
            get: { metrics.reminderSettings.isEnabled },
            set: { enabled in update(weighIn: { $0.isEnabled = enabled }) }
        ))

        if metrics.reminderSettings.isEnabled {
            AyarSecimSatiri(
                baslik: "Gün",
                secenekler: Self.weekdays.map { ($0.value, $0.name) },
                secili: Binding(
                    get: { metrics.reminderSettings.weekday },
                    set: { value in update(weighIn: { $0.weekday = value }) }
                )
            )
            saatSatiri(Binding(
                get: {
                    Calendar.current.date(
                        bySettingHour: metrics.reminderSettings.hour,
                        minute: metrics.reminderSettings.minute, second: 0, of: .now
                    ) ?? .now
                },
                set: { date in
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                    update(weighIn: {
                        $0.hour = parts.hour ?? 8
                        $0.minute = parts.minute ?? 0
                    })
                }
            ))
        }
    }

    // MARK: - Yardımcılar
    private func saatSatiri(_ secim: Binding<Date>) -> some View {
        AyarSatiri(baslik: "Saat") {
            DatePicker("Saat", selection: secim, displayedComponents: .hourAndMinute)
                .labelsHidden()
        }
    }

    private func update(workout change: (inout WorkoutReminderSettings) -> Void) {
        var settings = training.reminderSettings
        change(&settings)
        Task { await finish(await training.applyReminder(settings), enabled: settings.isEnabled) }
    }

    private func update(water change: (inout WaterReminderSettings) -> Void) {
        var settings = water.reminderSettings
        change(&settings)
        Task { await finish(await water.applyReminders(settings), enabled: settings.isEnabled) }
    }

    private func update(sleep change: (inout SleepSettings) -> Void) {
        var settings = sleep.settings
        change(&settings)
        Task { await finish(await sleep.applySettings(settings), enabled: settings.reminderEnabled) }
    }

    private func update(weighIn change: (inout WeighInReminderSettings) -> Void) {
        var settings = metrics.reminderSettings
        change(&settings)
        Task { await finish(await metrics.applyReminder(settings), enabled: settings.isEnabled) }
    }

    private func finish(_ ok: Bool, enabled: Bool) async {
        await refreshStatus()
        if ok {
            Haptics.selection()
        } else if enabled {
            showDenied = true
        }
    }

    private func refreshStatus() async {
        status = await NotificationManager.shared.authorizationStatus()
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}

/// Bölüm başlığı: modül renginde küçük fırça noktası + ad.
private struct HatirlaticiBasligi: View {
    let metin: String
    let renk: Color

    var body: some View {
        HStack(spacing: 10) {
            FircaCemberSekli(kalinlik: 3.5, tohum: metin.count)
                .fill(renk)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Text(metin)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.ftText)
        }
        .padding(.top, 24)
        .padding(.bottom, 6)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
