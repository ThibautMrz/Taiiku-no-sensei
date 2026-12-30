import Foundation

/// A day of the calendar, without hour or time zone. A lesson of 15 December
/// stays on 15 December wherever the device goes. This is how days are stored in
/// the database and in the backups; the screens turn them into dates.
public struct SchoolDay: Hashable, Comparable, Sendable {
    /// The year, the month and the day one after the other, such as 20261215.
    public let number: Int

    /// Nil for a number that is no day, such as 20260230.
    public init?(number: Int) {
        let (year, month, day) = (number / 10_000, number / 100 % 100, number % 100)
        // Computed by hand: the screens read thousands of days.
        let isLeapYear = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
        let monthLengths = [31, isLeapYear ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
        guard (1...9999).contains(year), (1...12).contains(month), (1...monthLengths[month - 1]).contains(day)
        else { return nil }
        self.number = number
    }

    /// The day it is at `date` in the time zone of `calendar`.
    public init(_ date: Date, calendar: Calendar) {
        let parts = gregorianCalendar(in: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
        number = (parts.year ?? 1) * 10_000 + (parts.month ?? 1) * 100 + (parts.day ?? 1)
    }

    /// The day of a date stored before days had no time zone: the midnight that
    /// started it on the device of the time. When it is not a midnight here, that
    /// of Paris is tried, so that a device set to another time zone since, or a
    /// file opened far from France, still gives the right day.
    public init(storedMidnight date: Date, calendar: Calendar) {
        func isMidnight(in zone: TimeZone) -> Bool {
            let gregorian = gregorianCalendar(in: zone)
            return gregorian.startOfDay(for: date) == date
        }
        if !isMidnight(in: calendar.timeZone), let zone = TimeZone(identifier: "Europe/Paris"), isMidnight(in: zone) {
            self.init(date, calendar: gregorianCalendar(in: zone))
        } else {
            self.init(date, calendar: calendar)
        }
    }

    /// The start of the day in the time zone of `calendar`.
    public func start(in calendar: Calendar) -> Date {
        let gregorian = gregorianCalendar(in: calendar.timeZone)
        // Noon exists every day, midnight does not in some time zones.
        let noon = gregorian.date(
            from: DateComponents(year: number / 10_000, month: number / 100 % 100, day: number % 100, hour: 12))
        return noon.map { gregorian.startOfDay(for: $0) } ?? .distantPast
    }

    /// The day so many days later, or before with a negative number.
    public func adding(days: Int) -> SchoolDay {
        let noon = start(in: Self.utc).addingTimeInterval(TimeInterval(days * 86_400 + 43_200))
        return SchoolDay(noon, calendar: Self.utc)
    }

    /// From 1 on Monday to 7 on Sunday, whatever the first day of the week of the device.
    public var weekday: Int {
        (Self.utc.component(.weekday, from: start(in: Self.utc)) + 5) % 7 + 1
    }

    public var monday: SchoolDay { adding(days: 1 - weekday) }

    /// Negative when `other` comes before.
    public func days(to other: SchoolDay) -> Int {
        Int((other.start(in: Self.utc).timeIntervalSince(start(in: Self.utc)) / 86_400).rounded())
    }

    private static let utc = gregorianCalendar(in: .gmt)

    public static func < (one: SchoolDay, other: SchoolDay) -> Bool { one.number < other.number }

    /// In place of a day that cannot be read, before all the others.
    public static let unknown = SchoolDay(number: 1_01_01)!
}

/// Written "2026-12-15". The first backups held an instant instead, such as
/// "2026-12-14T23:00:00Z", which is still read.
extension SchoolDay: Codable {
    /// The calendar that gives the day of an instant. That of the device without it.
    static let calendarKey = CodingUserInfoKey(rawValue: "calendar")!

    /// "2026-12-15"
    public var text: String {
        String(format: "%04d-%02d-%02d", number / 10_000, number / 100 % 100, number % 100)
    }

    /// Nil unless written as `text` does.
    public init?(text: String) {
        guard let number = Int(text.replacing("-", with: "")), let day = SchoolDay(number: number), day.text == text
        else { return nil }
        self = day
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        if let day = SchoolDay(text: text) {
            self = day
        } else if let instant = try? Date(text, strategy: .iso8601) {
            let calendar = decoder.userInfo[Self.calendarKey] as? Calendar ?? .current
            self.init(storedMidnight: instant, calendar: calendar)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not a day")
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(text)
    }
}
