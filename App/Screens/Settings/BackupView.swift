import SenseiCore
import SwiftData
import SwiftUI

/// Makes an encrypted backup file and restores one, in a sheet. The steps that
/// follow a file picker are pushed or shown in the page, never presented: nothing
/// depends on how fast the picker closes.
struct BackupView: View {
    /// Called as soon as the data is replaced: every object read before is gone.
    let onRestore: @MainActor () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    // Only counted, to know if there is something to back up.
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @AppStorage(LastBackup.key) private var lastBackup: Double?
    @AppStorage(LastBackup.verifiedKey) private var lastVerified: Double?

    @State private var path: [Step] = []
    /// Kept only while the system asks where to write it.
    @State private var prepared: PreparedBackup?
    @State private var document: BackupDocument?
    @State private var isExporting = false
    @State private var isImporting = false
    /// The slow work under way, in words.
    @State private var activity: String?
    @State private var notice: Notice?

    /// A page above the first one. It holds what it shows, so that leaving it, in
    /// any way, also forgets the data that was read.
    private struct Step: Hashable {
        enum Content {
            /// The key of this device, to note before the first backup.
            case newKey(RecoveryKey)
            case key(RecoveryKey)
            /// A file that the key of this device does not open.
            case fileKey(BackupEnvelope)
            case check(CheckedBackup)
        }

        let id = UUID()
        let content: Content

        init(_ content: Content) {
            self.content = content
        }

        static func == (one: Step, other: Step) -> Bool { one.id == other.id }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    /// What was just done, or what went wrong.
    private struct Notice: Equatable {
        enum Kind { case success, warning, problem }

        let id = UUID()
        let kind: Kind
        var title: String?
        let text: String
    }

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    init(onRestore: @escaping @MainActor () -> Void) {
        self.onRestore = onRestore
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                Form {
                    noticeSection
                    exportSection
                    importSection
                }
                // It may be above what is on screen.
                .onChange(of: notice) { _, new in
                    guard let new else { return }
                    withAnimation { proxy.scrollTo(new.id, anchor: .top) }
                    AccessibilityNotification.Announcement("\(new.title ?? "") \(new.text)").post()
                }
            }
            .navigationTitle("Sauvegarde")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .accessibilityIdentifier("close-backup")
                }
            }
            .navigationDestination(for: Step.self) { page($0) }
            // Not on the same view as the exporter: only one of them would open.
            .fileImporter(isPresented: $isImporting, allowedContentTypes: [.senseiBackup]) {
                finishImport($0)
            }
        }
        // A swipe would lose a key being typed.
        .interactiveDismissDisabled(!path.isEmpty)
        .fileExporter(
            isPresented: $isExporting, document: document, contentTypes: [.senseiBackup],
            defaultFilename: backupFileName(
                appName: appName, on: prepared?.createdAt ?? .now, calendar: .current),
            onCompletion: { finishExport($0) }, onCancellation: { forgetExport() })
    }

    @ViewBuilder
    private func page(_ step: Step) -> some View {
        switch step.content {
        case .newKey(let key):
            RecoveryKeyView(
                key: key, isBusy: activity != nil || isExporting,
                confirm: {
                    DeviceKey.current.confirm()
                    export(with: key)
                }, cancel: { path = [] })
        case .key(let key):
            RecoveryKeyView(key: key, isBusy: false, confirm: nil, cancel: { path = [] })
        case .fileKey(let envelope):
            RecoveryKeyEntryView(open: { await open(envelope, with: $0, from: step) }, cancel: { path = [] })
        case .check(let backup):
            RestoreCheckView(backup: backup, restore: { restore(backup) }, cancel: { path = [] })
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var noticeSection: some View {
        if let activity {
            Section { ProgressView(activity) }
        } else if let notice {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        if let title = notice.title { Text(title).fontWeight(.semibold) }
                        Text(notice.text)
                    }
                } icon: {
                    switch notice.kind {
                    case .success: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    case .warning: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    case .problem: Image(systemName: "xmark.octagon.fill").foregroundStyle(.red)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier(notice.kind == .problem ? "backup-problem" : "backup-success")
                .id(notice.id)
            }
        }
    }

    private var exportSection: some View {
        let hasData = !classes.isEmpty || !groups.isEmpty
        return Section {
            Text(lastBackupText)
                .accessibilityIdentifier("last-backup")
            action("Créer une sauvegarde", image: "square.and.arrow.up", id: "create-backup") { create() }
                .disabled(!hasData || activity != nil)
            action("Voir la clé de récupération", image: "key", id: "show-key") { showKey() }
                .disabled(activity != nil)
        } footer: {
            Text(
                hasData
                    ? "Un seul fichier chiffré garde les classes, les groupes, les séquences et le suivi. "
                        + "Sur un autre appareil, il s'ouvre avec la clé de récupération."
                    : "Il n'y a encore rien à sauvegarder.")
        }
    }

    private var importSection: some View {
        Section {
            action("Restaurer", image: "arrow.counterclockwise", id: "restore-backup") { pickFile() }
                .disabled(activity != nil)
        } footer: {
            Text("Choisis un fichier de sauvegarde. L'appli le contrôle avant de remplacer les données.")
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
        guard let lastBackup, let date = LastBackup.date(lastBackup) else { return noBackupText }
        return backupCopyText(date, isVerified: lastVerified == lastBackup, calendar: .current)
    }

    // MARK: Backup

    /// The key is shown first, until the teacher has shown that they noted it.
    private func create() {
        notice = nil
        do {
            let key = try DeviceKey.current.readOrCreate()
            if DeviceKey.current.isConfirmed {
                export(with: key)
            } else {
                path = [Step(.newKey(key))]
            }
        } catch {
            fail(.keyUnavailable, error)
        }
    }

    private func showKey() {
        notice = nil
        do {
            if let key = try DeviceKey.current.read() {
                path = [Step(.key(key))]
            } else {
                notice = Notice(
                    kind: .warning,
                    text: "Cet appareil n'a pas encore de clé. Ta première sauvegarde la créera.")
            }
        } catch {
            fail(.keyUnavailable, error)
        }
    }

    private func export(with key: RecoveryKey) {
        let service = BackupService(context: context)
        activity = "Création du fichier…"
        Task {
            do {
                let new = try await prepareBackup(service.content(), createdAt: .now, key: key)
                activity = nil
                prepared = new
                #if DEBUG
                if let file = DemoBackupFile.current {
                    finishExport(file.write(new.file))
                    return
                }
                #endif
                document = BackupDocument(data: new.file)
                isExporting = true
            } catch {
                activity = nil
                path = []
                fail(.notWritten, error)
            }
        }
    }

    private func forgetExport() {
        prepared = nil
        document = nil
        path = []
    }

    /// Only a file really written counts as a backup. A cancelled one is not told.
    private func finishExport(_ result: Result<URL, any Error>) {
        let written = prepared
        forgetExport()
        switch result {
        case .success(let url):
            guard let written else { return }
            LastBackup.record(written.createdAt)
            verify(written, at: url)
        case .failure(let error):
            if isCancellation(error) { return }
            fail(BackupProblem(writing: error), error)
        }
    }

    /// Reads the written file again. Only then is the copy called verified.
    private func verify(_ written: PreparedBackup, at url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        activity = "Vérification du fichier…"
        Task {
            let isRight = await isVerified(written, writtenAt: url)
            if isScoped { url.stopAccessingSecurityScopedResource() }
            if isRight { LastBackup.record(written.createdAt, key: LastBackup.verifiedKey) }
            activity = nil
            notice =
                isRight
                ? Notice(kind: .success, text: "Sauvegarde enregistrée.")
                : Notice(
                    kind: .warning, title: "Sauvegarde enregistrée.",
                    text: "L'appli n'a pas pu relire le fichier pour le vérifier. Refais une sauvegarde.")
        }
    }

    // MARK: Restore

    private func pickFile() {
        notice = nil
        #if DEBUG
        if let file = DemoBackupFile.current {
            finishImport(file.pick())
            return
        }
        #endif
        isImporting = true
    }

    /// Reads the file, then opens it with the key of the device, or asks for its own.
    private func finishImport(_ result: Result<URL, any Error>) {
        let url: URL
        do {
            url = try result.get()
        } catch {
            if !isCancellation(error) { fail(.unreadable, error) }
            return
        }
        // The access to a file outside the app is asked for here, and given back
        // once the file is read.
        let isScoped = url.startAccessingSecurityScopedResource()
        activity = "Lecture du fichier…"
        Task {
            defer { activity = nil }
            do {
                let read: ReadBackup
                do {
                    defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
                    read = try await readBackup(at: url)
                }
                switch read {
                case .plain(let file):
                    try await check(file, typedKey: nil, from: nil)
                case .encrypted(let envelope):
                    guard let key = try deviceKey() else {
                        path = [Step(.fileKey(envelope))]
                        return
                    }
                    do {
                        try await check(openBackup(envelope, with: key), typedKey: nil, from: nil)
                    } catch BackupCipherError.wrongKey {
                        path = [Step(.fileKey(envelope))]
                    }
                }
            } catch is KeyUnavailable {
                // Already told.
            } catch {
                fail(BackupProblem(reading: error), error)
            }
        }
    }

    private struct KeyUnavailable: Error {}

    /// A key that cannot be read is told as such: it does not mean there is none.
    private func deviceKey() throws -> RecoveryKey? {
        do {
            return try DeviceKey.current.read()
        } catch {
            fail(.keyUnavailable, error)
            throw KeyUnavailable()
        }
    }

    /// False when this is not the key of the file.
    private func open(_ envelope: BackupEnvelope, with key: RecoveryKey, from step: Step) async -> Bool {
        do {
            try await check(openBackup(envelope, with: key), typedKey: key, from: step)
        } catch BackupCipherError.wrongKey {
            return false
        } catch {
            guard path.last == step else { return true }
            path = []
            fail(BackupProblem(reading: error), error)
        }
        return true
    }

    /// Tries the restore elsewhere, then shows what it would replace. Nothing is
    /// shown when the page that asked was left meanwhile.
    private func check(_ file: BackupFileContent, typedKey: RecoveryKey?, from step: Step?) async throws {
        try await rehearseRestore(file)
        guard path.last == step else { return }
        let device = try BackupService(context: context).counts()
        path.append(Step(.check(CheckedBackup(file: file, device: device, typedKey: typedKey))))
    }

    private func restore(_ backup: CheckedBackup) {
        // Also forgets the content of the file, whatever happens next.
        path = []
        do {
            try BackupService(context: context).restore(backup.file.content)
        } catch {
            fail(.notRestored, error)
            return
        }
        // The data is that of the file, and so is the date of the last backup.
        lastBackup = LastBackup.seconds(restoring: backup.file.createdAt, now: .now)
        notice = Notice(kind: .success, text: "Sauvegarde restaurée.")
        if let key = backup.typedKey {
            do {
                try DeviceKey.current.adopt(key)
            } catch {
                logFailure("Recovery key", error)
                notice = Notice(
                    kind: .warning, title: "Sauvegarde restaurée.",
                    text: "La clé du fichier n'a pas pu être gardée sur cet appareil. Conserve-la bien.")
            }
        }
        onRestore()
    }

    // MARK: Errors

    private func isCancellation(_ error: any Error) -> Bool {
        (error as? CocoaError)?.code == .userCancelled
    }

    private func fail(_ problem: BackupProblem, _ error: any Error) {
        logFailure("Backup", error)
        notice = Notice(kind: .problem, title: problem.title, text: problem.message)
    }
}
