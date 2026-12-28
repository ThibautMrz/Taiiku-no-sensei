import SenseiCore
import SwiftData
import SwiftUI

/// Creates a class, or changes the one given.
struct ClassEditorView: View {
    private let schoolClass: SchoolClass?
    private let onCreate: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isNameFocused: Bool
    @State private var name: String
    @State private var level: SchoolLevel
    @State private var track: SchoolTrack
    @State private var schoolYear: String
    @State private var saveFailed = false

    init(schoolClass: SchoolClass?, onCreate: @escaping (UUID) -> Void = { _ in }) {
        self.schoolClass = schoolClass
        self.onCreate = onCreate
        _name = State(initialValue: schoolClass?.name ?? "")
        _level = State(initialValue: schoolClass?.level ?? .seconde)
        _track = State(initialValue: schoolClass?.track ?? .gt)
        _schoolYear = State(initialValue: schoolClass?.schoolYear ?? SchoolYearPicker.current)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nom de la classe", text: $name)
                        .autocorrectionDisabled()
                        .focused($isNameFocused)
                        .accessibilityIdentifier("class-name")
                }
                Section {
                    Picker("Niveau", selection: $level) {
                        ForEach(SchoolLevel.allCases, id: \.self) { Text($0.label) }
                    }
                    Picker("Voie", selection: $track) {
                        ForEach(SchoolTrack.allCases, id: \.self) { Text($0.label) }
                    }
                    SchoolYearPicker(schoolYear: $schoolYear)
                }
            }
            .navigationTitle(schoolClass == nil ? "Nouvelle classe" : "Modifier la classe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                        .disabled(name.trimmed.isEmpty)
                        .accessibilityIdentifier("save-class")
                }
            }
            .onAppear { isNameFocused = schoolClass == nil }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func save() {
        let store = SenseiStore(context: context)
        let saved = attempt($saveFailed) {
            if let schoolClass {
                try store.update(
                    schoolClass, name: name, level: level, track: track, schoolYear: schoolYear)
            } else {
                let created = try store.createClass(
                    name: name, level: level, track: track, schoolYear: schoolYear)
                onCreate(created.id)
            }
        }
        if saved { dismiss() }
    }
}
