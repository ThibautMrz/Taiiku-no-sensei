import Foundation

// The week and the texts of the home screen. A session has a day and no hour,
// so none is ever told.

/// The days to show, each at its start: from Monday to Friday of the week of
/// `today`, then a day of the weekend when it is today or has a session.
public func schoolWeek(of today: Date, sessions: [Date], calendar: Calendar) -> [Date] {
    let gregorian = gregorianCalendar(in: calendar.timeZone)
    // Sunday is 1 whatever the first day of the week of the device.
    let sinceMonday = (gregorian.component(.weekday, from: today) + 5) % 7
    return (0..<7).compactMap { index in
        guard let day = gregorian.date(byAdding: .day, value: index - sinceMonday, to: today) else {
            return nil
        }
        let isShown =
            index < 5 || index == sinceMonday
            || sessions.contains { gregorian.isDate($0, inSameDayAs: day) }
        return isShown ? gregorian.startOfDay(for: day) : nil
    }
}

/// "Lun"
public func weekdayText(_ date: Date, calendar: Calendar) -> String {
    let style = frenchStyle(gregorianCalendar(in: calendar.timeZone)).weekday(.abbreviated)
    return capitalizedFirst(date.formatted(style).replacing(".", with: ""))
}

/// "7"
public func dayNumberText(_ date: Date, calendar: Calendar) -> String {
    String(gregorianCalendar(in: calendar.timeZone).component(.day, from: date))
}

/// The title of the sessions of a day, such as "Aujourd’hui · lundi 7 décembre 2026".
public func homeDayText(_ date: Date, today: Date, calendar: Calendar) -> String {
    let day = fullDayText(date, calendar: calendar)
    return calendar.isDate(date, inSameDayAs: today) ? "Aujourd’hui · \(day)" : capitalizedFirst(day)
}

public func noSessionText(on date: Date, today: Date, calendar: Calendar) -> String {
    calendar.isDate(date, inSameDayAs: today) ? "Aucune séance aujourd’hui" : "Aucune séance ce jour-là"
}

/// "Volley-ball · Séance 3/6"
public func sessionPlaceText(activity: String, number: Int, count: Int) -> String {
    let place = "Séance \(number)/\(count)"
    return activity.isEmpty ? place : "\(activity) · \(place)"
}

private func capitalizedFirst(_ text: String) -> String {
    text.prefix(1).uppercased() + text.dropFirst()
}
