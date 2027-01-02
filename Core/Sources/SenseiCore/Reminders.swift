import Foundation

// The two reminders of a session: its preparation before it, its attendance after it.
// They name the class and the activity, never a student.

/// What a session still needs to be prepared.
public enum PreparationGap: Equatable, Sendable, CaseIterable {
    case objective, phases, time, place

    public var title: String {
        switch self {
        case .objective: "objectif"
        case .phases: "déroulement"
        case .time: "horaire"
        case .place: "lieu"
        }
    }
}

public func preparationGaps(objective: String, phaseCount: Int, time: LessonTime?, place: String) -> [PreparationGap] {
    func isBlank(_ text: String) -> Bool { text.allSatisfy(\.isWhitespace) }
    return PreparationGap.allCases.filter { gap in
        switch gap {
        case .objective: isBlank(objective)
        case .phases: phaseCount == 0
        case .time: time == nil
        case .place: isBlank(place)
        }
    }
}

/// "Il manque : objectif, lieu." Nil when nothing is missing.
public func preparationGapText(_ gaps: [PreparationGap]) -> String? {
    gaps.isEmpty ? nil : "Il manque : \(gaps.map(\.title).joined(separator: ", "))."
}

/// A session as the reminders see it.
public struct ReminderLesson: Equatable, Sendable {
    public var id: UUID
    public var day: SchoolDay
    public var time: LessonTime?
    /// "2de 2 · Volley-ball"
    public var title: String
    public var gaps: [PreparationGap]
    /// It has students and is not validated.
    public var needsValidation: Bool
    public var isCancelled: Bool

    public init(
        id: UUID, day: SchoolDay, time: LessonTime?, title: String, gaps: [PreparationGap], needsValidation: Bool,
        isCancelled: Bool
    ) {
        self.id = id
        self.day = day
        self.time = time
        self.title = title
        self.gaps = gaps
        self.needsValidation = needsValidation
        self.isCancelled = isCancelled
    }
}

public struct Reminder: Equatable, Sendable {
    public enum Kind: String, CaseIterable, Sendable {
        case preparation, attendance
    }

    public let kind: Kind
    public let sessionID: UUID
    public let day: SchoolDay
    /// Since midnight.
    public let minute: Int
    public let title: String
    public let body: String

    /// It holds the moment: a session that moves has another reminder, and its old one goes.
    public var id: String { "\(kind.rawValue) \(sessionID.uuidString) \(day.number) \(minute)" }

    /// Whether it comes after this moment.
    public func isAfter(_ day: SchoolDay, minute: Int) -> Bool { (self.day, self.minute) > (day, minute) }
}

/// The evening before a session, then its morning when the day before has no lessons.
private let eveningMinute = 18 * 60
private let morningMinute = 7 * 60

/// Those of `kinds` for these lessons, from the first to the last, past ones included.
/// Nothing for a lesson cancelled or during a break, and nothing that comes on a day of a break.
public func reminders(
    for lessons: [ReminderLesson], kinds: Set<Reminder.Kind>, breaks: [ClosedRange<SchoolDay>]
) -> [Reminder] {
    func isOff(_ day: SchoolDay) -> Bool { breaks.contains { $0.contains(day) } }
    return lessons.filter { !$0.isCancelled && !isOff($0.day) }.flatMap { lesson -> [Reminder] in
        var found: [Reminder] = []
        if kinds.contains(.preparation), let text = preparationGapText(lesson.gaps) {
            let eve = lesson.day.adding(days: -1)
            let moment = isOff(eve) ? (day: lesson.day, minute: morningMinute) : (day: eve, minute: eveningMinute)
            // Too late once the lesson has started.
            if moment.day < lesson.day || moment.minute < lesson.time?.start ?? 1440 {
                found.append(
                    Reminder(
                        kind: .preparation, sessionID: lesson.id, day: moment.day, minute: moment.minute,
                        title: "Préparation incomplète", body: "\(lesson.title). \(text)"))
            }
        }
        if kinds.contains(.attendance), lesson.needsValidation {
            found.append(
                Reminder(
                    kind: .attendance, sessionID: lesson.id, day: lesson.day,
                    minute: min(lesson.time?.end ?? eveningMinute, 1439), title: "Appel non validé",
                    body: "\(lesson.title). Valide l’appel de la séance."))
        }
        return found
    }
    .sorted { ($0.day, $0.minute, $0.id) < ($1.day, $1.minute, $1.id) }
}
