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
        let activity: String
        /// "Volley-ball · Séance 3/6"
        let place: String
        /// "mar. 8 déc."
        let day: String
        /// "8 décembre"
        let spokenDay: String
        /// "14 h – 15 h 55 · Gymnase A". Nil until the hours are known.
        let hours: String?
        let time: LessonTime?
        let venue: String
        let colorSlot: Int
        let isCancelled: Bool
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
        let all = owners.flatMap { owner in
            owner.sequences.filter { !$0.isGone }.sortedByStart().flatMap { sequence in
                let sessions = (sequence.sessions ?? []).filter { !$0.isGone }.inOrder()
                return sessions.enumerated().map { index, session in
                    Place(
                        owner: owner, sequence: sequence, session: session, number: index + 1,
                        count: sessions.count)
                }
            }
        }
        // The texts are written only for what is shown, not for the whole year.
        func shown(_ place: Place) -> Session {
            Session(
                place, isLate: store.needsValidation(place.session, today: today), today: today,
                calendar: calendar)
        }

        late = all.enumerated()
            .filter { store.needsValidation($0.element.session, today: today) }
            .sorted { $0.element.isBefore($1.element, whenEqual: $0.offset < $1.offset) }
            .map { shown($0.element) }
        let byDay = Dictionary(grouping: all) { store.date(of: $0.session) }
        days = schoolWeek(of: today, sessions: Array(byDay.keys), calendar: calendar).map { day in
            let sessions = (byDay[day] ?? []).enumerated()
                .sorted { $0.element.isBefore($1.element, whenEqual: $0.offset < $1.offset) }
                .map { shown($0.element) }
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

    /// First scheduled start left in this week, in local civil time.
    /// No guessed start for lessons that still need a time.
    func nextLesson(at now: Date, calendar: Calendar) -> UUID? {
        let start = calendar.startOfDay(for: now)
        let minutes = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        for day in days where day.id >= start {
            for session in day.sessions where !session.isCancelled {
                guard let time = session.time else { continue }
                if day.id > start || time.start >= minutes { return session.id }
            }
        }
        return nil
    }

    /// The day picked in the week, or today.
    func day(picked: Date?) -> Day? {
        days.first { $0.id == picked } ?? days.first { $0.isToday }
    }

    /// The activity of the banner: that of the first session of the day shown, else
    /// of the first one to validate, else volleyball.
    func bannerActivity(on day: Day?) -> String {
        (day?.sessions.first ?? late.first)?.activity ?? "Volley-ball"
    }
}

/// A session in its sequence, before its texts are written.
private struct Place {
    let owner: SequenceOwner
    let sequence: TeachingSequence
    let session: ClassSession
    /// From 1.
    let number: Int
    let count: Int

    /// By day and hour. Those without hours come last in their day.
    @MainActor
    func isBefore(_ other: Place, whenEqual isFirst: Bool) -> Bool {
        let (key, otherKey) = (
            (session.dayNumber, session.startMinute ?? .max), (other.session.dayNumber, other.session.startMinute ?? .max)
        )
        return key == otherKey ? isFirst : key < otherKey
    }
}

extension HomeSnapshot.Session {
    fileprivate init(_ place: Place, isLate: Bool, today: Date, calendar: Calendar) {
        id = place.session.id
        sequenceID = place.sequence.id
        ownerID = place.owner.id
        ownerName = place.owner.name
        isGroup = if case .group = place.owner { true } else { false }
        number = place.number
        activity = place.sequence.activity
        self.place = sessionPlaceText(
            activity: place.sequence.activity, number: place.number, count: place.count)
        let date = place.session.day.start(in: calendar)
        day = shortDayText(date, today: today, calendar: calendar)
        spokenDay = spokenDayText(date, calendar: calendar)
        time = place.session.time
        venue = place.session.place
        colorSlot = place.owner.homeSlot
        hours = place.session.time.map { time in
            [lessonTimeText(time), place.session.place].filter { !$0.isEmpty }.joined(separator: " · ")
        }
        isCancelled = place.session.isCancelled
        isValidated = place.session.isValidated
        self.isLate = isLate
    }
}

extension SequenceOwner {
    var homeColorChoice: Int? {
        switch self {
        case .schoolClass(let item): item.colorIndex
        case .group(let item): item.colorIndex
        }
    }

    var homeSlot: Int {
        if let choice = homeColorChoice, (0..<8).contains(choice) { return choice }
        // Unlike hashValue this is stable across launches.
        return Int(id.uuid.0) % 8
    }
}
