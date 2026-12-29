import Foundation

/// `count` dates one week apart, `start` included.
public func weeklyDates(from start: Date, count: Int, calendar: Calendar) -> [Date] {
    (0..<max(count, 0)).compactMap { calendar.date(byAdding: .weekOfYear, value: $0, to: start) }
}

/// The session to show: today's, else the latest past one, else the earliest to come.
public func defaultSessionIndex(dates: [Date], today: Date, calendar: Calendar) -> Int? {
    // A session is a one-day range, which can never fail to build.
    currentSequenceIndex(dates.map { DayRange(start: $0, end: $0)! }, today: today, calendar: calendar)
}

/// The sequence to show: the one containing today, else the last finished, else the first upcoming.
public func currentSequenceIndex(_ ranges: [DayRange], today: Date, calendar: Calendar) -> Int? {
    if let current = ranges.indices.first(where: { ranges[$0].contains(today, calendar: calendar) }) {
        return current
    }
    let finished = ranges.indices.filter {
        calendar.compare(ranges[$0].end, to: today, toGranularity: .day) == .orderedAscending
    }
    // None contains today: without a finished range, all of them are upcoming.
    return finished.max { ranges[$0].end < ranges[$1].end }
        ?? ranges.indices.min { ranges[$0].start < ranges[$1].start }
}

/// Index of the first range sharing at least one day with `range`.
public func firstOverlap(of range: DayRange, in others: [DayRange], calendar: Calendar) -> Int? {
    others.firstIndex { other in
        calendar.compare(range.start, to: other.end, toGranularity: .day) != .orderedDescending
            && calendar.compare(other.start, to: range.end, toGranularity: .day) != .orderedDescending
    }
}

/// The school year to propose on `date`, such as "2026-2027". The new one is
/// proposed from the 1st of August.
public func defaultSchoolYear(on date: Date, calendar: Calendar) -> String {
    let year = calendar.component(.year, from: date)
    let first = calendar.component(.month, from: date) >= 8 ? year : year - 1
    return "\(first)-\(first + 1)"
}

/// The school year of a day, by the same rule, whatever the calendar of the device.
public func schoolYear(of day: Date, calendar: Calendar) -> String {
    defaultSchoolYear(on: day, calendar: gregorianCalendar(in: calendar.timeZone))
}

/// From the first to the last of these dates, in whole days.
public func dayRange(covering dates: [Date], calendar: Calendar) -> DayRange? {
    guard let first = dates.min(), let last = dates.max() else { return nil }
    return DayRange(start: calendar.startOfDay(for: first), end: calendar.startOfDay(for: last))
}

/// The days from `start` to `end`, whatever the hours. Nil when the day of `end`
/// comes before the day of `start`.
public func wholeDays(from start: Date, to end: Date, calendar: Calendar) -> DayRange? {
    DayRange(start: calendar.startOfDay(for: start), end: calendar.startOfDay(for: end))
}

/// The exemption to propose on `date`: until the same day two weeks later.
public func proposedExemption(from date: Date, calendar: Calendar) -> DayRange? {
    calendar.date(byAdding: .day, value: 14, to: date)
        .flatMap { wholeDays(from: date, to: $0, calendar: calendar) }
}
