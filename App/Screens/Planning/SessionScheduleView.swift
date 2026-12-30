import SenseiCore
import SwiftData
import SwiftUI

/// The day, the hours and the place of a session. Without a session it makes a new
/// one, in a sequence that is chosen here.
struct SessionScheduleView: View {
    private let session: ClassSession?
    private let today: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @State private var sequenceID: UUID?
    @State private var date: Date
    @State private var hasTime: Bool
    @State private var start: Int
    @State private var duration: Int
    @State private var place: String
    @State private var movesNext = false
    @State private var refusal: String?
    @State private var saveFailed = false

    init(session: ClassSession?, today: Date) {
        self.session = session
        self.today = today
        let time = session?.time
        _date = State(initialValue: session?.day.start(in: .current) ?? today)
        _hasTime = State(initialValue: session == nil || time != nil)
        _start = State(initialValue: time?.start ?? 480)
        _duration = State(initialValue: time?.duration ?? 55)
        _place = State(initialValue: session?.place ?? "")
    }

    private var time: LessonTime? { hasTime ? LessonTime(start: start, duration: duration) : nil }

    private var sequence: TeachingSequence? {
        if let session { return session.sequence }
        return choices.first { $0.sequence.id == sequenceID }?.sequence
    }

    /// The sequences of the classes and groups shown.
    private var choices: [(title: String, sequence: TeachingSequence)] {
        activeOwners(classes: classes, groups: groups).flatMap { owner in
            owner.sequences.filter { !$0.isGone }.sortedByStart()
                .map { ("\(owner.name) · \($0.activity)", $0) }
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if session == nil {
                    Section {
                        if choices.isEmpty {
                            Text("Crée d’abord une séquence dans une classe.")
                        } else {
                            Picker("Séquence", selection: $sequenceID) {
                                Text("Choisir").tag(UUID?.none)
                                ForEach(choices, id: \.sequence.id) { choice in
                                    Text(choice.title).tag(UUID?.some(choice.sequence.id))
                                }
                            }
                            .accessibilityIdentifier("session-sequence")
                        }
                    }
                }
                Section {
                    DatePicker("Jour", selection: $date, displayedComponents: .date)
                        .frenchDates()
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("session-day")
                    Toggle("Horaire connu", isOn: $hasTime).accessibilityIdentifier("session-has-time")
                    if hasTime { LessonTimeFields(start: $start, duration: $duration) }
                    TextField("Lieu (facultatif)", text: $place)
                        .submitLabel(.done)
                        .accessibilityIdentifier("session-place")
                }
                if nextCount > 0 {
                    Section {
                        Toggle("Changer aussi les séances suivantes", isOn: $movesNext)
                            .accessibilityIdentifier("move-next")
                    } footer: {
                        Text(
                            "\(sessionCountText(nextCount)) du même jour et du même horaire. Les séances validées ou annulées ne changent pas."
                        )
                        .foregroundStyle(Theme.quietText.color)
                    }
                }
                let warnings = self.warnings
                if !warnings.isEmpty {
                    Section {
                        ForEach(warnings, id: \.self) {
                            Label($0, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.forgottenKit.text.color)
                        }
                    } footer: {
                        Text("Tu peux enregistrer quand même.").foregroundStyle(Theme.quietText.color)
                    }
                    .accessibilityIdentifier("session-warnings")
                }
            }
            .navigationTitle(session == nil ? "Nouvelle séance" : "Horaire et lieu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: session == nil ? "Ajouter" : "Enregistrer",
                    isDisabled: sequence == nil || (hasTime && time == nil), id: "save-session",
                    cancel: { dismiss() }, action: save)
            }
        }
        .refusalAlert($refusal)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var nextCount: Int {
        session.map { $0.isGone ? 0 : SenseiStore(context: context).next(after: $0).count } ?? 0
    }

    /// The breaks and the other lessons of the time picked.
    private var warnings: [String] {
        let store = SenseiStore(context: context)
        let day = store.day(date)
        var texts: [String] = []
        let breaks = (try? context.fetch(FetchDescriptor<SchoolBreak>())) ?? []
        if let item = breaks.first(where: { $0.days?.contains(day) == true }) {
            texts.append("Ce jour est sans cours : \(item.name.isEmpty ? "vacances" : item.name).")
        }
        guard let owner = sequence?.owner, let time else { return texts }
        func entry(_ id: UUID, _ owner: SequenceOwner, _ time: LessonTime?, _ place: String, _ off: Bool) -> TimetableEntry {
            TimetableEntry(
                id: id, day: day, time: time, place: place, ownerID: owner.id,
                studentIDs: Set(owner.students.filter { !$0.isArchived }.map(\.id)), isCancelled: off)
        }
        let number = day.number
        let sameDay =
            (try? context.fetch(FetchDescriptor(predicate: #Predicate<ClassSession> { $0.dayNumber == number }))) ?? []
        var names: [UUID: String] = [:]
        let others = sameDay.compactMap { other -> TimetableEntry? in
            guard other.id != session?.id, let otherOwner = other.sequence?.owner else { return nil }
            names[other.id] = otherOwner.name
            return entry(other.id, otherOwner, other.time, other.place, other.isCancelled)
        }
        let new = entry(session?.id ?? UUID(), owner, time, place.trimmed, false)
        return texts + conflicts(of: new, with: others).map { conflictText($0, names: names) }
    }

    private func save() {
        guard let sequence else { return }
        let store = SenseiStore(context: context)
        let saved = attemptSequenceChange(owner: sequence.owner, refusal: $refusal, failed: $saveFailed) {
            if let session {
                try store.move(session, to: date, time: time, place: place, withNext: movesNext)
            } else {
                try store.addSession(on: date, time: time, place: place, to: sequence)
            }
        }
        if saved { dismiss() }
    }
}

/// `names` gives the class or group of each session.
func conflictText(_ conflict: TimetableConflict, names: [UUID: String]) -> String {
    switch conflict {
    case .students(let id): "Des élèves sont aussi attendus avec \(names[id] ?? "un autre groupe")"
    case .place(let id): "Même lieu que \(names[id] ?? "une autre séance")"
    case .teacher(let id): "En même temps que \(names[id] ?? "une autre séance")"
    }
}
