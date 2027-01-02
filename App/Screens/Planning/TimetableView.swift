import SenseiCore
import SwiftData
import SwiftUI

/// The weekly slots, the holidays and the weeks A and B. The new sequences follow
/// them; the sessions that exist stay as they are.
struct TimetableView: View {
    private let today: Date

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var allSlots: [TimeSlot]
    @Query private var breaks: [SchoolBreak]
    @Query private var weekStarts: [WeekLetterStart]
    // Only counted, so that the lessons during a break follow what changes elsewhere.
    @Query private var allSessions: [ClassSession]
    @State private var edited: Edited?
    @State private var saveFailed = false

    private enum Edited: Identifiable {
        case slot(TimeSlot?, SequenceOwner)
        case pause(SchoolBreak?)
        case weekA

        var id: String {
            switch self {
            case .slot(let slot, let owner): "slot-\(owner.id)-\(slot?.id.uuidString ?? "")"
            case .pause(let item): "break-\(item?.id.uuidString ?? "")"
            case .weekA: "week-a"
            }
        }
    }

    init(today: Date) { self.today = today }

    var body: some View {
        let _ = (allSlots.count, allSessions.count)
        NavigationStack {
            List {
                let owners = activeOwners(classes: classes, groups: groups)
                if owners.isEmpty {
                    Text("Crée une classe pour lui donner des créneaux.").foregroundStyle(Theme.quietText.color)
                }
                ForEach(owners, id: \.id) { owner in
                    Section {
                        ForEach(slots(of: owner), id: \.id) { slot in slotRow(slot, owner) }
                        add("Ajouter un créneau", id: "add-slot-\(owner.name)") { edited = .slot(nil, owner) }
                    } header: {
                        SectionTitle(owner.name)
                    }
                }
                Section {
                    ForEach(breaks.filter { !$0.isGone }.sorted { $0.startDayNumber < $1.startDayNumber }, id: \.id) {
                        breakRow($0)
                    }
                    add("Ajouter des vacances ou un jour sans cours", id: "add-break") { edited = .pause(nil) }
                } header: {
                    SectionTitle("Vacances et jours sans cours")
                }
                Section {
                    ForEach(weekStarts.filter { !$0.isGone }.sorted { $0.dayNumber < $1.dayNumber }, id: \.id) {
                        weekRow($0)
                    }
                    add("Indiquer une semaine A", id: "add-week-a") { edited = .weekA }
                } header: {
                    SectionTitle("Semaines A et B")
                } footer: {
                    Text(
                        "Les semaines A et B alternent à partir de la semaine indiquée. Ajoute une autre semaine A si l’ordre change après des vacances."
                    )
                    .foregroundStyle(Theme.quietText.color)
                }
            }
            .navigationTitle("Créneaux et vacances")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }.accessibilityIdentifier("close-timetable")
                }
            }
        }
        .sheet(item: $edited) { edited in
            switch edited {
            case .slot(let slot, let owner): SlotEditorView(slot: slot, owner: owner)
            case .pause(let item): BreakEditorView(item: item, today: today)
            case .weekA: WeekAView(today: today)
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func slots(of owner: SequenceOwner) -> [TimeSlot] {
        owner.timeSlots.filter { !$0.isGone }
            .sorted { ($0.weekday, $0.startMinute, $0.id.uuidString) < ($1.weekday, $1.startMinute, $1.id.uuidString) }
    }

    private func slotRow(_ slot: TimeSlot, _ owner: SequenceOwner) -> some View {
        line(
            slot.slot.map { slotText($0.forNewLessons ?? $0) } ?? "Horaire à préciser", detail: slot.place, deletion: "Supprimer le créneau",
            open: { edited = .slot(slot, owner) },
            delete: { try SenseiStore(context: context).delete(slot) })
    }

    private func breakRow(_ item: SchoolBreak) -> some View {
        let isOneDay = item.startDay == item.endDay
        let days =
            isOneDay
            ? fullDayText(item.startDay.start(in: .current), calendar: .current)
            : periodTitle(from: item.startDay, to: item.endDay)
        let count = item.days.flatMap { try? SenseiStore(context: context).sessions(during: $0).count } ?? 0
        return line(
            item.name.isEmpty ? "Sans cours" : item.name,
            detail: count > 0 ? "\(days)\n\(sessionCountText(count)) à revoir" : days, deletion: "Supprimer \(item.name)",
            open: { edited = .pause(item) },
            delete: { try SenseiStore(context: context).delete(item) })
    }

    private func weekRow(_ start: WeekLetterStart) -> some View {
        line(
            "Semaine A", detail: periodTitle(from: start.day.monday, to: start.day.monday.adding(days: 4)),
            deletion: "Supprimer cette semaine A", open: nil,
            delete: { try SenseiStore(context: context).delete(start) })
    }

    private func line(
        _ title: String, detail: String, deletion: String, open: (() -> Void)?,
        delete: @escaping @MainActor () throws -> Void
    ) -> some View {
        HStack(spacing: 12) {
            let text = VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundStyle(Color.primary)
                if !detail.isEmpty {
                    Text(detail).font(.subheadline).foregroundStyle(Theme.quietText.color)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            if let open {
                Button(action: open) { text }
            } else {
                text
            }
            Button(role: .destructive) {
                attempt($saveFailed, delete)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(Theme.absent.text.color)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(deletion)
        }
        // Two buttons in one row: each one takes its own taps only.
        .buttonStyle(.borderless)
    }

    private func add(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: "plus")
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier(id)
    }
}

private struct SlotEditorView: View {
    let slot: TimeSlot?
    let owner: SequenceOwner

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var weekday: Int
    @State private var cycle: WeekCycle
    @State private var start: Int
    @State private var place: String
    @State private var refusal: String?
    @State private var saveFailed = false

    init(slot: TimeSlot?, owner: SequenceOwner) {
        self.slot = slot
        self.owner = owner
        let values = slot?.slot
        _weekday = State(initialValue: values?.weekday ?? 1)
        _cycle = State(initialValue: values?.cycle ?? .every)
        _start = State(initialValue: values?.time.start ?? 480)
        _place = State(initialValue: values?.place ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Jour", selection: $weekday) {
                    ForEach(1...7, id: \.self) { Text(weekdayName($0)).tag($0) }
                }
                .accessibilityIdentifier("slot-weekday")
                LessonTimeFields(start: $start)
                Picker("Semaines", selection: $cycle) {
                    Text("Toutes").tag(WeekCycle.every)
                    Text("Semaine A").tag(WeekCycle.a)
                    Text("Semaine B").tag(WeekCycle.b)
                }
                .accessibilityIdentifier("slot-cycle")
                TextField("Lieu (facultatif)", text: $place)
                    .submitLabel(.done)
                    .accessibilityIdentifier("slot-place")
            }
            .navigationTitle("Créneau · \(owner.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Enregistrer", isDisabled: LessonTime.newLesson(at: start) == nil,
                    id: "save-slot", cancel: { dismiss() }, action: save)
            }
            .refusalAlert($refusal)
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func save() {
        guard let time = LessonTime.newLesson(at: start) else { return }
        let values = WeeklySlot(weekday: weekday, cycle: cycle, time: time, place: place)
        let store = SenseiStore(context: context)
        let saved = attemptSequenceChange(owner: owner, refusal: $refusal, failed: $saveFailed) {
            if let slot {
                try store.update(slot, to: values)
            } else {
                try store.addSlot(values, to: owner)
            }
        }
        if saved { dismiss() }
    }
}

private struct BreakEditorView: View {
    let item: SchoolBreak?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var start: Date
    @State private var end: Date
    @State private var saveFailed = false

    init(item: SchoolBreak?, today: Date) {
        self.item = item
        _name = State(initialValue: item?.name ?? "")
        _start = State(initialValue: item?.startDay.start(in: .current) ?? today)
        _end = State(initialValue: item?.endDay.start(in: .current) ?? today)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nom, comme « Vacances de Noël »", text: $name)
                    .submitLabel(.done)
                    .accessibilityIdentifier("break-name")
                DatePicker("Premier jour", selection: $start, displayedComponents: .date)
                    .frenchDates()
                    .accessibilityIdentifier("break-start")
                DatePicker("Dernier jour", selection: $end, in: start..., displayedComponents: .date)
                    .frenchDates()
                    .accessibilityIdentifier("break-end")
                let concerned = concernedLines
                if !concerned.isEmpty {
                    Section {
                        ForEach(concerned, id: \.id) { line in
                            Label(line.text, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.forgottenKit.text.color)
                        }
                    } header: {
                        SectionTitle("\(sessionCountText(concerned.count)) pendant ces dates")
                    } footer: {
                        Text(
                            "Rien ne change tout seul. L’appel, les notes et la préparation restent. Déplace ou annule chaque séance depuis le planning."
                        )
                        .foregroundStyle(Theme.quietText.color)
                        .accessibilityIdentifier("break-sessions")
                    }
                }
            }
            .onChange(of: start) { if end < start { end = start } }
            .navigationTitle("Sans cours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Enregistrer", isDisabled: false, id: "save-break", cancel: { dismiss() }, action: save)
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var days: ClosedRange<SchoolDay> {
        let first = SchoolDay(start, calendar: .current)
        return first...max(first, SchoolDay(end, calendar: .current))
    }

    /// "lun. 21 déc. · 2de 4 · Athlétisme", for each session that the break would cover.
    private var concernedLines: [(id: UUID, text: String)] {
        let sessions = (try? SenseiStore(context: context).sessions(during: days)) ?? []
        return sessions.map { session in
            let parts = [
                dayText(session.day.start(in: .current)), session.sequence?.owner?.name, session.sequence?.activity,
            ]
            return (session.id, parts.compactMap { $0 }.joined(separator: " · "))
        }
    }

    private func save() {
        let store = SenseiStore(context: context)
        let saved = attempt($saveFailed) {
            if let item {
                try store.update(item, name: name, days: days)
            } else {
                try store.addBreak(named: name, days: days)
            }
        }
        if saved { dismiss() }
    }
}

private struct WeekAView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var day: Date
    @State private var saveFailed = false

    init(today: Date) { _day = State(initialValue: today) }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Un jour de la semaine A", selection: $day, displayedComponents: .date)
                    .frenchDates()
                    .accessibilityIdentifier("week-a-day")
            }
            .navigationTitle("Semaine A")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Enregistrer", isDisabled: false, id: "save-week-a", cancel: { dismiss() }, action: save)
            }
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func save() {
        let store = SenseiStore(context: context)
        if attempt($saveFailed, { try store.startWeeksA(on: store.day(day)) }) { dismiss() }
    }
}
