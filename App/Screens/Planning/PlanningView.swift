import SenseiCore
import SwiftData
import SwiftUI

/// The timetable: a week, a month, or the week as a list. A tap on a session opens
/// its preparation.
struct PlanningView: View {
    @Bindable var selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var breaks: [SchoolBreak]
    @Query private var weekStarts: [WeekLetterStart]
    // Only counted, so that the screen follows what is added and deleted elsewhere.
    @Query private var allSequences: [TeachingSequence]
    @Query private var allSessions: [ClassSession]
    @State private var width: CGFloat = 0

    init(selection: AppSelection, today: Date, open: @escaping (RosterSheet) -> Void) {
        self.selection = selection
        self.today = today
        self.open = open
    }

    private var todayDay: SchoolDay { SchoolDay(today, calendar: .current) }
    private var day: SchoolDay { selection.planningDay(on: todayDay) }

    var body: some View {
        let _ = (allSequences.count, allSessions.count)
        let planning = PlanningSnapshot(
            classes: classes, groups: groups, breaks: breaks,
            letters: WeekLetters(firstWeeks: weekStarts.filter { !$0.isGone }.map(\.day)))
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ChoiceButtons(
                    [
                        Choice(value: .week, title: "Semaine", id: "planning-week"),
                        Choice(value: .month, title: "Mois", id: "planning-month"),
                        Choice(value: .list, title: "Liste", id: "planning-list"),
                    ], selected: selection.planningMode
                ) { selection.planningMode = $0 }
                period(planning)
                if planning.hasOwner {
                    switch selection.planningMode {
                    case .week: week(planning)
                    case .month: month(planning)
                    case .list: list(planning)
                    }
                } else {
                    note("Crée une classe pour voir ses séances ici.")
                }
            }
            .padding(Theme.margin)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .pageBackdrop()
        .background {
            GeometryReader { geometry in
                Color.clear.onChange(of: geometry.size.width, initial: true) { width = $1 }
            }
        }
        .navigationTitle("Emploi du temps")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    open(.newSession)
                } label: {
                    Label("Nouvelle séance", systemImage: "plus")
                }
                .disabled(!planning.hasOwner)
                .accessibilityIdentifier("new-session")
                Button {
                    open(.timetable)
                } label: {
                    Label("Créneaux et vacances", systemImage: "slider.horizontal.3")
                }
                .accessibilityIdentifier("open-timetable")
            }
        }
        .navigationDestination(item: $selection.plannedSessionID) { id in
            SessionPlanView(sessionID: id, selection: selection, today: today, open: open)
        }
    }

    // MARK: Period

    private func period(_ planning: PlanningSnapshot) -> some View {
        let isMonth = selection.planningMode == .month
        let shown = planning.week(of: day)
        let title =
            isMonth
            ? day.monthTitle : periodTitle(from: shown.first ?? day, to: shown.last ?? day)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("planning-period")
                Spacer(minLength: 0)
                step(-1, isMonth ? "Mois précédent" : "Semaine précédente", "chevron.left", "planning-previous")
                step(1, isMonth ? "Mois suivant" : "Semaine suivante", "chevron.right", "planning-next")
            }
            HStack(spacing: 12) {
                if !isMonth, let letter = weekLetterText(planning.letters.letter(of: day)) {
                    Text(letter)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.link.text.color)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Theme.link.tint.color, in: Capsule())
                        .accessibilityIdentifier("planning-letter")
                }
                if day != todayDay {
                    Button("Aujourd’hui") { pick(todayDay) }
                        .foregroundStyle(Theme.link.text.color)
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("planning-today")
                }
            }
        }
    }

    private func step(_ count: Int, _ label: String, _ image: String, _ id: String) -> some View {
        Button {
            pick(selection.planningMode == .month ? day.adding(months: count) : day.adding(days: 7 * count))
        } label: {
            Image(systemName: image)
                .font(.headline)
                .foregroundStyle(Theme.link.text.color)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private func pick(_ day: SchoolDay) { selection.pickPlanningDay(day, today: todayDay) }

    // MARK: Week

    @ViewBuilder
    private func week(_ planning: PlanningSnapshot) -> some View {
        let days = planning.week(of: day)
        if width >= 700 && !typeSize.isAccessibilitySize {
            HStack(alignment: .top, spacing: 8) {
                ForEach(days, id: \.self) { column($0, planning) }
            }
        } else {
            // On a weekend without lessons, the week still shows one of its days.
            let shown = days.contains(day) ? day : days.last ?? day
            let layout =
                typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
            layout {
                ForEach(days, id: \.self) { item in
                    dayButton(
                        item, title: item.shortWeekdayTitle, isSelected: item == shown,
                        hasSessions: !planning.entries(on: item).isEmpty)
                }
            }
            dayContent(shown, planning)
        }
    }

    private func column(_ day: SchoolDay, _ planning: PlanningSnapshot) -> some View {
        let isToday = day == todayDay
        return VStack(alignment: .leading, spacing: 8) {
            Text(day.weekdayTitle)
                .font(.headline)
                .foregroundStyle(isToday ? Theme.link.text.color : Color.primary)
                .accessibilityLabel(isToday ? "\(day.weekdayTitle), aujourd’hui" : day.weekdayTitle)
                .accessibilityAddTraits(.isHeader)
            if let name = planning.breakName(on: day) { note(name) }
            ForEach(planning.entries(on: day)) { entry in
                PlanningEntryButton(entry: entry, isNarrow: true) { selection.plannedSessionID = entry.id }
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, minHeight: 280, alignment: .topLeading)
        .background(isToday ? Theme.link.tint.color : Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    // MARK: Month

    private func month(_ planning: PlanningSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(spacing: 4) {
                ForEach(planningMonth(of: day), id: \.self) { week in
                    HStack(spacing: 4) {
                        ForEach(week, id: \.self) { item in
                            dayButton(
                                item, title: item.dayNumberTitle, isSelected: item == day,
                                hasSessions: !planning.entries(on: item).isEmpty,
                                isQuiet: item.monthStart != day.monthStart || planning.breakName(on: item) != nil)
                        }
                    }
                }
            }
            // Seven columns have no room for very large letters.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            dayContent(day, planning)
        }
    }

    // MARK: List

    private func list(_ planning: PlanningSnapshot) -> some View {
        let days = planning.week(of: day)
            .filter { !planning.entries(on: $0).isEmpty || planning.breakName(on: $0) != nil }
        return VStack(alignment: .leading, spacing: 20) {
            if days.isEmpty { note("Aucune séance cette semaine.") }
            ForEach(days, id: \.self) { dayContent($0, planning) }
        }
    }

    // MARK: Pieces

    private func dayContent(_ day: SchoolDay, _ planning: PlanningSnapshot) -> some View {
        let entries = planning.entries(on: day)
        return VStack(alignment: .leading, spacing: 8) {
            Text(day == todayDay ? "Aujourd’hui · \(day.weekdayTitle)" : day.weekdayTitle)
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("planning-day")
            if let name = planning.breakName(on: day) { note(name) }
            if entries.isEmpty && planning.breakName(on: day) == nil { note("Aucune séance ce jour.") }
            ForEach(entries) { entry in
                PlanningEntryButton(entry: entry, isNarrow: typeSize.isAccessibilitySize) {
                    selection.plannedSessionID = entry.id
                }
            }
        }
    }

    private func dayButton(
        _ item: SchoolDay, title: String, isSelected: Bool, hasSessions: Bool, isQuiet: Bool = false
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12)
        let isToday = item == todayDay
        let color =
            isSelected || isToday ? Theme.link.text.color : isQuiet ? Theme.quietText.color : Color.primary
        return Button {
            pick(item)
        } label: {
            VStack(spacing: 4) {
                Text(title).font(.subheadline.weight(isSelected || isToday ? .bold : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Circle()
                    .fill(hasSessions ? Theme.link.text.color : Color.clear)
                    .frame(width: 6, height: 6)
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                isSelected ? Theme.link.tint.color : Color(uiColor: .secondarySystemGroupedBackground), in: shape)
            .overlay {
                if isSelected { shape.strokeBorder(Theme.link.text.color, lineWidth: 1.5) }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            [
                fullDayText(item.start(in: .current), calendar: .current), isToday ? "aujourd’hui" : nil,
                hasSessions ? "avec des séances" : "sans séance",
            ].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("planning-day-\(item.number)")
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(Theme.quietText.color)
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// A session of the timetable, that opens its preparation.
struct PlanningEntryButton: View {
    let entry: PlanningSnapshot.Entry
    /// In a column: the place goes under the rest.
    let isNarrow: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius)
        Button(action: action) {
            HStack(spacing: 12) {
                if !isNarrow {
                    SymbolCircle(
                        systemName: entry.isGroup ? "person.2" : "figure.run",
                        colors: entry.isCancelled ? Theme.absent : Theme.exempt)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.time)
                        .font(.subheadline.weight(.bold))
                        .strikethrough(entry.isCancelled)
                        .foregroundStyle(Color.primary)
                    Text(entry.title)
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                    if isNarrow && !entry.place.isEmpty { placeBadge }
                    if entry.isCancelled { state("Annulée", "xmark.circle.fill", Theme.absent) }
                    if entry.isValidated { state("Validée", "checkmark.circle.fill", Theme.present) }
                    if entry.breakName != nil {
                        state("Jour sans cours", "exclamationmark.triangle.fill", Theme.forgottenKit)
                    }
                    if !entry.conflicts.isEmpty {
                        state("Conflit d’horaire", "exclamationmark.triangle.fill", Theme.forgottenKit)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if !isNarrow && !entry.place.isEmpty { placeBadge }
            }
            .padding(isNarrow ? 10 : 12)
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(entry.words)
        .accessibilityHint("Ouvrir la préparation")
        .accessibilityIdentifier("planning-session-\(entry.ownerName)-\(entry.number)")
    }

    private var placeBadge: some View { Badge(text: entry.place, colors: Theme.exempt) }

    private func state(_ text: String, _ image: String, _ colors: Theme.Pair) -> some View {
        Label(text, systemImage: image)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(colors.text.color)
    }
}

/// A few words on a coloured background.
struct Badge: View {
    let text: String
    let colors: Theme.Pair

    var body: some View {
        Text(text)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(colors.text.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(colors.tint.color, in: RoundedRectangle(cornerRadius: 10))
    }
}
