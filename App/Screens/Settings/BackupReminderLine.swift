import SenseiCore
import SwiftUI

/// At the top of the board, while a backup is due. A tap opens the backup screen.
struct BackupReminderLine: View {
    /// Given again when the day changes.
    let today: Date
    let open: () -> Void

    @AppStorage(LastBackup.key) private var lastBackup: Double?

    init(today: Date, open: @escaping () -> Void) {
        self.today = today
        self.open = open
    }

    var body: some View {
        // A board always has students and sessions.
        let text = backupReminderText(
            last: LastBackup.date(lastBackup), now: today, hasData: true, calendar: .current)
        if let text {
            VStack(spacing: 0) {
                Button(action: open) { line(text) }
                    .buttonStyle(.plain)
                    .background(Color.accentColor.opacity(0.12))
                    .accessibilityHint("Ouvrir la sauvegarde")
                    .accessibilityIdentifier("backup-reminder")
                Divider()
            }
        }
    }

    private func line(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "externaldrive.fill.badge.exclamationmark")
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(text)
                .fontWeight(.semibold)
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.leading)
            Spacer()
            Text("Sauvegarder").foregroundStyle(Color.accentColor)
        }
        .padding(.horizontal)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
