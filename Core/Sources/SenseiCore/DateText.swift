import Foundation

/// A day as read in French, such as "mar. 8 déc.". The year is added when the
/// day is not in the school year of `today`.
public func shortDayText(_ date: Date, today: Date, calendar: Calendar) -> String {
    let gregorian = gregorianCalendar(in: calendar.timeZone)
    let style = frenchStyle(gregorian).weekday(.abbreviated).day().month(.abbreviated)
    let isThisSchoolYear =
        defaultSchoolYear(on: date, calendar: gregorian) == defaultSchoolYear(on: today, calendar: gregorian)
    return firstAsOrdinal(date.formatted(isThisSchoolYear ? style : style.year()))
}

/// A day with its whole words and its year, such as "mardi 8 décembre 2026".
public func fullDayText(_ date: Date, calendar: Calendar) -> String {
    let style = frenchStyle(gregorianCalendar(in: calendar.timeZone))
    return firstAsOrdinal(date.formatted(style.weekday(.wide).day().month(.wide).year()))
}

/// Whatever the calendar of the device, dates are written in the Gregorian one.
private func gregorianCalendar(in timeZone: TimeZone) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    return calendar
}

private func frenchStyle(_ calendar: Calendar) -> Date.FormatStyle {
    Date.FormatStyle(locale: Locale(identifier: "fr_FR"), calendar: calendar, timeZone: calendar.timeZone)
}

/// The first day of a month is "1er". Some systems write it, others do not.
private func firstAsOrdinal(_ text: String) -> String {
    text.replacing(" 1 ", with: " 1er ")
}

/// A day at the top of a column, such as "08/12".
public func numericDayText(_ date: Date, calendar: Calendar) -> String {
    let parts = gregorianCalendar(in: calendar.timeZone).dateComponents([.day, .month], from: date)
    func twoDigits(_ number: Int?) -> String {
        let text = String(number ?? 0)
        return text.count < 2 ? "0" + text : text
    }
    return "\(twoDigits(parts.day))/\(twoDigits(parts.month))"
}

/// The same day in words, such as "8 décembre".
public func spokenDayText(_ date: Date, calendar: Calendar) -> String {
    let style = frenchStyle(gregorianCalendar(in: calendar.timeZone))
    // The space before is only there for `firstAsOrdinal`.
    return String(firstAsOrdinal(" " + date.formatted(style.day().month(.wide))).dropFirst())
}

/// The same day for the name of a file, such as "2026-12-08".
func isoDayText(_ date: Date, calendar: Calendar) -> String {
    let parts = gregorianCalendar(in: calendar.timeZone).dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
}
