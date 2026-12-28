import SenseiCore
import SwiftData
import SwiftUI

/// Makes a backup file and restores one, in a sheet. Each asks first.
struct BackupView: View {
    /// Called as soon as the data is replaced: every object read before is gone.
    let onRestore: @MainActor () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    // Only counted, to know if there is something to back up.
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @AppStorage(LastBackup.key) private var lastBackup: Double?

    @State private var isConfirmingExport = false
    @State private var isExporting = false
    @State private var document: BackupDocument?
    @State private var isImporting = false
    @State private var isReading = false
    @State private var pending: PendingRestore?
    @State private var isConfirmingRestore = false
    @State private var problem: BackupProblem?
    @State private var isShowingProblem = false
    /// What was just done.
    @State private var success: String?

    /// A file already checked, waiting for the answer to the question.
    private struct PendingRestore {
        let data: Data
        let date: Date
    }

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    init(onRestore: @escaping @MainActor () -> Void) {
        self.onRestore = onRestore
    }

    var body: some View {
        NavigationStack {
            Form {
                if let success {
                    Section {
                        Label {
                            Text(success)
                        } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("backup-success")
                    }
                }
                exportSection
                importSection
            }
            .navigationTitle("Sauvegarde")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .accessibilityIdentifier("close-backup")
                }
            }
            // Not on the same view as the exporter: only one of them would open.
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.senseiBackup]) {
                finishImport($0)
            }
        }
        .fileExporter(
            isPresented: $isExporting, document: document, contentType: .senseiBackup,
            defaultFilename: backupFileName(appName: appName, on: .now, calendar: .current)
        ) {
            finishExport($0)
        }
        .alert("Créer une sauvegarde ?", isPresented: $isConfirmingExport) {
            Button("Choisir un lieu") { afterDismissal { export() } }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(
                "Ce fichier contient des données d’élèves et n’a pas de mot de passe. "
                    + "Choisis un lieu protégé.")
        }
        .alert(restoreQuestion, isPresented: $isConfirmingRestore, presenting: pending) { pending in
            Button("Remplacer les données", role: .destructive) { restore(pending) }
            Button("Annuler", role: .cancel) {}
        } message: { _ in
            Text("La restauration remplace toutes les données actuelles.")
        }
        .alert(problem?.title ?? "", isPresented: $isShowingProblem, presenting: problem) { _ in
            Button("OK", role: .cancel) {}
        } message: { problem in
            Text(problem.message)
        }
    }

    // MARK: Sections

    private var exportSection: some View {
        let hasData = !classes.isEmpty || !groups.isEmpty
        return Section {
            Text(lastBackupText)
                .accessibilityIdentifier("last-backup")
            action("Créer une sauvegarde", image: "square.and.arrow.up", id: "create-backup") {
                success = nil
                isConfirmingExport = true
            }
            .disabled(!hasData || isReading)
        } footer: {
            Text(
                hasData
                    ? "Un seul fichier garde les classes, les groupes, les séquences et le suivi."
                    : "Il n'y a encore rien à sauvegarder.")
        }
    }

    private var importSection: some View {
        Section {
            action("Restaurer", image: "arrow.counterclockwise", id: "restore-backup") {
                success = nil
                pickFile()
            }
            .disabled(isReading)
            if isReading {
                ProgressView("Lecture du fichier…")
            }
        } footer: {
            Text("Reprend un fichier de sauvegarde, sur cet appareil ou sur un autre.")
        }
    }

    private func action(
        _ title: String, image: String, id: String, run: @escaping () -> Void
    ) -> some View {
        Button(action: run) {
            Label(title, systemImage: image)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier(id)
    }

    private var lastBackupText: String {
        guard let date = LastBackup.date(lastBackup) else { return noBackupText }
        return "Dernière sauvegarde : \(fullDayText(date, calendar: .current))"
    }

    private var restoreQuestion: String {
        guard let pending else { return "" }
        return "Restaurer la sauvegarde du \(fullDayText(pending.date, calendar: .current)) ?"
    }

    // MARK: Backup

    private func export() {
        do {
            let new = BackupDocument(data: try BackupService(context: context).export(now: .now))
            #if DEBUG
            if let file = DemoBackupFile.current {
                finishExport(file.write(new.data))
                return
            }
            #endif
            document = new
            isExporting = true
        } catch {
            fail(.notWritten, error)
        }
    }

    /// Only a file really written counts as a backup. A cancelled one is not told.
    private func finishExport(_ result: Result<URL, any Error>) {
        document = nil
        switch result {
        case .success:
            lastBackup = Date.now.timeIntervalSinceReferenceDate
            success = "Sauvegarde enregistrée."
        case .failure(let error):
            if isCancellation(error) { return }
            afterDismissal { fail(.notWritten, error) }
        }
    }

    // MARK: Restore

    private func pickFile() {
        #if DEBUG
        if let file = DemoBackupFile.current {
            finishImport(file.pick())
            return
        }
        #endif
        isImporting = true
    }

    /// Checks the whole file before asking whether to replace the data.
    private func finishImport(_ result: Result<URL, any Error>) {
        switch result {
        case .success(let url):
            // The access to a file outside the app is asked for here, and given
            // back once the file is read.
            let isScoped = url.startAccessingSecurityScopedResource()
            isReading = true
            Task {
                let contents: Result<PendingRestore, any Error>
                do {
                    let data = try await readBackupFile(at: url)
                    contents = .success(PendingRestore(data: data, date: try decodeBackupFile(data).createdAt))
                } catch {
                    contents = .failure(error)
                }
                if isScoped { url.stopAccessingSecurityScopedResource() }
                afterDismissal {
                    isReading = false
                    switch contents {
                    case .success(let checked):
                        pending = checked
                        isConfirmingRestore = true
                    case .failure(let error):
                        fail(BackupProblem(reading: error), error)
                    }
                }
            }
        case .failure(let error):
            if isCancellation(error) { return }
            afterDismissal { fail(.unreadable, error) }
        }
    }

    private func restore(_ checked: PendingRestore) {
        do {
            try BackupService(context: context).restore(checked.data)
            lastBackup = LastBackup.seconds(restoring: checked.date, now: .now)
            success = "Sauvegarde restaurée."
            onRestore()
        } catch {
            afterDismissal { fail(.notRestored, error) }
        }
    }

    // MARK: Errors

    private func isCancellation(_ error: any Error) -> Bool {
        (error as? CocoaError)?.code == .userCancelled
    }

    private func fail(_ new: BackupProblem, _ error: any Error) {
        logFailure("Backup", error)
        problem = new
        isShowingProblem = true
    }
}
