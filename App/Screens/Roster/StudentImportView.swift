import SenseiCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Fills a class from a pasted list or a CSV file, with a preview. Nothing is
/// written before the last button, and everything is saved at once.
struct StudentImportView: View {
    /// Nil when the class has to be chosen here.
    private let givenClass: SchoolClass?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allClasses: [SchoolClass]
    @State private var chosenClassID: UUID?
    @State private var source = Source.text
    @State private var text = ""
    @State private var file: ReadFile?
    @State private var problem: StudentFileProblem?
    @State private var isPicking = false
    @State private var isReading = false
    /// What was decided by hand for the names to check.
    @State private var choices: [ImportedName.ID: Bool] = [:]
    @State private var saveFailed = false

    private enum Source {
        case text
        case file
    }

    private struct ReadFile {
        let name: String
        var table: CSVTable
        var columns: CSVNameColumns
    }

    init(schoolClass: SchoolClass?) {
        givenClass = schoolClass
    }

    private var classes: [SchoolClass] {
        allClasses.filter { !$0.isGone && !$0.isArchived }
            .sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
    }

    /// The only class needs no choice.
    private var targetClass: SchoolClass? {
        if let givenClass { return givenClass }
        let listed = classes
        return listed.first { $0.id == chosenClassID } ?? (listed.count == 1 ? listed.first : nil)
    }

    private var names: [String] {
        switch source {
        case .text: parseStudentNames(text)
        case .file: file.map { studentNames(in: $0.table, columns: $0.columns) } ?? []
        }
    }

    var body: some View {
        let target = targetClass
        let known = target?.students ?? []
        let list = importedNames(
            names, inClass: known.filter { !$0.isArchived }.map(\.fullName),
            archived: known.filter(\.isArchived).map(\.fullName))
        let added = namesToAdd(list, choices: choices)
        NavigationStack {
            Form {
                sourceSection(target)
                // Above the text, so that the keyboard does not hide it.
                if source == .text || !list.isEmpty { countSection(list) }
                switch source {
                case .text: textSection
                case .file: fileSections(hasNames: !list.isEmpty)
                }
                checkSection(list.filter { $0.doubt != nil })
                previewSection(list)
            }
            // The keyboard leaves little room.
            .listSectionSpacing(.compact)
            .navigationTitle("Importer des élèves")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { addButton(added, to: target) }
            .fileImporter(isPresented: $isPicking, allowedContentTypes: Self.fileTypes) { read($0) }
        }
        // A swipe would lose the list typed or pasted.
        .interactiveDismissDisabled(!text.isEmpty || file != nil)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    // MARK: Class and source

    @ViewBuilder
    private func sourceSection(_ target: SchoolClass?) -> some View {
        if givenClass == nil {
            Section {
                Picker("Classe", selection: $chosenClassID) {
                    if target == nil { Text("Choisir").tag(UUID?.none) }
                    ForEach(classes) { Text($0.name).tag(UUID?.some($0.id)) }
                }
                .tint(Theme.link.text.color)
                .frame(minHeight: 44)
                .accessibilityIdentifier("import-class")
                // What is shown is also what is chosen.
                .onAppear { chosenClassID = target?.id }
                // What was decided for a student of one class says nothing of another.
                .onChange(of: chosenClassID) { choices = choices.filter { !$0.key.dependsOnClass } }
            }
        }
        Section {
            ChoiceButtons(
                [
                    Choice(value: Source.text, title: "Coller une liste", id: "import-from-text"),
                    Choice(value: Source.file, title: "Fichier CSV", id: "import-from-file"),
                ], selected: source
            ) { source = $0 }
            .listRowInsets(ChoiceButtons<Source>.rowInsets)
            .listRowBackground(Color.clear)
        } header: {
            if let givenClass { header(givenClass.name) }
        }
    }

    private func countSection(_ list: [ImportedName]) -> some View {
        Section {
            // Without the lines of a total.
            Text(studentCount(list.count { $0.doubt?.isUnlikely != true }))
                .accessibilityIdentifier("import-count")
            let doubts = list.compactMap(\.doubt)
            if !doubts.isEmpty {
                Label {
                    Text(
                        doubts.contains(where: \.isTwin)
                            ? "Deux élèves ont le même nom" : "Des noms sont à vérifier")
                } icon: {
                    warningSymbol
                }
            }
        }
    }

    // MARK: Text

    private var textSection: some View {
        Section {
            TextEditor(text: $text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.words)
                .frame(minHeight: 130)
                .accessibilityLabel("Liste des élèves")
                .accessibilityIdentifier("import-text")
        } header: {
            header("Colle ou tape la liste, un élève par ligne")
        }
    }

    // MARK: File

    /// A spreadsheet can be chosen too: it is told how to save it.
    private static let fileTypes: [UTType] = [
        .commaSeparatedText, .tabSeparatedText, .plainText, .spreadsheet,
    ]

    @ViewBuilder
    private func fileSections(hasNames: Bool) -> some View {
        Section {
            if isReading {
                ProgressView("Lecture du fichier…")
            } else if let problem {
                Label {
                    Text(problem.message).accessibilityIdentifier("import-problem")
                } icon: {
                    Image(systemName: "xmark.octagon.fill").foregroundStyle(Theme.absent.text.color)
                }
            } else if let file {
                Label {
                    Text(file.name)
                } icon: {
                    Image(systemName: "doc.text").foregroundStyle(Theme.link.text.color)
                }
            }
            Button {
                pickFile()
            } label: {
                Label(file == nil ? "Choisir un fichier" : "Choisir un autre fichier", systemImage: "folder")
                    .foregroundStyle(Theme.link.text.color)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .disabled(isReading)
            .accessibilityIdentifier("choose-file")
        } footer: {
            if file == nil {
                Text("Dans Pronote ou un tableur, enregistre la liste au format CSV, puis choisis ce fichier.")
                    .foregroundStyle(Theme.quietText.color)
            }
        }
        if let file {
            columnsSection(file, hasNames: hasNames)
        }
    }

    private func columnsSection(_ file: ReadFile, hasNames: Bool) -> some View {
        let titles = columnTitles(file.table)
        return Section {
            Toggle("La première ligne contient les titres", isOn: hasHeader)
                .accessibilityIdentifier("csv-header")
            columnPicker("Nom", column({ $0.lastName }, { $0.lastName = $1 }), titles, id: "csv-last-name")
            columnPicker("Prénom", column({ $0.firstName }, { $0.firstName = $1 }), titles, id: "csv-first-name")
            columnPicker("Nom complet", fullNameColumn, titles, id: "csv-full-name")
            if !hasNames {
                Label {
                    Text("Aucun nom trouvé. Choisis la colonne des noms.")
                        .accessibilityIdentifier("import-no-name")
                } icon: {
                    warningSymbol
                }
            }
        } header: {
            header("Colonnes")
        }
    }

    private func columnPicker(
        _ title: String, _ column: Binding<Int?>, _ titles: [String], id: String
    ) -> some View {
        Picker(title, selection: column) {
            Text("Aucune").tag(Int?.none)
            ForEach(titles.indices, id: \.self) { Text(titles[$0]).tag(Int?.some($0)) }
        }
        .tint(Theme.link.text.color)
        .frame(minHeight: 44)
        .accessibilityIdentifier(id)
    }

    private var hasHeader: Binding<Bool> {
        Binding(
            get: { file?.table.header != nil },
            set: { isOn in
                if let table = file?.table.withHeader(isOn) { file?.table = table }
            })
    }

    // The whole name is in one column or in two, never both.

    private func column(
        _ read: @escaping @MainActor (CSVNameColumns) -> Int?,
        _ write: @escaping @MainActor (inout CSVNameColumns, Int?) -> Void
    ) -> Binding<Int?> {
        Binding(
            get: { file.flatMap { read($0.columns) } },
            set: { index in
                guard var columns = file?.columns else { return }
                if index != nil { columns.fullName = nil }
                write(&columns, index)
                file?.columns = columns
            })
    }

    private var fullNameColumn: Binding<Int?> {
        Binding(
            get: { file?.columns.fullName },
            set: { index in
                file?.columns =
                    index == nil ? CSVNameColumns() : CSVNameColumns(fullName: index)
            })
    }

    private func pickFile() {
        #if DEBUG
        if let demo = DemoStudentFile.current {
            read(demo.pick())
            return
        }
        #endif
        isPicking = true
    }

    private func read(_ result: Result<URL, any Error>) {
        let url: URL
        do {
            url = try result.get()
        } catch {
            if (error as? CocoaError)?.code != .userCancelled { fail(error) }
            return
        }
        // The access to a file outside the app is asked for here, and given back
        // once the file is read.
        let isScoped = url.startAccessingSecurityScopedResource()
        problem = nil
        file = nil
        isReading = true
        Task {
            defer {
                if isScoped { url.stopAccessingSecurityScopedResource() }
                isReading = false
            }
            do {
                let table = try await readStudentFile(at: url)
                choices = [:]
                file = ReadFile(
                    name: url.lastPathComponent, table: table, columns: guessNameColumns(table))
            } catch {
                fail(error)
            }
        }
    }

    private func fail(_ error: any Error) {
        logFailure("Student file", error)
        let problem = StudentFileProblem(reading: error)
        self.problem = problem
        file = nil
        AccessibilityNotification.Announcement(problem.message).post()
    }

    // MARK: Names

    @ViewBuilder
    private func checkSection(_ doubts: [ImportedName]) -> some View {
        if !doubts.isEmpty {
            Section {
                ForEach(doubts) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).fontWeight(.semibold)
                            Text("N° \(item.number) · \(item.doubt?.text ?? "")")
                                .font(.subheadline)
                                .foregroundStyle(Theme.quietText.color)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("check-\(item.number)")
                        ChoiceButtons(
                            [
                                Choice(value: true, title: "Ajouter", id: "check-add-\(item.number)"),
                                Choice(value: false, title: "Ignorer", id: "check-skip-\(item.number)"),
                            ], selected: isAdded(item)
                        ) { choices[item.id] = $0 }
                        .frame(maxWidth: 360)
                    }
                    .padding(.vertical, 4)
                }
            } header: {
                header("À vérifier")
            } footer: {
                Text("Ajoute les homonymes. Ignore les lignes en trop et les élèves déjà dans la classe.")
                    .foregroundStyle(Theme.quietText.color)
            }
        }
    }

    @ViewBuilder
    private func previewSection(_ list: [ImportedName]) -> some View {
        if !list.isEmpty {
            Section {
                ForEach(list) { item in
                    previewLine(item, isKept: isAdded(item))
                }
            } header: {
                header("Aperçu")
            }
        }
    }

    /// Any name can be left out, even without a doubt.
    private func previewLine(_ item: ImportedName, isKept: Bool) -> some View {
        HStack {
            HStack {
                Text(item.name)
                    .foregroundStyle(isKept ? Color.primary : Theme.quietText.color)
                    .strikethrough(!isKept)
                Spacer(minLength: 8)
                if !isKept {
                    Text("Ignoré")
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("preview-\(item.number)")
            Button {
                choices[item.id] = !isKept
            } label: {
                Image(systemName: isKept ? "minus.circle" : "plus.circle")
                    .imageScale(.large)
                    .foregroundStyle(Theme.link.text.color)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(isKept ? "Ignorer" : "Ajouter") \(item.name)")
            .accessibilityIdentifier("preview-toggle-\(item.number)")
        }
    }

    private var warningSymbol: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .foregroundStyle(Theme.forgottenKit.text.color)
    }

    private func isAdded(_ item: ImportedName) -> Bool {
        choices[item.id] ?? item.isAddedByDefault
    }

    private func header(_ title: String) -> some View {
        Text(title).textCase(nil).foregroundStyle(Theme.quietText.color)
    }

    // MARK: Saving

    /// Always on screen, whatever the length of the list.
    private func addButton(_ names: [String], to target: SchoolClass?) -> some View {
        let isReady = target != nil && !names.isEmpty
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius)
        return Button {
            if let target { save(names, to: target) }
        } label: {
            Text(target == nil && !names.isEmpty ? "Choisis d'abord la classe" : addStudentsText(names.count))
                .fontWeight(.semibold)
                .foregroundStyle(isReady ? Color.white : Theme.quietText.color)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(isReady ? Theme.filledButton.color : Color(uiColor: .systemFill), in: shape)
                .contentShape(shape)
        }
        .buttonStyle(ReadableButtonStyle())
        .disabled(!isReady)
        .accessibilityIdentifier("import-confirm")
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func save(_ names: [String], to target: SchoolClass) {
        let saved = attempt($saveFailed) {
            _ = try SenseiStore(context: context).addStudents(names, to: target)
        }
        if saved { dismiss() }
    }
}

/// The styles of the system fade a disabled button: its text, which tells what is
/// missing, could no longer be read.
private struct ReadableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}
