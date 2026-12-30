import SenseiCore
import SwiftData
import SwiftUI

/// Creates a sequence of weekly sessions, or changes the texts of one and leads
/// to its dates.
struct SequenceEditorView: View {
    enum Mode {
        case create(SequenceOwner)
        case edit(TeachingSequence)
    }

    private let mode: Mode
    private let onCreate: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @FocusState private var isActivityFocused: Bool
    @State private var activity: String
    @State private var title: String
    @State private var objective: String
    @State private var start = AppClock.now
    @State private var sessionCount = 6
    @State private var refusal: String?
    @State private var saveFailed = false

    init(mode: Mode, onCreate: @escaping (UUID) -> Void = { _ in }) {
        self.mode = mode
        self.onCreate = onCreate
        let sequence: TeachingSequence? = if case .edit(let edited) = mode { edited } else { nil }
        _activity = State(initialValue: sequence?.activity ?? "")
        _title = State(initialValue: sequence?.title ?? "")
        _objective = State(initialValue: sequence?.objective ?? "")
    }

    private var isNew: Bool {
        if case .create = mode { true } else { false }
    }

    var body: some View {
        NavigationStack {
            Form {
                if verticalSizeClass != .compact { banner }
                Section {
                    TextField("Activité", text: $activity)
                        .focused($isActivityFocused)
                        .submitLabel(.done)
                        .accessibilityIdentifier("sequence-activity-field")
                    TextField("Titre (facultatif)", text: $title)
                        .submitLabel(.done)
                        .accessibilityIdentifier("sequence-title-field")
                    TextField("Objectif (facultatif)", text: $objective, axis: .vertical)
                        .accessibilityIdentifier("sequence-objective-field")
                }
                switch mode {
                case .create: weeklySections
                case .edit(let sequence): datesLink(sequence)
                }
            }
            // Smaller margins give back most of the room that the banner takes.
            .contentMargins(.top, 8, for: .scrollContent)
            .listSectionSpacing(.compact)
            .navigationTitle(isNew ? "Nouvelle séquence" : "Modifier")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Annuler") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isNew ? "Créer" : "Enregistrer", action: save)
                        .disabled(activity.trimmed.isEmpty)
                        .accessibilityIdentifier("save-sequence")
                }
            }
            .onAppear { isActivityFocused = isNew && activity.isEmpty }
        }
        .refusalAlert($refusal)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    /// Follows the activity while it is typed. It scrolls with the fields, and a
    /// phone on its side has no room for it above the keyboard.
    private var banner: some View {
        Section {
            Color.clear
                .frame(height: 72)
                .listRowInsets(EdgeInsets())
                .listRowBackground(SportBannerBackground(activity: activity))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var weeklySections: some View {
        Section {
            DatePicker("Début", selection: $start, displayedComponents: .date)
                .frenchDates()
                .accessibilityIdentifier("sequence-start")
            Stepper("Nombre de séances : \(sessionCount)", value: $sessionCount, in: 1...30)
                .accessibilityIdentifier("session-count")
        }
        let lessons = plannedLessons
        let hasHours = lessons.contains { $0.time != nil }
        Section {
            ForEach(lessons.indices, id: \.self) { index in
                HStack {
                    Text("Séance \(index + 1)")
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text(dayText(lessons[index].day.start(in: .current)))
                            .accessibilityIdentifier("preview-date-\(index + 1)")
                        if let time = lessons[index].time { Text(lessonTimeText(time)).font(.footnote) }
                    }
                    .foregroundStyle(Theme.quietText.color)
                }
            }
        } header: {
            Text(hasHours ? "Selon l’emploi du temps" : "Une séance par semaine").textCase(nil).foregroundStyle(Theme.quietText.color)
        }
    }

    /// Those that `save` creates.
    private var plannedLessons: [Lesson] {
        guard case .create(let owner) = mode else { return [] }
        let store = SenseiStore(context: context)
        return (try? store.lessons(from: store.day(start), count: sessionCount, for: owner)) ?? []
    }

    private func datesLink(_ sequence: TeachingSequence) -> some View {
        Section {
            NavigationLink {
                SessionDatesView(sequence: sequence)
            } label: {
                HStack {
                    Text("Dates des séances")
                    Spacer()
                    Text("\(sequence.sessions?.count ?? 0)")
                        .foregroundStyle(Theme.quietText.color)
                }
                .frame(minHeight: 44)
            }
            .accessibilityIdentifier("session-dates")
        }
    }

    private func save() {
        let store = SenseiStore(context: context)
        let owner: SequenceOwner? =
            switch mode {
            case .create(let owner): owner
            case .edit(let sequence): sequence.owner
            }
        let saved = attemptSequenceChange(owner: owner, refusal: $refusal, failed: $saveFailed) {
            switch mode {
            case .create(let owner):
                let created = try store.createSequence(
                    title: title, activity: activity, objective: objective, start: start,
                    sessionCount: sessionCount, owner: owner)
                onCreate(created.id)
            case .edit(let sequence):
                try store.updateTexts(of: sequence, title: title, activity: activity, objective: objective)
            }
        }
        if saved { dismiss() }
    }
}
