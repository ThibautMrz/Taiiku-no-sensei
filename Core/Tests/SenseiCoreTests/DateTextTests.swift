import Foundation
import Testing

@testable import SenseiCore

struct DateTextTests {
    private let today = day("2026-12-28")

    @Test func dayOfTheCurrentSchoolYearHasNoYear() {
        #expect(shortDayText(day("2026-12-08"), today: today, calendar: paris) == "mar. 8 déc.")
        // Next calendar year, same school year.
        #expect(shortDayText(day("2027-01-12"), today: today, calendar: paris) == "mar. 12 janv.")
    }

    @Test func dayOfAnotherSchoolYearHasItsYear() {
        #expect(shortDayText(day("2026-03-03"), today: today, calendar: paris) == "mar. 3 mars 2026")
        #expect(shortDayText(day("2027-09-07"), today: today, calendar: paris) == "mar. 7 sept. 2027")
    }

    @Test func fullDayHasTheWholeWordsAndTheYear() {
        #expect(fullDayText(day("2026-12-08"), calendar: paris) == "mardi 8 décembre 2026")
    }

    @Test func firstOfTheMonthIsWrittenInFrench() {
        #expect(shortDayText(day("2026-12-01"), today: today, calendar: paris) == "mar. 1er déc.")
        #expect(fullDayText(day("2026-09-01"), calendar: paris) == "mardi 1er septembre 2026")
        #expect(fullDayText(day("2026-09-11"), calendar: paris) == "vendredi 11 septembre 2026")
    }
}
