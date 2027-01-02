import SenseiCore
import SwiftData
import SwiftUI

/// The dates of a sequence. Each change is saved at once.
struct SessionDatesView: View {
    let sequence: TeachingSequence

    @Environment(\.modelContext) private var context
    @State private var choice: Choice?
    @State private var deletion: Deletion?
    @State private var isConfirmingDeletion = false
    @State private var refusal: String?
    @State private var saveFailed = false

    private enum Choice: Identifiable {
        case add
        case change(ClassSession)

        var id: String {
            switch self {
            case .add: "add"
            case .change(let session): "change-\(session.id)"
            }
        }
    }

    /// The date is copied, as the model cannot be read once deleted.
    private struct Deletion {
        let session: ClassSession
        let day: String
    }

    var body: some View {
        let sessions = (sequence.sessions ?? []).inOrder()
        List {
            Section {
                ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                    row(session, number: index + 1, isOnlyOne: sessions.count == 1)
                }
            } footer: {
                Text("Les changements de dates sont enregistrés aussitôt.")
                    .foregroundStyle(Theme.quietText.color)
            }
            Section {
                Button {
                    choice = .add
                } label: {
                    Label("Ajouter une séance", systemImage: "plus")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("add-session")
            }
        }
        .navigationTitle("Dates des séances")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $choice) { choice in
            switch choice {
            case .add:
                SessionDateSheet(
                    sequence: sequence, session: nil,
                    date: SenseiStore(context: context).proposedSessionDate(for: sequence))
            case .change(let session):
                SessionDateSheet(sequence: sequence, session: session, date: session.day.start(in: .current))
            }
        }
        .alert(
            "Supprimer la séance et son suivi ?", isPresented: $isConfirmingDeletion, presenting: deletion
        ) { deletion in
            Button("Supprimer", role: .destructive) {
                attemptFromAlert($saveFailed) {
                    try SenseiStore(context: context).delete(deletion.session)
                }
            }
            Button("Annuler", role: .cancel) {}
        } message: { deletion in
            Text(
                deletion.session.notebookPage == nil
                    ? deletion.day : "\(deletion.day)\nSa page du carnet est supprimée aussi.")
        }
        .refusalAlert($refusal)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func row(_ session: ClassSession, number: Int, isOnlyOne: Bool) -> some View {
        HStack(spacing: 12) {
            Button {
                choice = .change(session)
            } label: {
                HStack {
                    VStack(alignment: .leading) {
                        // With the number, so that large text keeps the date on one line.
                        Text("Séance \(number)\(session.isCancelled ? " · annulée" : session.isValidated ? " · validée" : "")")
                            .font(.subheadline)
                            .foregroundStyle(Theme.quietText.color)
                        Text(dayText(session.day.start(in: .current)))
                            .foregroundStyle(Color.primary)
                    }
                    Spacer()
                    Image(systemName: "calendar")
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityHint("Changer la date")
            .accessibilityIdentifier("session-\(number)")

            Button(role: .destructive) {
                askDeletion(of: session)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(isOnlyOne ? Theme.quietText.color : Theme.absent.text.color)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .disabled(isOnlyOne)
            .accessibilityLabel("Supprimer la séance \(number)")
            .accessibilityIdentifier("delete-session-\(number)")
        }
        // Two buttons in one row: each one takes its own taps only.
        .buttonStyle(.borderless)
    }

    /// Asks first when there are attendance records to lose.
    private func askDeletion(of session: ClassSession) {
        if (session.attendances ?? []).isEmpty {
            _ = attemptSequenceChange(owner: sequence.owner, refusal: $refusal, failed: $saveFailed) {
                try SenseiStore(context: context).delete(session)
            }
        } else {
            deletion = Deletion(session: session, day: dayText(session.day.start(in: .current)))
            isConfirmingDeletion = true
        }
    }
}

/// Picks the date of a session, a new one when `session` is nil.
private struct SessionDateSheet: View {
    let sequence: TeachingSequence
    let session: ClassSession?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var isSaved = false
    @State private var refusal: String?
    @State private var saveFailed = false

    /// `date` is read once, when the sheet opens. Computed again after the save,
    /// it would be a week later, and a quick second tap would add that session.
    init(sequence: TeachingSequence, session: ClassSession?, date: Date) {
        self.sequence = sequence
        self.session = session
        _date = State(initialValue: date)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack {
                    Text(dayText(date))
                        .font(.headline)
                        .accessibilityIdentifier("chosen-date")
                    if let usual {
                        Text(
                            [lessonTimeText(.newLesson(at: usual.start)), usual.place].filter { !$0.isEmpty }
                                .joined(separator: " · ")
                        )
                        .foregroundStyle(Theme.quietText.color)
                        .accessibilityIdentifier("usual-lesson")
                    }
                    DatePicker(
                        "Date", selection: $date, displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    .labelsHidden()
                    .frenchDates()
                    .frame(maxWidth: 400)
                }
                .padding()
            }
            .navigationTitle(session == nil ? "Nouvelle séance" : "Changer la date")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(session == nil ? "Ajouter" : "Enregistrer", action: save)
                        .accessibilityIdentifier("save-session-date")
                }
            }
        }
        .refusalAlert($refusal)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    /// The hours and the place of the sequence, for a new session only.
    private var usual: (start: Int, place: String)? {
        session == nil && !sequence.isGone ? SenseiStore(context: context).usualLesson(of: sequence) : nil
    }

    private func save() {
        // The sheet takes a moment to close: another tap has nothing left to do.
        guard !isSaved else { return }
        let store = SenseiStore(context: context)
        let saved = attemptSequenceChange(owner: sequence.owner, refusal: $refusal, failed: $saveFailed) {
            if let session {
                try store.move(session, to: date)
            } else {
                try store.addSession(
                    on: date, time: usual.flatMap { .newLesson(at: $0.start) }, place: usual?.place ?? "", to: sequence)
            }
        }
        if saved {
            isSaved = true
            dismiss()
        }
    }
}
