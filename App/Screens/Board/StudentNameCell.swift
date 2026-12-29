import SwiftUI

/// The name of a student and the menu to rename or archive them.
struct StudentNameCell: View, Equatable {
    let row: BoardSnapshot.Row
    /// The selected session.
    let cell: BoardSnapshot.Cell
    let canEdit: Bool
    /// The student of the inspector.
    var isChosen = false
    /// In the full table: small letters, and nothing but the name.
    var isInTable = false
    let actions: BoardActions

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.row == other.row && one.cell == other.cell && one.canEdit == other.canEdit
            && one.isChosen == other.isChosen && one.isInTable == other.isInTable
    }

    var body: some View {
        HStack(spacing: 4) {
            StudentNameText(
                row: row, cell: cell, isChosen: isChosen, isInTable: isInTable, open: actions.openCard)
            if canEdit { StudentMenu(row: row, actions: actions) }
        }
    }
}

/// The name of a student, and what to know about them for the selected session.
/// A tap opens their card.
struct StudentNameText: View {
    let row: BoardSnapshot.Row
    let cell: BoardSnapshot.Cell
    /// In a tight row, the name takes hardly more than the height of its text: the
    /// rest of the 44 points is above and below it, where nothing else can be tapped.
    var isTight = false
    var isChosen = false
    var isInTable = false
    let open: @MainActor (_ studentID: UUID) -> Void

    var body: some View {
        let above: CGFloat = isTight ? 6 : 0
        let below: CGFloat = isTight ? 16 : 0
        Button {
            open(row.id)
        } label: {
            texts
                .padding(.top, above)
                .padding(.bottom, below)
                // Around the padding, so that a short text has its 44 points too.
                .frame(
                    maxWidth: .infinity, minHeight: 44, alignment: isTight ? .topLeading : .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(words)
        .accessibilityHint("Ouvrir la fiche")
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("student-\(row.name)")
        .padding(.top, -above)
        .padding(.bottom, -below)
    }

    private var texts: some View {
        ViewThatFits(in: .horizontal) {
            // A tight row stays as low as the others when there is room.
            if isTight && hasNotes {
                HStack(spacing: 6) {
                    name
                    notes
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                name
                if hasNotes { notes }
            }
        }
        // Smaller letters for a long name only, never for lack of height.
        .fixedSize(horizontal: false, vertical: true)
    }

    private var name: some View {
        Text(row.name)
            .font((isInTable ? Font.subheadline : .body).weight(isChosen ? .bold : .medium))
            .lineLimit(hasNotes ? 1 : 2)
            .minimumScaleFactor(isInTable ? 0.65 : 0.8)
            .multilineTextAlignment(.leading)
    }

    private var hasNotes: Bool {
        !isInTable
            && (cell.mark == nil || cell.isExempt || row.isArchived || row.className != nil)
    }

    /// "Élève A, dispensé, archivé, 2de 4"
    private var words: String {
        [
            row.name, cell.isExempt ? "dispensé" : nil, cell.mark == nil ? "non inscrit" : nil,
            row.isArchived ? "archivé" : nil, row.className,
        ].compactMap { $0 }.joined(separator: ", ")
    }

    private var notes: some View {
        HStack(spacing: 6) {
            if cell.isExempt {
                Text("Dispensé")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.exempt.text.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Theme.exempt.tint.color, in: Capsule())
            }
            if cell.mark == nil {
                Text("Non inscrit").foregroundStyle(Theme.quietText.color)
            }
            if row.isArchived {
                Text("Archivé").foregroundStyle(Theme.quietText.color)
            }
            if let className = row.className {
                Text(className).foregroundStyle(Theme.quietText.color)
            }
        }
        .font(.footnote)
        .lineLimit(1)
    }
}

/// Renames or archives a student.
struct StudentMenu: View {
    let row: BoardSnapshot.Row
    let actions: BoardActions

    var body: some View {
        Menu {
            Button("Renommer", systemImage: "pencil") { actions.rename(row.id) }
            if row.isArchived {
                Button("Restaurer", systemImage: "tray.and.arrow.up") { actions.setArchived(false, row.id) }
            } else {
                Button("Archiver", systemImage: "archivebox") { actions.setArchived(true, row.id) }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .imageScale(.large)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Actions pour \(row.name)")
        .accessibilityIdentifier("student-menu-\(row.name)")
    }
}
