import SwiftData
import SwiftUI

/// Creates a group, or changes the one given. Members are ticked class by class.
struct GroupEditorView: View {
    private let group: StudentGroup?
    private let onCreate: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var students: [Student]
    @FocusState private var isNameFocused: Bool
    @State private var name: String
    @State private var schoolYear: String
    @State private var chosen: Set<UUID>
    @State private var saveFailed = false

    init(group: StudentGroup?, onCreate: @escaping (UUID) -> Void = { _ in }) {
        self.group = group
        self.onCreate = onCreate
        _name = State(initialValue: group?.name ?? "")
        _schoolYear = State(initialValue: group?.schoolYear ?? SchoolYearPicker.current)
        _chosen = State(
            initialValue: Set((group?.students ?? []).filter { !$0.isArchived }.map(\.id)))
    }

    private struct ClassSection: Identifiable {
        let schoolClass: SchoolClass
        let students: [Student]
        var id: UUID { schoolClass.id }
    }

    /// The classes with their active students. An archived class is listed only
    /// when the group already has some of them, so that they can be removed.
    private var sections: [ClassSection] {
        let members = Set((group?.students ?? []).map(\.id))
        let active = students.filter { !$0.isArchived }
        return classes.sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }.compactMap {
            schoolClass -> ClassSection? in
            let inClass = active.filter { $0.schoolClass?.id == schoolClass.id }.sortedByName()
            let isShown = !schoolClass.isArchived || inClass.contains { members.contains($0.id) }
            guard isShown, !inClass.isEmpty else { return nil }
            return ClassSection(schoolClass: schoolClass, students: inClass)
        }
    }

    var body: some View {
        let listed = sections
        let selection = listed.flatMap(\.students).filter { chosen.contains($0.id) }
        NavigationStack {
            Form {
                Section {
                    TextField("Nom du groupe", text: $name)
                        .focused($isNameFocused)
                        .submitLabel(.done)
                        .accessibilityIdentifier("group-name")
                    SchoolYearPicker(schoolYear: $schoolYear)
                } footer: {
                    Text(
                        listed.isEmpty
                            ? "Aucun élève. Ajoute d'abord des élèves à une classe."
                            : "\(studentCount(selection.count)) dans ce groupe"
                    )
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityIdentifier("member-count")
                }
                ForEach(listed) { section in
                    Section {
                        ForEach(section.students) { row($0) }
                    } header: {
                        Text(
                            section.schoolClass.isArchived
                                ? "\(section.schoolClass.name) (archivée)" : section.schoolClass.name
                        )
                        .textCase(nil)
                        .foregroundStyle(Theme.quietText.color)
                    }
                }
            }
            .navigationTitle(group == nil ? "Nouveau groupe" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") { save(members: selection) }
                        .disabled(name.trimmed.isEmpty)
                        .accessibilityIdentifier("save-group")
                }
            }
            .onAppear { isNameFocused = group == nil }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func row(_ student: Student) -> some View {
        let isChosen = chosen.contains(student.id)
        return Button {
            chosen.formSymmetricDifference([student.id])
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .imageScale(.large)
                Text(student.fullName)
                    .foregroundStyle(Color.primary)
                Spacer()
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("member-\(student.fullName)")
    }

    private func save(members: [Student]) {
        let store = SenseiStore(context: context)
        let saved = attempt($saveFailed) {
            if let group {
                try store.update(group, name: name, schoolYear: schoolYear, members: members)
            } else {
                let created = try store.createGroup(name: name, schoolYear: schoolYear, members: members)
                onCreate(created.id)
            }
        }
        if saved { dismiss() }
    }
}
