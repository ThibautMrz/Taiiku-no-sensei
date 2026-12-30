import SenseiCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct LibraryNotice: Identifiable {
    let id = UUID()
    let message: String

    init(_ message: String) { self.message = message }
    init(_ error: Error) {
        if let failure = error as? LibraryFailure {
            message = failure.errorDescription ?? "L'enregistrement a échoué. Réessaie."
        } else {
            // Log only domain and code; a system error may contain a private path.
            logFailure("Library", error)
            message = Self.isOutOfSpace(error as NSError)
                ? "Il n'y a plus assez de place. Libère de l'espace ou choisis un autre dossier, puis réessaie."
                : "L'enregistrement a échoué. Réessaie."
        }
    }

    private static func isOutOfSpace(_ error: NSError, depth: Int = 0) -> Bool {
        guard depth < 8 else { return false }
        switch (error.domain, error.code) {
        case (NSCocoaErrorDomain, NSFileWriteOutOfSpaceError), (NSPOSIXErrorDomain, Int(ENOSPC)): return true
        default:
            guard let underlying = error.userInfo[NSUnderlyingErrorKey] as? NSError else { return false }
            return isOutOfSpace(underlying, depth: depth + 1)
        }
    }
}

extension View {
    func libraryNotice(_ notice: Binding<LibraryNotice?>) -> some View {
        alert(item: notice) { notice in
            Alert(title: Text("Bibliothèque"), message: Text(notice.message), dismissButton: .default(Text("OK")))
        }
    }
}

enum LibraryPickerTypes {
    static var files: [UTType] {
        [.pdf, .movie, .video] + ["doc", "docx"].compactMap { UTType(filenameExtension: $0) }
    }
}

/// Main library, to be inserted into More by Claude.
struct LibraryView: View {
    @Query private var items: [LibraryItem]
    @State private var search = ""
    @State private var activity = ""
    @State private var adding = false
    @State private var transferring = false
    @State private var resourceRevision = UUID()

    private var all: [LibraryItem] { items.filter { !$0.isGone } }
    private var activities: [String] {
        Set(all.map(\.activity).filter { !$0.isEmpty }).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
    private var shown: [LibraryItem] {
        all.filter {
            (activity.isEmpty || $0.activity == activity) &&
            (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) || $0.activity.localizedCaseInsensitiveContains(search))
        }.sorted {
            let comparison = $0.title.localizedStandardCompare($1.title)
            return comparison == .orderedSame ? $0.id.uuidString < $1.id.uuidString : comparison == .orderedAscending
        }
    }

    var body: some View {
        List {
            Section {
                Picker("Activité", selection: $activity) {
                    Text("Toutes").tag("")
                    ForEach(activities, id: \.self) { Text($0).tag($0) }
                }
                Button { adding = true } label: {
                    Label("Ajouter une ressource", systemImage: "plus").frame(minHeight: 44)
                }
                .accessibilityIdentifier("library-add")
                Button { transferring = true } label: {
                    Label("Import et export des fichiers", systemImage: "folder").frame(minHeight: 44)
                }
            }
            Section("Ressources") {
                if shown.filter({ !$0.isArchived }).isEmpty {
                    Text("Aucune ressource active. Ajoute un document, une vidéo ou un lien.")
                        .foregroundStyle(.secondary)
                }
                ForEach(shown.filter { !$0.isArchived }) { item in
                    NavigationLink { LibraryItemDetail(item: item) } label: { LibraryRow(item: item, revision: resourceRevision) }
                }
            }
            if shown.contains(where: \.isArchived) {
                Section("Archivées") {
                    ForEach(shown.filter(\.isArchived)) { item in
                        NavigationLink { LibraryItemDetail(item: item) } label: { LibraryRow(item: item, revision: resourceRevision) }
                    }
                }
            }
        }
        .navigationTitle("Bibliothèque")
        .searchable(text: $search, prompt: "Titre ou activité")
        .sheet(isPresented: $adding) { LibraryItemEditor(item: nil) }
        .sheet(isPresented: $transferring, onDismiss: { resourceRevision = UUID() }) { LibraryTransferView() }
    }
}

struct LibraryRow: View {
    let item: LibraryItem
    var revision: UUID? = nil
    @State private var available: Bool?

    private struct ResourceCheck: Hashable {
        let resource: LibraryResource?
        let revision: UUID?
    }

    var body: some View {
        if !item.isGone {
            VStack(alignment: .leading, spacing: 4) {
                Label(item.title, systemImage: item.kind.librarySymbol)
                    .font(.headline)
                Text([item.activity, item.kind.libraryLabel].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
                if item.kind == .link {
                    Label("Demande le réseau", systemImage: "wifi")
                        .font(.caption).foregroundStyle(.secondary)
                } else if available == false {
                    Label("Fichier à remettre", systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(Theme.forgottenKit.text.color)
                }
            }
            .frame(minHeight: 44, alignment: .leading)
            .task(id: ResourceCheck(resource: item.libraryResource, revision: revision)) {
                if let resource = item.libraryResource {
                    available = await LibraryFiles.current.isAvailable(resource)
                } else if !item.isGone && item.kind != .link {
                    available = false
                }
            }
        }
    }
}

struct LibraryItemEditor: View {
    let item: LibraryItem?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var activity: String
    @State private var address: String
    @State private var linkMode: Bool
    @State private var picked: LibraryStoredFile?
    @State private var showPicker = false
    @State private var busy = false
    @State private var work: Task<Void, Never>?
    @State private var notice: LibraryNotice?

    init(item: LibraryItem?) {
        self.item = item
        let live = item.flatMap { $0.isGone ? nil : $0 }
        _title = State(initialValue: live?.title ?? "")
        _activity = State(initialValue: live?.activity ?? "")
        _address = State(initialValue: live?.link ?? "")
        _linkMode = State(initialValue: live?.kind == .link)
    }

    var body: some View {
        NavigationStack {
            if item?.isGone == true {
                ContentUnavailableView("Ressource indisponible", systemImage: "doc")
            } else {
                Form {
                    Section("Identification") {
                        TextField("Titre", text: $title)
                        TextField("Activité (APSA)", text: $activity)
                    }
                    Section("Type") {
                        if item == nil {
                            Picker("Type de ressource", selection: $linkMode) {
                                Text("Fichier local").tag(false)
                                Text("Lien internet").tag(true)
                            }
                            .pickerStyle(.segmented)
                            .disabled(busy)
                        }
                        if linkMode {
                            TextField("https://…", text: $address)
                                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                            Text("Demande le réseau. Aucun téléchargement automatique.")
                                .foregroundStyle(.secondary)
                        } else if item == nil {
                            Button { showPicker = true } label: {
                                Label(picked == nil ? "Choisir un fichier" : "Changer de fichier", systemImage: "folder")
                                    .frame(minHeight: 44)
                            }
                            .disabled(busy)
                            if let picked {
                                Text(picked.name)
                                Text(ByteCountFormatter.string(fromByteCount: Int64(picked.byteCount), countStyle: .file))
                                    .foregroundStyle(.secondary)
                            }
                            Text("Word, PDF, vidéo. Jusqu'à 500 Mo. Disponible hors ligne après import.")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else if let item {
                            LabeledContent("Fichier", value: item.fileName)
                        }
                    }
                    if busy { ProgressView("Copie et vérification…") }
                }
                .disabled(busy)
                .navigationTitle(item == nil ? "Nouvelle ressource" : "Modifier la fiche")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Annuler") { work?.cancel(); dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Enregistrer", action: save)
                            .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                                      busy || (item == nil && !linkMode && picked == nil))
                    }
                }
                .fileImporter(isPresented: $showPicker, allowedContentTypes: LibraryPickerTypes.files, onCompletion: pick)
                .libraryNotice($notice)
            }
        }
        .onDisappear { work?.cancel() }
        .interactiveDismissDisabled(busy)
    }

    private func pick(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            busy = true
            work = Task {
                defer { busy = false }
                do {
                    let file = try await LibraryFiles.current.ingest(url)
                    try Task.checkCancellation()
                    picked = file
                    if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        title = url.deletingPathExtension().lastPathComponent
                    }
                } catch is CancellationError {
                    // Nothing was saved to SwiftData.
                } catch { notice = LibraryNotice(error) }
            }
        } catch { notice = LibraryNotice(error) }
    }

    private func save() {
        let store = SenseiStore(context: context)
        do {
            if let item {
                try store.updateLibraryItem(item, title: title, activity: activity, address: linkMode ? address : nil)
            } else if linkMode {
                try store.addLibraryLink(title: title, activity: activity, address: address)
            } else if let picked {
                try store.addLibraryFile(picked, title: title, activity: activity)
            }
            dismiss()
        } catch { notice = LibraryNotice(error) }
    }
}

private enum LibraryFileAction: Equatable {
    case relink, replace
}

struct LibraryItemDetail: View {
    let item: LibraryItem

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var confirmLink = false
    @State private var picker = false
    @State private var action: LibraryFileAction = .relink
    @State private var available: Bool?
    @State private var preview: LibraryPresentation?
    @State private var presentationURL: URL?
    @State private var busy = false
    @State private var work: Task<Void, Never>?
    @State private var notice: LibraryNotice?

    var body: some View {
        if item.isGone {
            ContentUnavailableView("Ressource indisponible", systemImage: "doc")
        } else {
            List {
                Section("Fiche") {
                    LabeledContent("Activité", value: item.activity.isEmpty ? "Non précisée" : item.activity)
                    LabeledContent("Type", value: item.kind.libraryLabel)
                    LabeledContent("Liens de séance ou de séquence",
                                   value: "\((item.uses ?? []).filter { !$0.isGone }.count)")
                    if item.isArchived {
                        Label("Archivée", systemImage: "archivebox")
                    }
                    Button("Modifier la fiche") { editing = true }.frame(minHeight: 44)
                }
                Section("Document") {
                    if item.kind == .link {
                        Text(item.link).textSelection(.enabled)
                        Label("Demande le réseau", systemImage: "wifi")
                            .foregroundStyle(.secondary)
                        Button { confirmLink = true } label: {
                            Label("Ouvrir le lien", systemImage: "safari").frame(minHeight: 44)
                        }
                        .disabled(!isWebAddress(item.link))
                    } else {
                        Text(item.fileName)
                        Text(ByteCountFormatter.string(fromByteCount: Int64(item.byteCount), countStyle: .file))
                            .foregroundStyle(.secondary)
                        if available == true {
                            Label("Disponible hors ligne", systemImage: "checkmark.circle")
                            Button { present() } label: {
                                Label("Consulter ou partager", systemImage: "doc").frame(minHeight: 44)
                            }
                            Button { action = .replace; picker = true } label: {
                                Label("Importer une version modifiée", systemImage: "arrow.triangle.2.circlepath")
                                    .frame(minHeight: 44)
                            }
                        } else if available == false {
                            Label("Fichier à remettre", systemImage: "exclamationmark.triangle")
                                .foregroundStyle(Theme.forgottenKit.text.color)
                        } else {
                            ProgressView("Vérification…")
                        }
                        Button { action = .relink; picker = true } label: {
                            Label("Remettre le fichier d'origine", systemImage: "arrow.down.doc").frame(minHeight: 44)
                        }
                        Text("Pour modifier un Word avec une autre application, partage la copie puis importe la version modifiée.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    if busy { ProgressView("Copie et vérification…") }
                }
                Section {
                    Button(item.isArchived ? "Réactiver" : "Archiver") { archive() }.frame(minHeight: 44)
                    Button("Supprimer la fiche", role: .destructive) { confirmDelete = true }.frame(minHeight: 44)
                }
            }
            .disabled(busy)
            .navigationTitle(item.title)
            .sheet(isPresented: $editing) { LibraryItemEditor(item: item) }
            .sheet(item: $preview, onDismiss: finishPreview) { presentation in LibraryPreviewSheet(presentation: presentation) }
            .fileImporter(isPresented: $picker, allowedContentTypes: action == .relink ? [.data] : LibraryPickerTypes.files,
                          onCompletion: selectedFile)
            .confirmationDialog("Supprimer cette fiche et ses liens ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) { delete() }
            } message: {
                Text("Les autres fiches restent intactes. Les fichiers sans fiche sont libérés au prochain lancement.")
            }
            .confirmationDialog("Ce lien demande le réseau.", isPresented: $confirmLink, titleVisibility: .visible) {
                Button("Ouvrir dans le navigateur") {
                    guard !item.isGone, isWebAddress(item.link), let url = URL(string: item.link) else { return }
                    openURL(url)
                }
            }
            .libraryNotice($notice)
            .task(id: item.libraryResource) { await refresh() }
            .onDisappear {
                work?.cancel()
                if item.isGone { finishPreview() }
            }
        }
    }

    private func refresh() async {
        guard !item.isGone, item.kind != .link else { return }
        guard let resource = item.libraryResource else { available = false; return }
        available = await LibraryFiles.current.isAvailable(resource)
    }

    private func selectedFile(_ result: Result<URL, Error>) {
        do {
            let source = try result.get()
            guard !item.isGone, let resource = item.libraryResource else { throw LibraryFailure.unavailable }
            let chosenAction = action
            let kind = item.kind
            busy = true
            work = Task {
                defer { busy = false }
                do {
                    if chosenAction == .relink {
                        try await LibraryFiles.current.relink(source, expecting: resource)
                    } else {
                        guard LibraryKind.fileKind(for: source) == kind else { throw LibraryFailure.unsupportedFile }
                        let file = try await LibraryFiles.current.ingest(source)
                        try Task.checkCancellation()
                        guard !item.isGone, item.libraryResource == resource else { throw LibraryFailure.unavailable }
                        try SenseiStore(context: context).replaceLibraryFile(item, with: file)
                    }
                    try Task.checkCancellation()
                    await refresh()
                } catch is CancellationError {
                } catch { notice = LibraryNotice(error) }
            }
        } catch { notice = LibraryNotice(error) }
    }

    private func present() {
        guard !item.isGone, let resource = item.libraryResource else { return }
        let name = item.fileName
        let kind = item.kind
        busy = true
        work = Task {
            defer { busy = false }
            let disk = LibraryFiles.current
            var temporary: URL?
            do {
                let url = try await disk.presentationCopy(resource, fileName: name, kind: kind)
                temporary = url
                try Task.checkCancellation()
                guard !item.isGone, item.libraryResource == resource else { throw LibraryFailure.unavailable }
                presentationURL = url
                preview = LibraryPresentation(url: url)
                temporary = nil // The sheet now owns this copy.
            } catch is CancellationError {
            } catch {
                available = false
                notice = LibraryNotice(error)
            }
            if let temporary { await disk.removePresentation(temporary) }
        }
    }

    private func finishPreview() {
        guard let url = presentationURL else { return }
        presentationURL = nil
        let disk = LibraryFiles.current
        Task { await disk.removePresentation(url) }
    }

    private func archive() {
        guard !item.isGone else { return }
        do { try SenseiStore(context: context).archiveLibraryItem(item, archived: !item.isArchived) }
        catch { notice = LibraryNotice(error) }
    }

    private func delete() {
        do {
            try SenseiStore(context: context).deleteLibraryItem(item)
            dismiss()
        } catch { notice = LibraryNotice(error) }
    }
}
