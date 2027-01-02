import SenseiCore
import SwiftData
import SwiftUI

/// The preparation of one session: what is done, with whom, with what, when and where.
struct SessionPlanView: View {
    /// An id, as the session can be deleted elsewhere while this is open.
    let sessionID: UUID
    let selection: AppSelection
    let today: Date
    let open: (RosterSheet) -> Void

    private enum Part { case plan, students, equipment, organisation }

    @Environment(\.modelContext) private var context
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var allSessions: [ClassSession]
    @Query private var breaks: [SchoolBreak]
    @State private var part = Part.plan
    @State private var saveFailed = false
    @State private var showsNotebook = false

    init(sessionID: UUID, selection: AppSelection, today: Date, open: @escaping (RosterSheet) -> Void) {
        self.sessionID = sessionID
        self.selection = selection
        self.today = today
        self.open = open
    }

    var body: some View {
        if let session = allSessions.first(where: { !$0.isGone && $0.id == sessionID }),
            let sequence = session.sequence, let owner = sequence.owner
        {
            content(session, sequence, owner)
        } else {
            ContentUnavailableView("Cette séance n’existe plus", systemImage: "calendar")
        }
    }

    private func content(
        _ session: ClassSession, _ sequence: TeachingSequence, _ owner: SequenceOwner
    ) -> some View {
        let planning = PlanningSnapshot(
            classes: classes, groups: groups, breaks: breaks, letters: WeekLetters(firstWeeks: []))
        let entry = planning.entries(on: session.day).first { $0.id == session.id }
        return List {
            Section {
                header(session, sequence, owner, entry)
                Button { showsNotebook = true } label: {
                    Label("Carnet de la séance", systemImage: "book.closed")
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                }
                .foregroundStyle(Theme.link.text.color)
                .accessibilityIdentifier("session-notebook")
                ChoiceButtons(
                    [
                        Choice(value: .plan, title: "Séance", id: "plan-session"),
                        Choice(value: .students, title: "Élèves", id: "plan-students"),
                        Choice(value: .equipment, title: "Matériel", id: "plan-equipment"),
                        Choice(value: .organisation, title: "Organisation", id: "plan-organisation"),
                    ], selected: part
                ) { part = $0 }
                .listRowInsets(ChoiceButtons<Part>.rowInsets)
            }
            switch part {
            case .plan: plan(session)
            case .students: students(session, owner)
            case .equipment: equipment(session)
            case .organisation: organisation(session, sequence, entry)
            }
            Section {
                Button {
                    selection.openSession(session.id, of: sequence.id, ownerID: owner.id, today: today)
                } label: {
                    Label("Ouvrir le suivi", systemImage: "checklist").frame(minHeight: 44)
                }
                .foregroundStyle(Theme.link.text.color)
                .accessibilityIdentifier("open-board")
                Button {
                    open(.sessionDocuments(session))
                } label: {
                    Label("Documents", systemImage: "doc.on.doc").frame(minHeight: 44)
                }
                .foregroundStyle(Theme.link.text.color)
                .accessibilityIdentifier("open-documents")
                Button {
                    open(.report(session))
                } label: {
                    Label(session.report.isEmpty ? "Faire le bilan" : "Voir le bilan", systemImage: "square.and.pencil")
                        .frame(minHeight: 44)
                }
                .foregroundStyle(Theme.link.text.color)
                .accessibilityIdentifier("open-report")
            }
        }
        .pageBackdrop()
        // Always in sight: on a phone, the phases fill more than the screen.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !session.isCancelled { launchButton(session) }
        }
        .navigationTitle("\(sequence.activity) · \(owner.name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Modifier") {
                    switch part {
                    case .plan, .students: open(.prepareSession(session))
                    case .equipment: open(.sessionEquipment(session))
                    case .organisation: open(.moveSession(session))
                    }
                }
                .accessibilityIdentifier("edit-plan")
            }
        }
        .fullScreenCover(isPresented: $showsNotebook) { NotebookPageView(sessionID: sessionID) }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func header(
        _ session: ClassSession, _ sequence: TeachingSequence, _ owner: SequenceOwner,
        _ entry: PlanningSnapshot.Entry?
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(fullDayText(session.day.start(in: .current), calendar: .current))
                .font(.headline)
                .accessibilityIdentifier("plan-day")
            Text(lessonTimeText(session.time)).accessibilityIdentifier("plan-time")
            HStack {
                if let entry {
                    Text("Séance \(entry.number)/\(entry.count)").foregroundStyle(Theme.quietText.color)
                }
                Spacer(minLength: 0)
                if !session.place.isEmpty { Badge(text: session.place, colors: Theme.exempt) }
            }
            if let name = entry?.breakName {
                Label("Jour sans cours : \(name)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.forgottenKit.text.color)
                    .accessibilityIdentifier("plan-break")
            }
            Button {
                open(.moveSession(session))
            } label: {
                Label("Modifier l’heure", systemImage: "clock").frame(minHeight: 44)
            }
            // Its own taps only, in a row that holds other things.
            .buttonStyle(.borderless)
            .foregroundStyle(Theme.link.text.color)
            .accessibilityIdentifier("change-time")
            if session.isCancelled {
                Label("Séance annulée", systemImage: "xmark.circle.fill")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.absent.text.color)
                    .accessibilityIdentifier("plan-cancelled")
            }
        }
        .padding(.vertical, 4)
    }

    private func launchButton(_ session: ClassSession) -> some View {
        Button {
            launch(session)
        } label: {
            Label(session.clock == nil ? "Lancer la séance" : "Reprendre la séance", systemImage: "play.fill")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(SenseiGlassButtonStyle(kind: .primary))
        .accessibilityIdentifier("launch-session")
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, 8)
    }

    private func launch(_ session: ClassSession) {
        let started = attempt($saveFailed) {
            try SenseiStore(context: context).start(session, at: AppClock.now)
        }
        if started { selection.fieldSession = FieldSession(id: session.id) }
    }

    // MARK: Parts

    @ViewBuilder
    private func plan(_ session: ClassSession) -> some View {
        let phases = session.phaseDrafts
        let total = phases.reduce(0) { $0 + phaseMinutes($1.durationMinutes) }
        if let followUp = SenseiStore(context: context).followUp(for: session) {
            Section {
                Label(followUp.text, systemImage: "arrow.uturn.forward").accessibilityIdentifier("plan-follow-up")
            } header: {
                title("À reprendre de la séance du \(dayText(followUp.day.start(in: .current)))")
            }
        }
        Section {
            if !session.isCancelled, session.day >= SchoolDay(today, calendar: .current),
                let missing = preparationGapText(session.preparationGaps)
            {
                Label(missing, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.forgottenKit.text.color)
                    .accessibilityIdentifier("plan-missing")
            }
            text(session.objective, orElse: "Aucun objectif noté.").accessibilityIdentifier("plan-objective")
        } header: {
            title("Objectif")
        }
        Section {
            if phases.isEmpty { quiet("Aucune phase notée.") }
            ForEach(phases) { phase in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(phase.title.isEmpty ? "Phase sans titre" : phase.title).fontWeight(.semibold)
                        if !phase.details.isEmpty {
                            Text(phase.details).font(.subheadline).foregroundStyle(Theme.quietText.color)
                        }
                    }
                    Spacer(minLength: 0)
                    if phase.durationMinutes > 0 {
                        Badge(text: durationText(phase.durationMinutes), colors: Theme.link)
                    }
                }
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
            }
        } header: {
            title(total > 0 ? "Déroulement · \(durationText(total))" : "Déroulement")
        } footer: {
            if let gap = durationGapText(phases: phases.map(\.durationMinutes), lesson: session.time) {
                Text(gap).foregroundStyle(Theme.quietText.color).accessibilityIdentifier("plan-gap")
            }
        }
        if !session.notes.isEmpty {
            Section {
                Text(session.notes)
            } header: {
                title("Notes")
            }
        }
    }

    private func students(_ session: ClassSession, _ owner: SequenceOwner) -> some View {
        let store = SenseiStore(context: context)
        let students = owner.students.filter { !$0.isGone && !$0.isArchived }.sortedByName()
        return Section {
            if students.isEmpty { quiet("Aucun élève.") }
            ForEach(students, id: \.id) { student in
                HStack {
                    Text(student.fullName)
                    Spacer(minLength: 0)
                    if store.mark(for: student, in: session)?.status == .exempt {
                        Badge(text: "Dispensé ce jour", colors: Theme.exempt)
                    }
                }
                .frame(minHeight: 44)
                .accessibilityElement(children: .combine)
            }
        } header: {
            title(students.count > 1 ? "\(students.count) élèves" : "\(students.count) élève")
        }
    }

    private func equipment(_ session: ClassSession) -> some View {
        let bookings = session.bookingsByName
        let ready = bookings.count { $0.isReady }
        return Section {
            if bookings.isEmpty { quiet("Aucun matériel choisi.") }
            ForEach(bookings, id: \.id) { booking in
                Button {
                    attempt($saveFailed) {
                        try SenseiStore(context: context).setReady(!booking.isReady, for: booking)
                    }
                } label: {
                    HStack(spacing: 12) {
                        SymbolCircle(
                            systemName: booking.isReady ? "checkmark" : "circle",
                            colors: booking.isReady ? Theme.present : Theme.link)
                        Text(booking.item?.name ?? "").foregroundStyle(Color.primary)
                        Spacer(minLength: 0)
                        Text("× \(booking.quantity)").foregroundStyle(Theme.quietText.color)
                    }
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("\(booking.item?.name ?? ""), \(booking.quantity)")
                .accessibilityValue(booking.isReady ? "prêt" : "à préparer")
                .accessibilityIdentifier("booking-\(booking.item?.name ?? "")")
            }
        } header: {
            HStack {
                title("Préparation")
                Spacer()
                if let text = checklistText(ready: ready, count: bookings.count) {
                    Text(text).textCase(nil).foregroundStyle(Theme.link.text.color)
                        .accessibilityIdentifier("checklist-count")
                }
            }
        }
    }

    @ViewBuilder
    private func organisation(
        _ session: ClassSession, _ sequence: TeachingSequence, _ entry: PlanningSnapshot.Entry?
    ) -> some View {
        Section {
            LabeledContent("Horaire", value: lessonTimeText(session.time))
            LabeledContent("Lieu", value: session.place.isEmpty ? "À préciser" : session.place)
        } header: {
            title("Horaire et lieu")
        }
        if let conflicts = entry?.conflicts, !conflicts.isEmpty {
            Section {
                ForEach(conflicts, id: \.self) { conflict in
                    Label(conflict, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.forgottenKit.text.color)
                }
            } header: {
                title("Au même moment")
            }
        }
        Section {
            Toggle(
                "Séance annulée",
                isOn: Binding(
                    get: { session.isCancelled },
                    set: { isOn in
                        attempt($saveFailed) {
                            try SenseiStore(context: context).setCancelled(isOn, for: session)
                        }
                    })
            )
            .accessibilityIdentifier("cancel-session")
            Button("Copier la séquence vers une autre classe") { open(.copySequence(sequence)) }
                .foregroundStyle(Theme.link.text.color)
                .frame(minHeight: 44)
                .accessibilityIdentifier("copy-sequence")
        } footer: {
            Text("Une séance annulée ne compte pas dans les absences.")
                .foregroundStyle(Theme.quietText.color)
        }
    }

    // MARK: Pieces

    private func title(_ text: String) -> some View {
        Text(text).textCase(nil).foregroundStyle(Theme.quietText.color)
    }

    private func quiet(_ text: String) -> some View {
        Text(text).foregroundStyle(Theme.quietText.color)
    }

    private func text(_ value: String, orElse empty: String) -> some View {
        Text(value.isEmpty ? empty : value)
            .foregroundStyle(value.isEmpty ? Theme.quietText.color : Color.primary)
    }
}

extension ClassSession {
    /// Without those whose item was just deleted.
    var bookingsByName: [EquipmentBooking] {
        (bookings ?? []).filter { !$0.isGone && $0.item?.isGone == false }
            .sorted { nameOrder($0.item?.name ?? "", $0.id, $1.item?.name ?? "", $1.id) }
    }
}
