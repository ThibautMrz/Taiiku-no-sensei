import SenseiCore
import SwiftUI

/// A file read, tried in a database in memory, and waiting for the answer of the
/// teacher.
struct CheckedBackup {
    let file: BackupFileContent
    let device: BackupCounts
    /// The key typed to open the file, when this device has none of its own.
    let keyToKeep: RecoveryKey?
}

/// The last step before a restore: what the file holds, next to what it replaces.
struct RestoreCheckView: View {
    let backup: CheckedBackup
    /// The line about the last copy of the data to replace.
    let lastBackup: String
    let restore: @MainActor () -> Void
    let cancel: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var columnWidth: CGFloat = 110

    private struct Row: Identifiable {
        let title: String
        let inFile: Int
        let onDevice: Int
        var id: String { title }
    }

    init(
        backup: CheckedBackup, lastBackup: String, restore: @escaping @MainActor () -> Void,
        cancel: @escaping @MainActor () -> Void
    ) {
        self.backup = backup
        self.lastBackup = lastBackup
        self.restore = restore
        self.cancel = cancel
    }

    var body: some View {
        Form {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Copie du \(fullDayText(backup.file.createdAt, calendar: .current))")
                            .fontWeight(.semibold)
                        Text("Fichier contrôlé, il peut être restauré").foregroundStyle(Theme.quietText.color)
                    }
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("checked-file")
                if backup.file.duplicateCount > 0 {
                    Text(duplicateText(backup.file.duplicateCount))
                        .foregroundStyle(Theme.quietText.color)
                        .accessibilityIdentifier("duplicates")
                }
                if backup.file.lostDrawingCount > 0 {
                    Label(lostDrawingText(backup.file.lostDrawingCount), systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.absent.text.color)
                        .accessibilityIdentifier("lost-drawings")
                }
            }
            Section {
                if !typeSize.isAccessibilitySize { titles }
                ForEach(rows) { line($0) }
            } footer: {
                Text("Les classes, les groupes et les élèves archivés sont comptés.")
                    .foregroundStyle(Theme.quietText.color)
            }
            Section {
                Text("La restauration remplace toutes les données actuelles.")
                    .accessibilityIdentifier("restore-warning")
                // An empty device has nothing to lose.
                if backup.device.schoolClasses + backup.device.groups > 0 {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Dernière sauvegarde de cet appareil")
                            .font(.subheadline)
                            .foregroundStyle(Theme.quietText.color)
                        Text(lastBackup)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("device-last-backup")
                }
                Button(role: .destructive, action: restore) {
                    Text("Remplacer les données")
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.absent.text.color)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("confirm-restore")
            }
        }
        .navigationTitle("Contrôle avant restauration")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annuler", action: cancel)
                    .accessibilityIdentifier("cancel-step")
            }
        }
    }

    private var rows: [Row] {
        let file = BackupCounts(backup.file.content)
        let device = backup.device
        return [
            Row(title: "Classes", inFile: file.schoolClasses, onDevice: device.schoolClasses),
            Row(title: "Groupes", inFile: file.groups, onDevice: device.groups),
            Row(title: "Élèves", inFile: file.students, onDevice: device.students),
            Row(title: "Séquences", inFile: file.sequences, onDevice: device.sequences),
            Row(title: "Séances", inFile: file.sessions, onDevice: device.sessions),
        ]
    }

    /// Read again in each line by VoiceOver.
    private var titles: some View {
        HStack {
            Spacer()
            Text("Ce fichier").frame(width: columnWidth, alignment: .trailing)
            Text("Cet appareil").frame(width: columnWidth, alignment: .trailing)
        }
        .font(.subheadline)
        .foregroundStyle(Theme.quietText.color)
        .accessibilityHidden(true)
    }

    private func line(_ row: Row) -> some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading) {
                    Text(row.title).fontWeight(.semibold)
                    Text("Ce fichier : \(row.inFile)")
                    Text("Cet appareil : \(row.onDevice)")
                }
            } else {
                HStack {
                    Text(row.title)
                    Spacer()
                    Text("\(row.inFile)").fontWeight(.semibold).frame(width: columnWidth, alignment: .trailing)
                    Text("\(row.onDevice)").frame(width: columnWidth, alignment: .trailing)
                }
                .monospacedDigit()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.title), ce fichier : \(row.inFile), cet appareil : \(row.onDevice)")
        .accessibilityIdentifier("count-\(row.title)")
    }
}
