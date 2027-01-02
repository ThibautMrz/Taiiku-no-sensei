import SenseiCore
import SwiftData
import SwiftUI

/// The sheets of the app. `RootView` shows them, one at a time, above every section.
enum RosterSheet: Identifiable {
    case newClass
    case editClass(SchoolClass)
    case newGroup
    case editGroup(StudentGroup)
    case addStudent(SchoolClass)
    case renameStudent(Student)
    case studentCard(Student)
    /// Without a class, it is chosen in the sheet.
    case importStudents(SchoolClass?)
    case newSequence(SequenceOwner)
    case editSequence(TeachingSequence)
    case copySequence(TeachingSequence)
    case newSession
    /// Its day, its hours and its place.
    case moveSession(ClassSession)
    case prepareSession(ClassSession)
    case sessionEquipment(ClassSession)
    case report(ClassSession)
    case assessment(TeachingSequence)
    case frameworks
    case library
    case sequenceDocuments(TeachingSequence)
    case sessionDocuments(ClassSession)
    case timetable
    case equipment
    case archives
    case backup
    case lock
    case reminders

    var id: String {
        switch self {
        case .newClass: "newClass"
        case .editClass(let schoolClass): "editClass-\(schoolClass.id)"
        case .newGroup: "newGroup"
        case .editGroup(let group): "editGroup-\(group.id)"
        case .addStudent(let schoolClass): "addStudent-\(schoolClass.id)"
        case .renameStudent(let student): "renameStudent-\(student.id)"
        case .studentCard(let student): "studentCard-\(student.id)"
        case .importStudents(let schoolClass): "importStudents-\(schoolClass?.id.uuidString ?? "")"
        case .newSequence(let owner): "newSequence-\(owner.id)"
        case .editSequence(let sequence): "editSequence-\(sequence.id)"
        case .copySequence(let sequence): "copySequence-\(sequence.id)"
        case .newSession: "newSession"
        case .moveSession(let session): "moveSession-\(session.id)"
        case .prepareSession(let session): "prepareSession-\(session.id)"
        case .sessionEquipment(let session): "sessionEquipment-\(session.id)"
        case .report(let session): "report-\(session.id)"
        case .assessment(let sequence): "assessment-\(sequence.id)"
        case .frameworks: "frameworks"
        case .library: "library"
        case .sequenceDocuments(let sequence): "sequenceDocuments-\(sequence.id)"
        case .sessionDocuments(let session): "sessionDocuments-\(session.id)"
        case .timetable: "timetable"
        case .equipment: "equipment"
        case .archives: "archives"
        case .backup: "backup"
        case .lock: "lock"
        case .reminders: "reminders"
        }
    }
}

/// The section "Classes": one tab per class, then one per group, above the
/// selected one.
struct ClassTabsView: View {
    let selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    /// Changes when a backup is restored. The restored objects have the ids of
    /// those before: without it, the screens would keep what they held of them.
    let restoreCount: Int
    @Binding var markMemory: MarkMemory
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]

    @State private var deletion: Deletion?
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false

    /// What makes the screen under the tabs a new one.
    private struct ContentID: Hashable {
        let ownerID: UUID
        let restoreCount: Int
    }

    /// The name is copied, as the model cannot be read once deleted.
    private struct Deletion {
        let owner: SequenceOwner
        /// The name, then how many students and sessions are lost.
        let message: String
    }

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    init(
        selection: AppSelection, today: Date, restoreCount: Int, markMemory: Binding<MarkMemory>,
        open: @escaping (RosterSheet) -> Void
    ) {
        self.selection = selection
        self.today = today
        self.restoreCount = restoreCount
        _markMemory = markMemory
        self.open = open
    }

    private var tabs: [SequenceOwner] {
        activeOwners(classes: classes, groups: groups)
    }

    private var selected: SequenceOwner? {
        tabs.first { $0.id == selection.ownerID } ?? tabs.first
    }

    var body: some View {
        VStack(spacing: 0) { content }
            .navigationTitle(selected?.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { addMenu }
                ToolbarItem(placement: .topBarTrailing) { moreMenu }
            }
            // The class or group shown is always remembered. Otherwise a new name or a
            // restored class could put another one first, and on screen.
            .onChange(of: tabs.map(\.id), initial: true) { _, ids in
                // Without any tab the choice is kept: a restore can pass through this state.
                if let first = ids.first, !ids.contains(where: { $0 == selection.ownerID }) {
                    selection.selectOwner(first)
                }
            }
            // The alert was about an object that the restore replaced.
            .onChange(of: restoreCount) { deletion = nil }
            // An alert, not a confirmation dialog: on iPad the latter has no cancel button.
            .alert(deletionQuestion, isPresented: $isConfirmingDeletion, presenting: deletion) { deletion in
                Button("Archiver plutôt") { archive(deletion.owner, fromAlert: true) }
                Button("Supprimer", role: .destructive) { delete(deletion.owner) }
                Button("Annuler", role: .cancel) {}
            } message: { deletion in
                Text(deletion.message)
            }
            .storeErrorAlert(isPresented: $saveFailed)
    }

    @ViewBuilder
    private var content: some View {
        if let selected {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    AllClassesButton { selection.showClassList() }
                    tabBar
                }
                Divider()
                ClassContentView(
                    owner: selected, selection: selection, today: today, markMemory: $markMemory,
                    open: open
                )
                    .id(ContentID(ownerID: selected.id, restoreCount: restoreCount))
            }
        } else {
            ContentUnavailableView {
                Label(appName, systemImage: "figure.run")
            } description: {
                Text(
                    classes.isEmpty
                        ? "Crée ta première classe pour commencer."
                        : "Tes classes sont dans les archives."
                )
                .foregroundStyle(Theme.quietText.color)
            } actions: {
                Button("Créer une classe") { open(.newClass) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.filledButton.color)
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
                .padding(.vertical, verticalSizeClass == .compact ? 0 : sizeClass == .compact ? 4 : 8)
            }
            // At first too: this view is made again each time the section opens.
            .onChange(of: selected?.id, initial: true) { _, id in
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
            // The style adds 7 points above and below. Lower on a phone, for the students.
            .frame(minHeight: sizeClass == .compact ? 32 : 44)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("tab-\(tab.name)")

        if isSelected {
            button.buttonStyle(.borderedProminent).tint(Theme.filledButton.color)
        } else {
            // The blue of the system is too light on this grey.
            button.buttonStyle(.bordered).tint(Theme.link.text.color)
        }
    }

    private var addMenu: some View {
        Menu {
            if case .schoolClass(let schoolClass)? = selected {
                Section(schoolClass.name) {
                    Button("Ajouter un élève", systemImage: "person.badge.plus") {
                        open(.addStudent(schoolClass))
                    }
                    Button("Ajouter une liste", systemImage: "list.clipboard") {
                        open(.importStudents(schoolClass))
                    }
                }
            }
            Section {
                Button("Nouvelle classe", systemImage: "rectangle.stack.badge.plus") { open(.newClass) }
                Button("Nouveau groupe", systemImage: "person.2.badge.plus") { open(.newGroup) }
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
                    Button("Modifier la classe", systemImage: "pencil") { open(.editClass(schoolClass)) }
                    Button("Archiver la classe", systemImage: "archivebox") {
                        archive(.schoolClass(schoolClass))
                    }
                    Button("Supprimer la classe", systemImage: "trash", role: .destructive) {
                        confirmDeletion(of: .schoolClass(schoolClass))
                    }
                }
            case .group(let group)?:
                Section(group.name) {
                    Button("Modifier le groupe", systemImage: "pencil") { open(.editGroup(group)) }
                    Button("Archiver le groupe", systemImage: "archivebox") { archive(.group(group)) }
                    Button("Supprimer le groupe", systemImage: "trash", role: .destructive) {
                        confirmDeletion(of: .group(group))
                    }
                }
            case nil:
                EmptyView()
            }
            Section {
                Button("Archives", systemImage: "tray.full") { open(.archives) }
                Button("Sauvegarde", systemImage: "externaldrive") { open(.backup) }
                Button("Verrouillage", systemImage: "lock") { open(.lock) }
            }
        } label: {
            Label("Plus", systemImage: "ellipsis.circle")
        }
        .accessibilityIdentifier("more-menu")
    }

    private var deletionQuestion: String {
        if case .group? = deletion?.owner {
            "Supprimer le groupe, ses séquences et son suivi ?"
        } else {
            "Supprimer la classe et toutes les données de ses élèves ?"
        }
    }

    private func confirmDeletion(of owner: SequenceOwner) {
        attempt($saveFailed) {
            let erased = try SenseiStore(context: context).erasedCounts(with: owner)
            let text = erasedText(students: erased.students, sessions: erased.sessions)
            let pages = erasedNotebookText(owner.sequences)
            deletion = Deletion(
                owner: owner, message: [owner.name, text, pages].compactMap { $0 }.joined(separator: "\n"))
            isConfirmingDeletion = true
        }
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
