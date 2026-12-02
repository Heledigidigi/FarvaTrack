import SwiftUI
import SwiftData

/// Özet ekranındaki tek satırlık antrenman durumu; dokununca Egzersiz sekmesine geçer.
struct DashboardTrainingRow: View {
    @Query private var programs: [TrainingProgram]
    @Query private var templates: [WorkoutTemplate]
    @Query private var recentWorkouts: [Workout]
    let onOpen: () -> Void

    init(ownerID: String, onOpen: @escaping () -> Void) {
        let since = Calendar.current.date(byAdding: .day, value: -120, to: Date.now.startOfDay) ?? .distantPast
        _programs = Query(filter: #Predicate<TrainingProgram> { $0.ownerID == ownerID && $0.isActive })
        _templates = Query(filter: #Predicate<WorkoutTemplate> { $0.ownerID == ownerID })
        _recentWorkouts = Query(filter: #Predicate<Workout> { $0.ownerID == ownerID && $0.date >= since })
        self.onOpen = onOpen
    }

    /// Satırda gösterilecek durum: simge, düz metin ve (varsa) kalın yazılacak antrenman adı.
    private var status: (icon: String, text: Text, label: String)? {
        let names = Dictionary(templates.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let plan = ProgramPlanner.plan(
            for: programs.first?.snapshot,
            completed: recentWorkouts.map { CompletedSession(date: $0.date, templateID: $0.templateID.flatMap(UUID.init(uuidString:))) },
            on: .now,
            existingTemplates: Set(names.keys)
        )
        switch plan {
        case .none:
            return nil
        case .rest:
            return ("bed.double", Text("Bugün dinlenme günü"), "Bugün dinlenme günü")
        case .workout(let id, let isDone):
            let name = names[id] ?? ""
            if isDone {
                return ("checkmark.seal", Text("Bugünkü antrenman tamam"), "Bugünkü antrenman tamam")
            }
            return ("dumbbell", Text("Bugün ") + Text(name).bold() + Text(" seni bekliyor"), "Bugün \(name) seni bekliyor")
        }
    }

    var body: some View {
        if let status {
            Button {
                Haptics.impact(.light)
                onOpen()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: status.icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(hex: "#8E3A2E"))
                    status.text
                        .font(.system(size: 14))
                        .foregroundStyle(Color.ftText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(status.label)
            .accessibilityHint("Egzersiz sekmesini açar")
        }
    }
}
