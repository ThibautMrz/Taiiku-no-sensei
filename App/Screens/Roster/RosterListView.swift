import SwiftData
import SwiftUI

/// The students of a class or group without a sequence. With one, the
/// attendance board takes this place.
struct RosterListView: View {
    let owner: SequenceOwner
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    // A query, so that the list follows the students added to a class.
    @Query private var allStudents: [Student]
    @State private var saveFailed = false

    init(owner: SequenceOwner, open: @escaping (RosterSheet) -> Void) {
        self.owner = owner
        self.open = open
    }

    private var students: [Student] {
        let members: [Student] =
            switch owner {
            case .schoolClass(let schoolClass):
                allStudents.filter { $0.schoolClass?.id == schoolClass.id }
            case .group(let group):
                group.students ?? []
            }
        return members.filter { !$0.isArchived }.sortedByName()
    }

    var body: some View {
        let listed = students
        Group {
            if listed.isEmpty {
                emptyView
            } else {
                List {
                    Section {
                        ForEach(listed) { row($0) }
                    } header: {
                        Text(summary(count: listed.count)).textCase(nil)
                            .foregroundStyle(Theme.quietText.color)
                    }
                }
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    @ViewBuilder
    private var emptyView: some View {
        switch owner {
        case .schoolClass(let schoolClass):
            ContentUnavailableView {
                Label("Aucun élève", systemImage: "person.3")
            } description: {
                Text("Ajoute une liste de noms ou les élèves un par un.")
                    .foregroundStyle(Theme.quietText.color)
            } actions: {
                Button("Ajouter une liste") { open(.importStudents(schoolClass)) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.filledButton.color)
                    .controlSize(.large)
                    .accessibilityIdentifier("paste-list")
                Button {
                    open(.addStudent(schoolClass))
                } label: {
                    Text("Ajouter un élève")
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                    .accessibilityIdentifier("add-student")
            }
        case .group(let group):
            ContentUnavailableView {
                Label("Aucun élève", systemImage: "person.3")
            } description: {
                Text("Choisis les élèves de ce groupe.").foregroundStyle(Theme.quietText.color)
            } actions: {
                Button("Choisir les élèves") { open(.editGroup(group)) }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.filledButton.color)
                    .controlSize(.large)
                    .accessibilityIdentifier("choose-members")
            }
        }
    }

    private func summary(count: Int) -> String {
        // Kept on one line: with large text the number would end a line alone.
        let students = studentCount(count).replacingOccurrences(of: " ", with: "\u{00A0}")
        return switch owner {
        case .schoolClass(let schoolClass):
            [schoolClass.level.label, schoolClass.track.label, schoolClass.schoolYear, students]
                .joined(separator: " · ")
        case .group(let group):
            [group.schoolYear, students].joined(separator: " · ")
        }
    }

    private func row(_ student: Student) -> some View {
        HStack {
            Button {
                open(.studentCard(student))
            } label: {
                Text(student.fullName)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            // Only the name takes these taps, not the whole row.
            .buttonStyle(.plain)
            .accessibilityHint("Ouvrir la fiche")
            .accessibilityIdentifier("student-\(student.fullName)")
            if case .group = owner {
                Text(student.schoolClass?.name ?? "")
                    .foregroundStyle(Theme.quietText.color)
            } else {
                actions(for: student)
            }
        }
        .frame(minHeight: 44)
    }

    private func actions(for student: Student) -> some View {
        Menu {
            Button("Renommer", systemImage: "pencil") { open(.renameStudent(student)) }
            Button("Archiver", systemImage: "archivebox") {
                attempt($saveFailed) {
                    try SenseiStore(context: context).setArchived(true, for: student)
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .imageScale(.large)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Actions pour \(student.fullName)")
        .accessibilityIdentifier("student-menu-\(student.fullName)")
    }
}
