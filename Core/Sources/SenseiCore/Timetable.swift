import Foundation

// The hours of the lessons, the weeks A and B, and what falls at the same time.

/// Hours within one day, in minutes since midnight.
public struct LessonTime: Hashable, Sendable {
    public let start: Int
    public let duration: Int
    public var end: Int { start + duration }

    /// Nil when it lasts nothing or goes past midnight.
    public init?(start: Int, duration: Int) {
        guard (0..<1440).contains(start), duration > 0, duration <= 1440 - start else { return nil }
        self.start = start
        self.duration = duration
    }

    /// One that starts when the other ends does not overlap it.
    public func overlaps(_ other: LessonTime) -> Bool {
        start < other.end && other.start < end
    }
}

/// How long every new lesson lasts. A lesson that exists keeps its own duration.
public let newLessonMinutes = 110

extension LessonTime {
    /// The hours of a new lesson. Nil when it would go past midnight.
    public static func newLesson(at start: Int) -> LessonTime? {
        LessonTime(start: start, duration: newLessonMinutes)
    }
}

/// The raw values are stored: they never change.
public enum WeekCycle: String, Codable, CaseIterable, Sendable {
    case every, a, b
}

/// Tells the weeks A from the weeks B. A school can start again at A after the
/// holidays, so there can be several first weeks: the last one before a day counts.
public struct WeekLetters: Equatable, Sendable {
    /// The Mondays of the weeks A that start a series, in order.
    public let firstWeeks: [SchoolDay]

    public init(firstWeeks: [SchoolDay]) {
        self.firstWeeks = Set(firstWeeks.map(\.monday)).sorted()
    }

    /// `.a` or `.b`. Nil before the first series, or without any.
    public func letter(of day: SchoolDay) -> WeekCycle? {
        guard let first = firstWeeks.last(where: { $0 <= day }) else { return nil }
        return first.days(to: day.monday) / 7 % 2 == 0 ? .a : .b
    }
}

/// A lesson of each week, or of one week out of two.
public struct WeeklySlot: Equatable, Sendable {
    /// From 1 on Monday to 7 on Sunday.
    public var weekday: Int
    public var cycle: WeekCycle
    public var time: LessonTime
    public var place: String

    public init(weekday: Int, cycle: WeekCycle = .every, time: LessonTime, place: String = "") {
        self.weekday = weekday
        self.cycle = cycle
        self.time = time
        self.place = place
    }

    /// The same with the duration of the new lessons, as a slot can be older than this
    /// rule. Nil when such a lesson would go past midnight: it can give no new lesson.
    public var forNewLessons: WeeklySlot? {
        LessonTime.newLesson(at: time.start).map { time in
            var slot = self
            slot.time = time
            return slot
        }
    }

    public func isHeld(on day: SchoolDay, letters: WeekLetters) -> Bool {
        day.weekday == weekday && (cycle == .every || letters.letter(of: day) == cycle)
    }

    /// Whether both can come at the same moment. Weeks A and B never meet.
    public func overlaps(_ other: WeeklySlot) -> Bool {
        weekday == other.weekday && (cycle == .every || other.cycle == .every || cycle == other.cycle)
            && time.overlaps(other.time)
    }
}

public struct PlannedLesson: Equatable, Sendable {
    public let day: SchoolDay
    public let time: LessonTime
    public let place: String
}

public struct LessonPlan: Equatable, Sendable {
    public let lessons: [PlannedLesson]
    /// The days that a break takes, before the last lesson, each one once.
    public let skipped: [SchoolDay]
}

/// The next `count` lessons of these slots from `start`, that day included, outside
/// of `breaks`. It stops after two years: fewer lessons then mean that the slots never
/// come, as a week B without any week A given.
public func lessonPlan(
    from start: SchoolDay, count: Int, slots: [WeeklySlot], letters: WeekLetters, breaks: [ClosedRange<SchoolDay>]
) -> LessonPlan {
    var lessons: [PlannedLesson] = []
    var skipped: [SchoolDay] = []
    var day = start
    for _ in 0..<731 where lessons.count < count {
        if breaks.contains(where: { $0.contains(day) }) {
            if slots.contains(where: { $0.isHeld(on: day, letters: letters) }) { skipped.append(day) }
        } else {
            lessons += slots.filter { $0.isHeld(on: day, letters: letters) }
                .sorted { ($0.time.start, $0.time.end, $0.place) < ($1.time.start, $1.time.end, $1.place) }
                .map { PlannedLesson(day: day, time: $0.time, place: $0.place) }
        }
        day = day.adding(days: 1)
    }
    return LessonPlan(lessons: Array(lessons.prefix(max(count, 0))), skipped: skipped)
}

/// A lesson as compared with the others.
public struct TimetableEntry: Equatable, Sendable {
    public var id: UUID
    public var day: SchoolDay
    /// Nil until the hours are known: such a lesson is never in conflict.
    public var time: LessonTime?
    public var place: String
    /// The class or the group.
    public var ownerID: UUID
    /// Those expected. A group shares students with classes.
    public var studentIDs: Set<UUID>
    public var isCancelled: Bool

    public init(
        id: UUID, day: SchoolDay, time: LessonTime?, place: String, ownerID: UUID, studentIDs: Set<UUID>,
        isCancelled: Bool
    ) {
        self.id = id
        self.day = day
        self.time = time
        self.place = place
        self.ownerID = ownerID
        self.studentIDs = studentIDs
        self.isCancelled = isCancelled
    }
}

public enum TimetableConflict: Equatable, Sendable {
    /// The same class or group twice, or two that share students.
    case students(with: UUID)
    /// Two lessons in one place.
    case place(with: UUID)
    /// The teacher cannot give two lessons at once.
    case teacher(with: UUID)
}

/// What prevents `entry` at its hours, the most precise reason for each other lesson.
/// It informs: the teacher may know better, as for two classes taught together.
public func conflicts(of entry: TimetableEntry, with others: [TimetableEntry]) -> [TimetableConflict] {
    guard let time = entry.time, !entry.isCancelled else { return [] }
    return others.compactMap { other in
        guard other.id != entry.id, !other.isCancelled, other.day == entry.day, let otherTime = other.time,
            time.overlaps(otherTime)
        else { return nil }
        if other.ownerID == entry.ownerID || !other.studentIDs.isDisjoint(with: entry.studentIDs) {
            return .students(with: other.id)
        }
        let isSamePlace =
            !entry.place.isEmpty && entry.place.compare(other.place, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        return isSamePlace ? .place(with: other.id) : .teacher(with: other.id)
    }
}

// MARK: Texts

/// "8 h 30", "14 h"
public func hourText(_ minutes: Int) -> String {
    let rest = minutes % 60
    return "\(minutes / 60) h" + (rest == 0 ? "" : " \(rest < 10 ? "0" : "")\(rest)")
}

/// "14 h – 15 h 55", or that the hours are still to be given.
public func lessonTimeText(_ time: LessonTime?) -> String {
    time.map { "\(hourText($0.start)) – \(hourText($0.end))" } ?? "Horaire à préciser"
}

/// "45 min", "1 h 55"
public func durationText(_ minutes: Int) -> String {
    minutes < 60 ? "\(minutes) min" : hourText(minutes)
}

/// What a phase can last: a day at most, so that the sums stay small.
public func phaseMinutes(_ minutes: Int) -> Int {
    min(max(minutes, 0), 1440)
}

/// How the phases of a lesson fill its hours. Nil when they do so exactly, or when
/// there is nothing to compare. It never blocks anything.
public func durationGapText(phases: [Int], lesson: LessonTime?) -> String? {
    let total = phases.reduce(0) { $0 + phaseMinutes($1) }
    guard let lesson, total > 0, total != lesson.duration else { return nil }
    return total > lesson.duration
        ? "\(durationText(total - lesson.duration)) de trop" : "\(durationText(lesson.duration - total)) libres"
}
