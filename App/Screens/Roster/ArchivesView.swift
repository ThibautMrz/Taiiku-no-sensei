import SwiftData
import SwiftUI

/// What was archived, with a way back.
struct ArchivesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var students: [Student]
    @State private var shownStudent: Student?
    @State private var saveFailed = false

    var body: some View {
        let oldClasses = classes.filter(\.isArchived).sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
        let oldGroups = groups.filter(\.isArchived).sorted { nameOrder($0.name, $0.id, $1.name, $1.id) }
        let oldStudents = students.filter(\.isArchived).sortedByName()
        NavigationStack {
            Group {
                if oldClasses.isEmpty && oldGroups.isEmpty && oldStudents.isEmpty {
                    ContentUnavailableView(
                        "Aucune archive", systemImage: "tray",
                        description: Text("Les classes, groupes et élèves archivés apparaissent ici."))
                } else {
                    List {
                        if !oldClasses.isEmpty {
                            Section("Classes") {
                                ForEach(oldClasses) { schoolClass in
                                    row(
                                        schoolClass.name,
                                        detail: "\(schoolClass.level.label) · \(schoolClass.schoolYear)"
                                    ) {
                                        try store.setArchived(false, for: schoolClass)
                                    }
                                }
                            }
                        }
                        if !oldGroups.isEmpty {
                            Section("Groupes") {
                                ForEach(oldGroups) { group in
                                    row(group.name, detail: group.schoolYear) {
                                        try store.setArchived(false, for: group)
                                    }
                                }
                            }
                        }
                        if !oldStudents.isEmpty {
                            Section("Élèves") {
                                ForEach(oldStudents) { student in
                                    row(
                                        student.fullName, detail: className(of: student),
                                        open: { shownStudent = student }
                                    ) {
                                        try store.setArchived(false, for: student)
                                    }
                                }
                            }
                        }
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

    private var store: SenseiStore {
        SenseiStore(context: context)
    }

    private func className(of student: Student) -> String {
        guard let schoolClass = student.schoolClass else { return "" }
        return schoolClass.isArchived ? "\(schoolClass.name) (classe archivée)" : schoolClass.name
    }

    /// With `open`, a tap on the name opens the card.
    private func row(
        _ name: String, detail: String, open: (@MainActor () -> Void)? = nil,
        restore: @escaping @MainActor () throws -> Void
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
            Button("Restaurer") {
                attempt($saveFailed, restore)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("restore-\(name)")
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
