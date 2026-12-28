import SenseiCore
import SwiftData
import SwiftUI

/// The sheets opened from the home screen.
enum RosterSheet: Identifiable {
    case newClass
    case editClass(SchoolClass)
    case newGroup
    case editGroup(StudentGroup)
    case addStudent(SchoolClass)
    case renameStudent(Student)
    case studentCard(Student)
    case importStudents(SchoolClass)
    case archives
    case backup
    case lock

    var id: String {
        switch self {
        case .newClass: "newClass"
        case .editClass(let schoolClass): "editClass-\(schoolClass.id)"
        case .newGroup: "newGroup"
        case .editGroup(let group): "editGroup-\(group.id)"
        case .addStudent(let schoolClass): "addStudent-\(schoolClass.id)"
        case .renameStudent(let student): "renameStudent-\(student.id)"
        case .studentCard(let student): "studentCard-\(student.id)"
        case .importStudents(let schoolClass): "importStudents-\(schoolClass.id)"
        case .archives: "archives"
        case .backup: "backup"
        case .lock: "lock"
        }
    }
}

/// Home screen: one tab per class, then one per group, above the selected one.
struct ClassTabsView: View {
    @Environment(\.modelContext) private var context
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]

    @State private var selection = AppSelection(section: .classes)
    @State private var sheet: RosterSheet?
    @State private var deletion: Deletion?
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false
    /// What a second tap on "Absent" gives back. Kept here, above the boards:
    /// they are made again each time another class or sequence is shown.
    @State private var markMemory = MarkMemory()
    /// Changes when a backup is restored. The restored objects have the ids of
    /// those before: without it, the screens would keep what they held of them.
    @State private var restoreCount = 0

    /// What makes the screen under the tabs a new one.
    private struct ContentID: Hashable {
        let ownerID: UUID
        let restoreCount: Int
    }

    /// The name is copied, as the model cannot be read once deleted.
    private struct Deletion {
        let owner: SequenceOwner
        let name: String
    }

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    private var tabs: [SequenceOwner] {
        classes.filter { !$0.isGone && !$0.isArchived }.map(SequenceOwner.schoolClass).sortedByName()
            + groups.filter { !$0.isGone && !$0.isArchived }.map(SequenceOwner.group).sortedByName()
    }

    private var selected: SequenceOwner? {
        tabs.first { $0.id == selection.ownerID } ?? tabs.first
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(selected?.name ?? "")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) { addMenu }
                    ToolbarItem(placement: .topBarTrailing) { moreMenu }
                }
        }
        // The class or group shown is always remembered. Otherwise a new name or a
        // restored class could put another one first, and on screen.
        .onChange(of: tabs.map(\.id), initial: true) { _, ids in
            // Without any tab the choice is kept: a restore can pass through this state.
            if let first = ids.first, !ids.contains(where: { $0 == selection.ownerID }) {
                selection.selectOwner(first)
            }
        }
        .sheet(item: $sheet) { sheetContent($0) }
        // An alert, not a confirmation dialog: on iPad the latter has no cancel button.
        .alert(deletionQuestion, isPresented: $isConfirmingDeletion, presenting: deletion) { deletion in
            Button("Archiver plutôt") { archive(deletion.owner, fromAlert: true) }
            Button("Supprimer", role: .destructive) { delete(deletion.owner) }
            Button("Annuler", role: .cancel) {}
        } message: { deletion in
            Text(deletion.name)
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    @ViewBuilder
    private var content: some View {
        if let selected {
            VStack(spacing: 0) {
                tabBar
                Divider()
                ClassContentView(owner: selected, selection: selection, markMemory: $markMemory) { sheet = $0 }
                    .id(ContentID(ownerID: selected.id, restoreCount: restoreCount))
            }
        } else {
            ContentUnavailableView {
                Label(appName, systemImage: "figure.run")
            } description: {
                Text(
                    classes.isEmpty
                        ? "Crée ta première classe pour commencer."
                        : "Tes classes sont dans les archives.")
            } actions: {
                Button("Créer une classe") { sheet = .newClass }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("create-first-class")
            }
        }
    }

    private var tabBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(tabs, id: \.id) { tab in
                        tabButton(tab).id(tab.id)
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
            }
            .onChange(of: selected?.id) { _, id in
                if let id { proxy.scrollTo(id) }
            }
        }
    }

    @ViewBuilder
    private func tabButton(_ tab: SequenceOwner) -> some View {
        let isSelected = tab.id == selected?.id
        let button = Button {
            selection.selectOwner(tab.id)
        } label: {
            HStack(spacing: 6) {
                if case .group = tab {
                    Image(systemName: "person.2").accessibilityHidden(true)
                }
                Text(tab.name)
            }
            .frame(minHeight: 44)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab-\(tab.name)")

        if isSelected {
            button.buttonStyle(.borderedProminent)
        } else {
            button.buttonStyle(.bordered)
        }
    }

    private var addMenu: some View {
        Menu {
            if case .schoolClass(let schoolClass)? = selected {
                Section(schoolClass.name) {
                    Button("Ajouter un élève", systemImage: "person.badge.plus") {
                        sheet = .addStudent(schoolClass)
                    }
                    Button("Coller une liste", systemImage: "list.clipboard") {
                        sheet = .importStudents(schoolClass)
                    }
                }
            }
            Section {
                Button("Nouvelle classe", systemImage: "rectangle.stack.badge.plus") { sheet = .newClass }
                Button("Nouveau groupe", systemImage: "person.2.badge.plus") { sheet = .newGroup }
            }
        } label: {
            Label("Ajouter", systemImage: "plus")
        }
        .accessibilityIdentifier("add-menu")
    }

    private var moreMenu: some View {
        Menu {
            switch selected {
            case .schoolClass(let schoolClass)?:
                Section(schoolClass.name) {
                    Button("Modifier la classe", systemImage: "pencil") { sheet = .editClass(schoolClass) }
                    Button("Archiver la classe", systemImage: "archivebox") {
                        archive(.schoolClass(schoolClass))
                    }
                    Button("Supprimer la classe", systemImage: "trash", role: .destructive) {
                        confirmDeletion(of: .schoolClass(schoolClass))
                    }
                }
            case .group(let group)?:
                Section(group.name) {
                    Button("Modifier le groupe", systemImage: "pencil") { sheet = .editGroup(group) }
                    Button("Archiver le groupe", systemImage: "archivebox") { archive(.group(group)) }
                    Button("Supprimer le groupe", systemImage: "trash", role: .destructive) {
                        confirmDeletion(of: .group(group))
                    }
                }
            case nil:
                EmptyView()
            }
            Section {
                Button("Archives", systemImage: "tray.full") { sheet = .archives }
                Button("Sauvegarde", systemImage: "externaldrive") { sheet = .backup }
                Button("Verrouillage", systemImage: "lock") { sheet = .lock }
            }
        } label: {
            Label("Plus", systemImage: "ellipsis.circle")
        }
        .accessibilityIdentifier("more-menu")
    }

    @ViewBuilder
    private func sheetContent(_ sheet: RosterSheet) -> some View {
        switch sheet {
        case .newClass: ClassEditorView(schoolClass: nil) { selection.selectOwner($0) }
        case .editClass(let schoolClass): ClassEditorView(schoolClass: schoolClass)
        case .newGroup: GroupEditorView(group: nil) { selection.selectOwner($0) }
        case .editGroup(let group): GroupEditorView(group: group)
        case .addStudent(let schoolClass): StudentEditorView(mode: .add(schoolClass))
        case .renameStudent(let student): StudentEditorView(mode: .rename(student))
        case .studentCard(let student): StudentCardView(student: student)
        case .importStudents(let schoolClass): StudentImportView(schoolClass: schoolClass)
        case .archives: ArchivesView()
        case .backup: BackupView(onRestore: forgetReplacedData)
        case .lock: LockView()
        }
    }

    /// The class shown stays the same one when it is in the backup, by its id.
    private func forgetReplacedData() {
        markMemory = MarkMemory()
        deletion = nil
        selection.forgetChoices()
        restoreCount += 1
    }

    private var deletionQuestion: String {
        if case .group? = deletion?.owner {
            "Supprimer le groupe, ses séquences et son suivi ?"
        } else {
            "Supprimer la classe et toutes les données de ses élèves ?"
        }
    }

    private func confirmDeletion(of owner: SequenceOwner) {
        deletion = Deletion(owner: owner, name: owner.name)
        isConfirmingDeletion = true
    }

    private func archive(_ owner: SequenceOwner, fromAlert: Bool = false) {
        let store = SenseiStore(context: context)
        change(fromAlert: fromAlert) {
            switch owner {
            case .schoolClass(let schoolClass): try store.setArchived(true, for: schoolClass)
            case .group(let group): try store.setArchived(true, for: group)
            }
        }
    }

    /// Only offered by the deletion alert.
    private func delete(_ owner: SequenceOwner) {
        let store = SenseiStore(context: context)
        change(fromAlert: true) {
            switch owner {
            case .schoolClass(let schoolClass): try store.delete(schoolClass)
            case .group(let group): try store.delete(group)
            }
        }
    }

    /// Runs a change of the store at once. After a button of an alert, the error
    /// waits for that alert to close, or it would not show.
    private func change(fromAlert: Bool, _ work: @MainActor () throws -> Void) {
        if fromAlert {
            attemptFromAlert($saveFailed, work)
        } else {
            attempt($saveFailed, work)
        }
    }
}
