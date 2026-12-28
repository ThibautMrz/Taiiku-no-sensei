import SwiftUI

/// The name of a student and the menu to rename or archive them.
struct StudentNameCell: View, Equatable {
    let row: BoardSnapshot.Row
    /// The selected session.
    let cell: BoardSnapshot.Cell
    let canEdit: Bool
    let actions: BoardActions

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.row == other.row && one.cell == other.cell && one.canEdit == other.canEdit
    }

    var body: some View {
        HStack(spacing: 4) {
            StudentNameText(row: row, cell: cell)
                .frame(maxWidth: .infinity, alignment: .leading)
            if canEdit { StudentMenu(row: row, actions: actions) }
        }
    }
}

/// The name of a student, and what to know about them for the selected session.
/// It has no action yet: opening the card of the student will go here.
struct StudentNameText: View {
    let row: BoardSnapshot.Row
    let cell: BoardSnapshot.Cell

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(row.name)
                .font(.body.weight(.medium))
                .lineLimit(hasNotes ? 1 : 2)
                .minimumScaleFactor(0.8)
                .accessibilityIdentifier("student-\(row.name)")
            if hasNotes { notes }
        }
        // Smaller letters for a long name only, never for lack of height.
        .fixedSize(horizontal: false, vertical: true)
    }

    private var hasNotes: Bool {
        cell.mark == nil || cell.isExempt || row.isArchived || row.className != nil
    }

    private var notes: some View {
        HStack(spacing: 6) {
            if cell.isExempt {
                Text("Dispensé")
                    .fontWeight(.semibold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Color.indigo.opacity(0.3), in: Capsule())
                    .accessibilityIdentifier("exempt-\(row.name)")
            }
            if cell.mark == nil {
                Text("Non inscrit").foregroundStyle(.secondary)
            }
            if row.isArchived {
                Text("Archivé")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("archived-\(row.name)")
            }
            if let className = row.className {
                Text(className).foregroundStyle(.secondary)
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
