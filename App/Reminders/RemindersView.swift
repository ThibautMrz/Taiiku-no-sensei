import Combine
import SenseiCore
import SwiftData
import SwiftUI

/// Turns each reminder on or off, in a sheet.
struct RemindersView: View {
    @Environment(ReminderScheduler.self) private var scheduler
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                if scheduler.isRefused {
                    Section {
                        Label(
                            "Les notifications de l’appli sont refusées sur cet appareil.",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .foregroundStyle(Theme.forgottenKit.text.color)
                        .accessibilityIdentifier("reminders-refused")
                        Button("Ouvrir les réglages") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                        .foregroundStyle(Theme.link.text.color)
                        .frame(minHeight: 44)
                    }
                }
                Section {
                    toggle("Préparation incomplète", .preparation)
                } footer: {
                    note(
                        "La veille à 18 h, s’il manque l’objectif, le déroulement, l’horaire ou le lieu. Après des vacances : le matin même à 7 h."
                    )
                }
                Section {
                    toggle("Appel non validé", .attendance)
                } footer: {
                    note("À la fin du cours. Sans horaire : à 18 h.")
                }
                Section {
                } footer: {
                    note(
                        "Un rappel donne la classe et l’activité, jamais un nom d’élève. Il n’y en a pas pendant les jours sans cours."
                    )
                }
            }
            .navigationTitle("Rappels")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }.accessibilityIdentifier("close-reminders")
                }
            }
            .task { await scheduler.checkPermission() }
        }
    }

    private func toggle(_ title: String, _ kind: Reminder.Kind) -> some View {
        Toggle(
            title,
            isOn: Binding(
                get: { scheduler.kinds.contains(kind) },
                set: { isOn in Task { await scheduler.set(kind, isOn: isOn, context: context) } })
        )
        .frame(minHeight: 44)
        .accessibilityIdentifier("reminder-\(kind.rawValue)")
    }

    private func note(_ text: String) -> some View {
        Text(text).foregroundStyle(Theme.quietText.color)
    }
}

/// Updates the reminders after each save, and opens the session of the one tapped.
private struct RemindersFollowed: ViewModifier {
    let selection: AppSelection
    let today: Date

    @Environment(ReminderScheduler.self) private var scheduler
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onReceive(
                // Marking a class saves at each tap.
                NotificationCenter.default.publisher(for: ModelContext.didSave)
                    .debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            ) { _ in update() }
            // On leaving too: a save just before is then not forgotten.
            .onChange(of: scenePhase, initial: true) { update() }
            .onChange(of: scheduler.opened, initial: true) { open() }
    }

    private func update() {
        Task { await scheduler.update(from: context) }
    }

    private func open() {
        guard let target = scheduler.opened else { return }
        scheduler.opened = nil
        // It can have been deleted since.
        guard let session = try? SenseiStore(context: context).session(target.sessionID),
            let sequence = session.sequence, let owner = sequence.owner
        else { return }
        switch target.kind {
        case .preparation:
            selection.openPlan(session.id, day: session.day, today: SchoolDay(today, calendar: .current))
        case .attendance:
            selection.openSession(session.id, of: sequence.id, ownerID: owner.id, today: today)
        }
    }
}

extension View {
    func followsReminders(selection: AppSelection, today: Date) -> some View {
        modifier(RemindersFollowed(selection: selection, today: today))
    }
}
