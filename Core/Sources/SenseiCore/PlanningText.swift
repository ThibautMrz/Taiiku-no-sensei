import Foundation

// The weeks and the months of the timetable.

private let monthNames = [
    "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre",
    "décembre",
]

private let weekdayNames = ["Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"]

extension SchoolDay {
    private var year: Int { number / 10000 }
    private var month: Int { number / 100 % 100 }
    private var dayOfMonth: Int { number % 100 }

    /// The first of the month.
    public var monthStart: SchoolDay { adding(days: 1 - dayOfMonth) }

    /// The first of the month before or after, for a `count` of -1 or 1.
    public func adding(months count: Int) -> SchoolDay {
        let months = year * 12 + month - 1 + count
        return SchoolDay(number: (months / 12) * 10000 + (months % 12 + 1) * 100 + 1) ?? monthStart
    }

    /// "Mardi 26"
    public var weekdayTitle: String { "\(weekdayNames[weekday - 1]) \(dayOfMonth)" }
    /// "Mar 26"
    public var shortWeekdayTitle: String { "\(weekdayNames[weekday - 1].prefix(3)) \(dayOfMonth)" }
    /// "26"
    public var dayNumberTitle: String { "\(dayOfMonth)" }
    /// "Janvier 2027"
    public var monthTitle: String { "\(monthNames[month - 1].capitalized) \(year)" }

    fileprivate func text(withMonth: Bool, withYear: Bool) -> String {
        [dayOfMonth == 1 ? "1er" : "\(dayOfMonth)", withMonth ? monthNames[month - 1] : nil, withYear ? "\(year)" : nil]
            .compactMap { $0 }.joined(separator: " ")
    }

    fileprivate func isSameMonth(as other: SchoolDay) -> Bool { number / 100 == other.number / 100 }
    fileprivate func isSameYear(as other: SchoolDay) -> Bool { year == other.year }
}

/// From Monday to Friday, and as far as the last of `used` on a weekend.
public func planningWeek(of day: SchoolDay, used: Set<SchoolDay>) -> [SchoolDay] {
    let week = (0..<7).map { day.monday.adding(days: $0) }
    let last = week.lastIndex(where: used.contains) ?? 0
    return Array(week.prefix(max(last + 1, 5)))
}

/// Whole weeks, from the Monday before the first of the month.
public func planningMonth(of day: SchoolDay) -> [[SchoolDay]] {
    let next = day.adding(months: 1)
    var monday = day.monthStart.monday
    var weeks: [[SchoolDay]] = []
    while monday < next {
        weeks.append((0..<7).map { monday.adding(days: $0) })
        monday = monday.adding(days: 7)
    }
    return weeks
}

/// "25 – 29 janvier 2027", "28 décembre 2026 – 1er janvier 2027"
public func periodTitle(from start: SchoolDay, to end: SchoolDay) -> String {
    let isOneMonth = start.isSameMonth(as: end)
    let first = start.text(withMonth: !isOneMonth, withYear: !start.isSameYear(as: end))
    return "\(first) – \(end.text(withMonth: true, withYear: true))"
}

/// "Semaine A". Nil for a school without them.
public func weekLetterText(_ letter: WeekCycle?) -> String? {
    switch letter {
    case .a: "Semaine A"
    case .b: "Semaine B"
    case .every, nil: nil
    }
}

/// "Lundi, 14 h – 15 h 55, semaine A"
public func slotText(_ slot: WeeklySlot) -> String {
    let day = (1...7).contains(slot.weekday) ? weekdayNames[slot.weekday - 1] : ""
    return [day, lessonTimeText(slot.time), weekLetterText(slot.cycle)?.lowercasedFirst]
        .compactMap { $0 }.joined(separator: ", ")
}

public func weekdayName(_ weekday: Int) -> String { weekdayNames[min(max(weekday, 1), 7) - 1] }

extension String {
    fileprivate var lowercasedFirst: String { prefix(1).lowercased() + dropFirst() }
}
