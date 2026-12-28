import SwiftData
import SwiftUI

/// What was archived, with a way back.
struct ArchivesView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var students: [Student]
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
                                    row(student.fullName, detail: className(of: student)) {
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
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var store: SenseiStore {
        SenseiStore(context: context)
    }

    private func className(of student: Student) -> String {
        guard let schoolClass = student.schoolClass else { return "" }
        return schoolClass.isArchived ? "\(schoolClass.name) (classe archivée)" : schoolClass.name
    }

    private func row(
        _ name: String, detail: String, restore: @escaping @MainActor () throws -> Void
    ) -> some View {
        HStack {
            VStack(alignment: .leading) {
                Text(name)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Restaurer") {
                attempt($saveFailed, restore)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .accessibilityIdentifier("restore-\(name)")
        }
    }
}
