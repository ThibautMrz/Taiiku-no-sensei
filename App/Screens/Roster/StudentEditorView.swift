import SwiftData
import SwiftUI

/// Adds one student to a class by hand, or renames a student.
struct StudentEditorView: View {
    enum Mode {
        case add(SchoolClass)
        case rename(Student)
    }

    private let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isNameFocused: Bool
    @State private var name: String
    @State private var saveFailed = false

    init(mode: Mode) {
        self.mode = mode
        if case .rename(let student) = mode {
            _name = State(initialValue: student.fullName)
        } else {
            _name = State(initialValue: "")
        }
    }

    private var title: String {
        switch mode {
        case .add: "Nouvel élève"
        case .rename: "Renommer l'élève"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Prénom et nom", text: $name)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.words)
                    .focused($isNameFocused)
                    .accessibilityIdentifier("student-name")
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                        .disabled(name.trimmed.isEmpty)
                        .accessibilityIdentifier("save-student")
                }
            }
            .onAppear { isNameFocused = true }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func save() {
        let store = SenseiStore(context: context)
        let saved = attempt($saveFailed) {
            switch mode {
            case .add(let schoolClass): _ = try store.addStudent(named: name, to: schoolClass)
            case .rename(let student): try store.rename(student, to: name)
            }
        }
        if saved { dismiss() }
    }
}
