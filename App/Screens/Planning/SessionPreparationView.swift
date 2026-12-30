import SenseiCore
import SwiftData
import SwiftUI

/// The objective, the phases and the notes of a session. Nothing changes before
/// "Enregistrer".
struct SessionPreparationView: View {
    private let session: ClassSession

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var objective: String
    @State private var notes: String
    @State private var phases: [PhaseDraft]
    @State private var refusal: String?
    @State private var saveFailed = false

    init(session: ClassSession) {
        self.session = session
        _objective = State(initialValue: session.objective)
        _notes = State(initialValue: session.notes)
        _phases = State(initialValue: session.phaseDrafts)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Ce que les élèves doivent réussir", text: $objective, axis: .vertical)
                        .accessibilityIdentifier("plan-objective-field")
                } header: {
                    SectionTitle("Objectif")
                }
                ForEach($phases) { $phase in
                    let number = (phases.firstIndex { $0.id == phase.id } ?? 0) + 1
                    Section {
                        TextField("Titre", text: $phase.title)
                            .submitLabel(.done)
                            .accessibilityIdentifier("phase-title-\(number)")
                        TextField("Exercice, organisation (facultatif)", text: $phase.details, axis: .vertical)
                            .accessibilityIdentifier("phase-details-\(number)")
                        Stepper(
                            phase.durationMinutes > 0 ? durationText(phase.durationMinutes) : "Durée à préciser",
                            value: $phase.durationMinutes, in: 0...240, step: 5
                        )
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("phase-duration-\(number)")
                        buttons(number)
                    } header: {
                        SectionTitle("Phase \(number)")
                    }
                }
                Section {
                    Button {
                        phases.append(PhaseDraft())
                    } label: {
                        Label("Ajouter une phase", systemImage: "plus")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("add-phase")
                } footer: {
                    if let gap = durationGapText(phases: phases.map(\.durationMinutes), lesson: session.time) {
                        Text(gap).foregroundStyle(Theme.quietText.color)
                    }
                }
                Section {
                    TextField("Notes (facultatif)", text: $notes, axis: .vertical)
                        .accessibilityIdentifier("plan-notes-field")
                } header: {
                    SectionTitle("Notes")
                }
            }
            .navigationTitle("Préparer la séance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Enregistrer", isDisabled: false, id: "save-plan", cancel: { dismiss() }, action: save)
            }
        }
        .interactiveDismissDisabled(hasChanges)
        .refusalAlert($refusal)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var hasChanges: Bool {
        !session.isGone
            && (objective != session.objective || notes != session.notes || phases != session.phaseDrafts)
    }

    /// Buttons, as they can be used without dragging.
    private func buttons(_ number: Int) -> some View {
        HStack(spacing: 12) {
            button("Monter la phase \(number)", "arrow.up", number > 1) { phases.swapAt(number - 1, number - 2) }
            button("Descendre la phase \(number)", "arrow.down", number < phases.count) {
                phases.swapAt(number - 1, number)
            }
            Spacer()
            button("Supprimer la phase \(number)", "trash", true) { phases.remove(at: number - 1) }
        }
        .buttonStyle(.borderless)
    }

    private func button(
        _ label: String, _ image: String, _ isEnabled: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: image).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }

    private func save() {
        // A phase left empty is not one.
        let kept = phases.filter { !$0.title.trimmed.isEmpty || !$0.details.trimmed.isEmpty || $0.durationMinutes > 0 }
        let saved = attemptSequenceChange(owner: session.sequence?.owner, refusal: $refusal, failed: $saveFailed) {
            try SenseiStore(context: context).prepare(session, objective: objective, notes: notes, phases: kept)
        }
        if saved { dismiss() }
    }
}
