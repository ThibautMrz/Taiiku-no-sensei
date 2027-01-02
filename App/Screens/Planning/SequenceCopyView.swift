import SenseiCore
import SwiftData
import SwiftUI

/// Copies a sequence with its preparation to a class or a group.
struct SequenceCopyView: View {
    private let sequence: TeachingSequence

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @State private var ownerID: UUID?
    @State private var start: Date
    @State private var schedule = SequenceScheduleDraft()
    @State private var refusal: String?
    @State private var saveFailed = false

    init(sequence: TeachingSequence, today: Date) {
        self.sequence = sequence
        _start = State(initialValue: today)
    }

    private var owners: [SequenceOwner] { activeOwners(classes: classes, groups: groups) }
    private var owner: SequenceOwner? { owners.first { $0.id == ownerID } }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Pour", selection: $ownerID) {
                        Text("Choisir").tag(UUID?.none)
                        ForEach(owners, id: \.id) { Text($0.name).tag(UUID?.some($0.id)) }
                    }
                    .accessibilityIdentifier("copy-owner")
                    DatePicker("À partir du", selection: $start, displayedComponents: .date)
                        .frenchDates()
                        .accessibilityIdentifier("copy-start")
                } footer: {
                    Text(
                        "Les objectifs, les phases, les notes, le matériel et les documents sont copiés. Le suivi des élèves ne l’est pas. Les séances annulées sont laissées de côté."
                    )
                    .foregroundStyle(Theme.quietText.color)
                }
                if let owner {
                    SequenceScheduleSections(owner: owner, start: startDay, count: sessionCount, draft: $schedule)
                }
            }
            .navigationTitle("Copier la séquence")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Copier", isDisabled: chosenSchedule == nil, id: "save-copy", cancel: { dismiss() }, action: save)
            }
        }
        .refusalAlert($refusal)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var startDay: SchoolDay { SchoolDay(start, calendar: .current) }
    private var sessionCount: Int {
        sequence.isGone ? 0 : (sequence.sessions ?? []).count { !$0.isCancelled }
    }
    private var chosenSchedule: LessonSchedule? { owner.flatMap { schedule.schedule(from: startDay, for: $0) } }

    private func save() {
        guard let owner, let chosenSchedule else { return }
        let store = SenseiStore(context: context)
        let saved = attemptSequenceChange(owner: owner, refusal: $refusal, failed: $saveFailed) {
            try store.copy(sequence, to: owner, from: startDay, following: chosenSchedule)
        }
        if saved { dismiss() }
    }
}
