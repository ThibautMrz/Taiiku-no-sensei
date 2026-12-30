import Foundation

@testable import SenseiCore

/// Gregorian calendar in Europe/Paris, shared by the tests.
let paris: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}()

/// Start of the given day ("yyyy-MM-dd") in Paris.
func day(_ text: String) -> Date {
    let parts = text.split(separator: "-").map { Int($0)! }
    let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
    return paris.startOfDay(for: paris.date(from: components)!)
}

func schoolDay(_ text: String) -> SchoolDay {
    SchoolDay(text: text)!
}
