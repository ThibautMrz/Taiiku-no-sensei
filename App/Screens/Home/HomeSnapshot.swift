import Foundation
import SenseiCore

/// Everything the home screen shows, as plain values: the sessions of the week
/// and those left to validate, of the classes and groups that are not archived.
struct HomeSnapshot: Equatable, Sendable {
    /// One session, with what opens its board.
    struct Session: Identifiable, Equatable, Sendable {
        let id: UUID
        let sequenceID: UUID
        let ownerID: UUID
        let ownerName: String
        let isGroup: Bool
        /// Place in the sequence, from 1.
        let number: Int
        /// "Volley-ball · Séance 3/6"
        let place: String
        /// "mar. 8 déc."
        let day: String
        /// "8 décembre"
        let spokenDay: String
        let isValidated: Bool
        /// Past and not validated.
        let isLate: Bool
    }

    /// One day of the week.
    struct Day: Identifiable, Equatable, Sendable {
        /// The start of the day.
        let id: Date
        /// "Lun"
        let weekday: String
        /// "7"
        let number: String
        /// "lundi 7 décembre 2026, aujourd’hui, 2 séances"
        let words: String
        /// "Aujourd’hui · lundi 7 décembre 2026"
        let title: String
        /// When there is no session.
        let emptyText: String
        let isToday: Bool
        let sessions: [Session]
    }

    let days: [Day]
    /// From the oldest.
    let late: [Session]
    /// Whether there is a class or group that is not archived.
    let hasOwner: Bool
    /// Whether there is something to back up, even archived.
    let hasData: Bool

    @MainActor
    init(classes: [SchoolClass], groups: [StudentGroup], store: SenseiStore, today: Date) {
        let calendar = store.calendar
        let owners = activeOwners(classes: classes, groups: groups)
        hasOwner = !owners.isEmpty
        hasData = classes.contains { !$0.isGone } || groups.contains { !$0.isGone }

        // In the order of the classes and groups, kept within each day.
        let dated = owners.flatMap { owner in
            owner.sequences.filter { !$0.isGone }.sortedByStart().flatMap { sequence in
                Self.sessions(of: sequence, owner: owner, store: store, today: today)
            }
        }
        late = dated.enumerated().filter { $0.element.session.isLate }
            .sorted { ($0.element.date, $0.offset) < ($1.element.date, $1.offset) }
            .map(\.element.session)
        days = schoolWeek(of: today, sessions: dated.map(\.date), calendar: calendar).map { day in
            let sessions = dated.filter { calendar.isDate($0.date, inSameDayAs: day) }.map(\.session)
            let isToday = calendar.isDate(day, inSameDayAs: today)
            let count = sessions.isEmpty ? "aucune séance" : sessionCountText(sessions.count)
            return Day(
                id: day, weekday: weekdayText(day, calendar: calendar),
                number: dayNumberText(day, calendar: calendar),
                words: [fullDayText(day, calendar: calendar), isToday ? "aujourd’hui" : nil, count]
                    .compactMap { $0 }.joined(separator: ", "),
                title: homeDayText(day, today: today, calendar: calendar),
                emptyText: noSessionText(on: day, today: today, calendar: calendar),
                isToday: isToday, sessions: sessions)
        }
    }

    @MainActor
    private static func sessions(
        of sequence: TeachingSequence, owner: SequenceOwner, store: SenseiStore, today: Date
    ) -> [(date: Date, session: Session)] {
        let calendar = store.calendar
        let isGroup = if case .group = owner { true } else { false }
        let ordered = (sequence.sessions ?? []).filter { !$0.isGone }.sorted { $0.date < $1.date }
        return ordered.enumerated().map { index, session in
            let shown = Session(
                id: session.id, sequenceID: sequence.id, ownerID: owner.id, ownerName: owner.name,
                isGroup: isGroup, number: index + 1,
                place: sessionPlaceText(
                    activity: sequence.activity, number: index + 1, count: ordered.count),
                day: shortDayText(session.date, today: today, calendar: calendar),
                spokenDay: spokenDayText(session.date, calendar: calendar),
                isValidated: session.isValidated, isLate: store.needsValidation(session, today: today))
            return (date: session.date, session: shown)
        }
    }

    /// The day picked in the week, or today.
    func day(picked: Date?) -> Day? {
        days.first { $0.id == picked } ?? days.first { $0.isToday }
    }
}
