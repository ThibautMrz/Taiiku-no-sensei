import SenseiCore
import SwiftData
import SwiftUI

/// What was archived, with a way back.
struct ArchivesView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var students: [Student]
    @State private var shownStudent: Student?
    @State private var saveFailed = false

    var body: some View {
        let archives = Archives(classes: classes, groups: groups, students: students)
        NavigationStack {
            Group {
                if archives.isEmpty {
                    ContentUnavailableView(
                        "Aucune archive", systemImage: "tray",
                        description: Text("Les classes, groupes et élèves archivés apparaissent ici.")
                            .foregroundStyle(Theme.quietText.color))
                } else {
                    List {
                        ArchivesSections(archives: archives, saveFailed: $saveFailed) { shownStudent = $0 }
                    }
                }
            }
            .navigationTitle("Archives")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .accessibilityIdentifier("close-archives")
                }
            }
        }
        .sheet(item: $shownStudent) { StudentCardView(student: $0) }
        .storeErrorAlert(isPresented: $saveFailed)
    }
}

/// The archived classes, groups and students, by name.
struct Archives {
    let classes: [SchoolClass]
    let groups: [StudentGroup]
    let students: [Student]
    /// Only for a search: not archived themselves, they come back with their class.
    let studentsOfClasses: [Student]

    var isEmpty: Bool {
        classes.isEmpty && groups.isEmpty && students.isEmpty && studentsOfClasses.isEmpty
    }

    /// With a `query`, only what it finds by a part of the name.
    init(classes: [SchoolClass], groups: [StudentGroup], students: [Student], query: String = "") {
        self.classes = classes
            .filter { !$0.isGone && $0.isArchived && nameMatches($0.name, query) }
            .sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
        self.groups = groups
            .filter { !$0.isGone && $0.isArchived && nameMatches($0.name, query) }
            .sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
        let found = students.filter { !$0.isGone && nameMatches($0.fullName, query) }
        self.students = found.filter(\.isArchived).sortedByName()
        studentsOfClasses =
            query.isEmpty
            ? [] : found.filter { !$0.isArchived && $0.schoolClass?.isArchived == true }.sortedByName()
    }
}

/// The lines of the archives, for the sheet and for the list of the classes.
struct ArchivesSections: View {
    let archives: Archives
    @Binding var saveFailed: Bool
    let openCard: (Student) -> Void

    @Environment(\.modelContext) private var context

    init(archives: Archives, saveFailed: Binding<Bool>, openCard: @escaping (Student) -> Void) {
        self.archives = archives
        _saveFailed = saveFailed
        self.openCard = openCard
    }

    var body: some View {
        if !archives.classes.isEmpty {
            Section {
                ForEach(archives.classes) { schoolClass in
                    row(schoolClass.name, detail: "\(schoolClass.level.label) · \(schoolClass.schoolYear)") {
                        try store.setArchived(false, for: schoolClass)
                    }
                }
            } header: {
                header("Classes")
            }
        }
        if !archives.groups.isEmpty {
            Section {
                ForEach(archives.groups) { group in
                    row(group.name, detail: group.schoolYear) {
                        try store.setArchived(false, for: group)
                    }
                }
            } header: {
                header("Groupes")
            }
        }
        if !archives.students.isEmpty || !archives.studentsOfClasses.isEmpty {
            Section {
                ForEach(archives.students) { student in
                    row(student.fullName, detail: className(of: student), open: { openCard(student) }) {
                        try store.setArchived(false, for: student)
                    }
                }
                ForEach(archives.studentsOfClasses) { student in
                    row(
                        student.fullName, detail: className(of: student), open: { openCard(student) },
                        restore: nil)
                }
            } header: {
                header("Élèves")
            }
        }
    }

    private var store: SenseiStore {
        SenseiStore(context: context)
    }

    private func className(of student: Student) -> String {
        guard let schoolClass = student.schoolClass else { return "" }
        return schoolClass.isArchived ? "\(schoolClass.name) (classe archivée)" : schoolClass.name
    }

    private func header(_ title: String) -> some View {
        Text(title).textCase(nil).foregroundStyle(Theme.quietText.color)
    }

    /// With `open`, a tap on the name opens the card.
    private func row(
        _ name: String, detail: String, open: (@MainActor () -> Void)? = nil,
        restore: (@MainActor () throws -> Void)?
    ) -> some View {
        HStack {
            if let open {
                Button(action: open) {
                    HStack {
                        texts(name, detail: detail)
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.quietText.color)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(name), \(detail)")
                .accessibilityHint("Ouvrir la fiche")
                .accessibilityIdentifier("archived-\(name)")
            } else {
                texts(name, detail: detail)
                Spacer()
            }
            if let restore {
                Button("Restaurer") {
                    attempt($saveFailed, restore)
                }
                .buttonStyle(.bordered)
                .tint(Theme.link.text.color)
                .controlSize(.large)
                .accessibilityIdentifier("restore-\(name)")
            }
        }
    }

    private func texts(_ name: String, detail: String) -> some View {
        VStack(alignment: .leading) {
            Text(name)
                .foregroundStyle(Color.primary)
            Text(detail)
                .font(.subheadline)
                .foregroundStyle(Theme.quietText.color)
        }
        .multilineTextAlignment(.leading)
    }
}
