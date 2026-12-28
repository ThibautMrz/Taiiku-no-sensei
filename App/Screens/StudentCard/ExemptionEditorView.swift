import SenseiCore
import SwiftData
import SwiftUI

/// The first and last days of an exemption, new or existing. Nothing else: the
/// reason must never be written in the app.
struct ExemptionEditorView: View {
    enum Mode {
        case add(Student)
        case edit(id: UUID, range: DayRange)
    }

    private let mode: Mode
    private let onSave: @MainActor () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date
    @State private var end: Date
    @State private var isSaved = false
    @State private var saveFailed = false

    init(mode: Mode, onSave: @escaping @MainActor () -> Void) {
        self.mode = mode
        self.onSave = onSave
        let range: DayRange? =
            switch mode {
            case .add: proposedExemption(from: .now, calendar: .current)
            case .edit(_, let range): range
            }
        _start = State(initialValue: range?.start ?? .now)
        _end = State(initialValue: range?.end ?? .now)
    }

    private var title: String {
        switch mode {
        case .add: "Nouvelle dispense"
        case .edit: "Modifier la dispense"
        }
    }

    var body: some View {
        // Nil when the end is before the start.
        let range = wholeDays(from: start, to: end, calendar: .current)
        NavigationStack {
            Form {
                Section {
                    DatePicker("Du", selection: $start, displayedComponents: .date)
                        .accessibilityIdentifier("exemption-start")
                    DatePicker("au", selection: $end, displayedComponents: .date)
                        .accessibilityIdentifier("exemption-end")
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        if range == nil {
                            Text("La fin est avant le début.")
                                .foregroundStyle(.red)
                        }
                        Text("N'écris pas le motif médical.")
                            .accessibilityIdentifier("no-reason")
                    }
                    .font(.subheadline)
                }
                .frenchDates()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer") {
                        if let range { save(range) }
                    }
                    .disabled(range == nil)
                    .accessibilityIdentifier("save-exemption")
                }
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func save(_ range: DayRange) {
        // The sheet takes a moment to close: another tap has nothing left to do.
        guard !isSaved else { return }
        let store = SenseiStore(context: context)
        isSaved = attempt($saveFailed) {
            switch mode {
            case .add(let student):
                try store.addExemption(range, to: student)
            case .edit(let id, _):
                guard let exemption = try store.exemption(id) else { return }
                try store.updateExemption(exemption, to: range)
            }
        }
        if isSaved {
            onSave()
            dismiss()
        }
    }
}
