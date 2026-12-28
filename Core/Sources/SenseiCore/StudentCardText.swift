import Foundation

// The texts of a student's card.

/// "2 absences · 1 oubli · 3 séances dispensées", or a sentence when there is
/// nothing to tell.
public func sequenceTotalsText(_ totals: AttendanceTotals) -> String {
    let parts = [
        counted(totals.absences, "absence", "absences"),
        counted(totals.forgottenKits, "oubli", "oublis"),
        counted(totals.exemptions, "séance dispensée", "séances dispensées"),
    ].compactMap { $0 }
    return parts.isEmpty ? noEventText : parts.joined(separator: " · ")
}

/// In place of an empty list of absences and forgotten kits.
public let noEventText = "Aucune absence ni oubli."

/// What the list of a student says of a mark, or nil for a mark not listed.
public func eventText(_ mark: AttendanceMark) -> String? {
    if mark.status == .absent { return "Absence" }
    return mark.forgotKit ? "Oubli de matériel" : nil
}

/// "du mar. 8 déc. au mar. 22 déc.", or "le mar. 8 déc." for a single day.
public func periodText(_ range: DayRange, today: Date, calendar: Calendar) -> String {
    period(range, calendar: calendar) { shortDayText($0, today: today, calendar: calendar) }
}

/// The same with whole words, for VoiceOver.
public func periodWords(_ range: DayRange, calendar: Calendar) -> String {
    period(range, calendar: calendar) { fullDayText($0, calendar: calendar) }
}

/// "du mar. 8 déc." as "Du mar. 8 déc.".
public func startingWithCapital(_ text: String) -> String {
    text.prefix(1).uppercased() + text.dropFirst()
}

private func period(_ range: DayRange, calendar: Calendar, day: (Date) -> String) -> String {
    calendar.isDate(range.start, inSameDayAs: range.end)
        ? "le \(day(range.start))" : "du \(day(range.start)) au \(day(range.end))"
}

/// Nil for none.
private func counted(_ count: Int, _ one: String, _ several: String) -> String? {
    count > 0 ? "\(count) \(count > 1 ? several : one)" : nil
}
