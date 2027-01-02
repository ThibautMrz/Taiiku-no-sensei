import SwiftUI

/// What is not used in every lesson: the archives, the backup and the lock. Each
/// opens in the one sheet of the window.
struct MoreView: View {
    let open: (RosterSheet) -> Void

    @State private var excel = false
    @Environment(AppLock.self) private var lock
    @Environment(ReminderScheduler.self) private var reminders
    @AppStorage(LastBackup.key) private var lastBackup: Double?
    @AppStorage(LastBackup.verifiedKey) private var lastVerified: Double?
    @AppStorage(LastBackup.restoredKey) private var lastRestored: Double?

    init(open: @escaping (RosterSheet) -> Void) {
        self.open = open
    }

    var body: some View {
        List {
            Section {
                row(
                    "Emploi du temps", detail: "Créneaux, vacances, semaines A et B", image: "calendar",
                    colors: Theme.link, id: "more-timetable"
                ) { open(.timetable) }
                row(
                    "Rappels", detail: remindersText, image: "bell",
                    colors: Theme.forgottenKit, id: "more-reminders"
                ) { open(.reminders) }
                row(
                    "Matériel", detail: "Inventaire", image: "shippingbox",
                    colors: Theme.exempt, id: "more-equipment"
                ) { open(.equipment) }
                row(
                    "Bibliothèque", detail: "Documents, vidéos et liens", image: "books.vertical",
                    colors: Theme.link, id: "more-library"
                ) { open(.library) }
                row(
                    "Référentiels", detail: "Critères et barèmes", image: "list.bullet.clipboard",
                    colors: Theme.present, id: "more-frameworks"
                ) { open(.frameworks) }
                row(
                    "Exporter en Excel", detail: "Liste des élèves et notes simples", image: "tablecells",
                    colors: Theme.present, id: "more-excel"
                ) { excel = true }
                .sheet(isPresented: $excel) { ClassExcelView() }
                row(
                    "Archives", detail: "Classes, groupes et élèves", image: "tray.full",
                    colors: Theme.forgottenKit, id: "more-archives"
                ) { open(.archives) }
            }
            Section {
                row(
                    "Sauvegarde", detail: lastBackupText, image: "externaldrive",
                    colors: Theme.link, id: "more-backup"
                ) { open(.backup) }
                row(
                    "Verrouillage", detail: lock.isEnabled ? "Activé" : "Désactivé", image: "lock",
                    colors: Theme.present, id: "more-lock"
                ) { open(.lock) }
            } header: {
                Text("Données").textCase(nil).foregroundStyle(Theme.quietText.color)
            }
        }
        .pageBackdrop()
    }

    private var remindersText: String {
        switch reminders.kinds.count {
        case 0: "Désactivés"
        case 1: reminders.kinds.contains(.preparation) ? "Préparation incomplète" : "Appel non validé"
        default: "Préparation et appel"
        }
    }

    private var lastBackupText: String {
        LastBackup.text(
            last: lastBackup, verified: lastVerified, restored: lastRestored, calendar: .current)
    }

    private func row(
        _ title: String, detail: String, image: String, colors: Theme.Pair, id: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                SymbolCircle(systemName: image, colors: colors)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .fontWeight(.semibold)
                        .foregroundStyle(Color.primary)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier(id)
    }
}

/// The symbol at the start of a line. It is only an ornament.
struct SymbolCircle: View {
    let systemName: String
    let colors: Theme.Pair

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(colors.text.color)
            .frame(width: 40, height: 40)
            .background(colors.tint.color, in: Circle())
            .accessibilityHidden(true)
    }
}
