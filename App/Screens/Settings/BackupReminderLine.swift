import SenseiCore
import SwiftUI

/// At the top of the board and at home, while a backup is due. A tap opens the
/// backup screen.
struct BackupReminderLine: View {
    /// Given again when the day changes.
    let today: Date
    /// A board always has students and sessions.
    let hasData: Bool
    /// A card at home, a line above the board.
    let isCard: Bool
    let open: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(LastBackup.key) private var lastBackup: Double?

    init(today: Date, hasData: Bool = true, isCard: Bool = false, open: @escaping () -> Void) {
        self.today = today
        self.hasData = hasData
        self.isCard = isCard
        self.open = open
    }

    var body: some View {
        let text = backupReminderText(
            last: LastBackup.date(lastBackup), now: today, hasData: hasData, calendar: .current)
        if let text {
            VStack(spacing: 0) {
                Button(action: open) { line(text) }
                    .buttonStyle(.plain)
                    .background(
                        Theme.link.tint.color,
                        in: RoundedRectangle(cornerRadius: isCard ? Theme.cardRadius : 0))
                    .accessibilityHint("Ouvrir la sauvegarde")
                    .accessibilityIdentifier("backup-reminder")
                if !isCard { Divider() }
            }
        }
    }

    private func line(_ text: String) -> some View {
        // Very large, the action goes under the text of the card.
        let isStacked = isCard && typeSize.isAccessibilitySize
        let layout =
            isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Image(systemName: "externaldrive.fill.badge.exclamationmark")
                .foregroundStyle(Theme.link.text.color)
                .accessibilityHidden(true)
            Text(text)
                .fontWeight(.semibold)
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.leading)
            if !isStacked { Spacer() }
            Text("Sauvegarder").foregroundStyle(Theme.link.text.color)
        }
        .padding(.horizontal)
        .padding(.vertical, isCard ? 12 : 0)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
}
