import SenseiCore
import SwiftData
import SwiftUI

/// Fills a class from a pasted list, one student per line, with a preview.
struct StudentImportView: View {
    let schoolClass: SchoolClass

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var saveFailed = false

    init(schoolClass: SchoolClass) {
        self.schoolClass = schoolClass
    }

    var body: some View {
        let names = parseStudentNames(text)
        NavigationStack {
            Form {
                // Above the list, so that the keyboard does not hide it.
                Section {
                    Text(studentCount(names.count))
                        .accessibilityIdentifier("import-count")
                    if hasNamesake(names) {
                        Label {
                            Text("Deux élèves ont le même nom")
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                }
                Section {
                    TextEditor(text: $text)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.words)
                        .frame(minHeight: 130)
                        .accessibilityLabel("Liste des élèves")
                        .accessibilityIdentifier("import-text")
                } header: {
                    Text("Colle ou tape la liste, un élève par ligne").textCase(nil)
                }
                if !names.isEmpty {
                    Section {
                        ForEach(names.indices, id: \.self) { Text(names[$0]) }
                    } header: {
                        Text("Aperçu").textCase(nil)
                    }
                }
            }
            .navigationTitle("Coller une liste")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ajouter") { save(names) }
                        .disabled(names.isEmpty)
                        .accessibilityIdentifier("import-confirm")
                }
            }
        }
        // A swipe would lose the list typed or pasted.
        .interactiveDismissDisabled(!text.isEmpty)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    /// Whether one of these names appears twice, in the list or in the class.
    private func hasNamesake(_ names: [String]) -> Bool {
        let existing = (schoolClass.students ?? []).filter { !$0.isArchived }.map(\.fullName)
        return duplicateNames(existing + names).contains { duplicate in
            names.contains { !duplicateNames([duplicate, $0]).isEmpty }
        }
    }

    private func save(_ names: [String]) {
        let saved = attempt($saveFailed) {
            _ = try SenseiStore(context: context).addStudents(names, to: schoolClass)
        }
        if saved { dismiss() }
    }
}
