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
