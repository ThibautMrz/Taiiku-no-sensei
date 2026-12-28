import Foundation
import Testing

@testable import SenseiCore

/// The week and the texts of the home screen.
struct HomeTextTests {
    private func days(_ date: Date, sessions: [Date] = []) -> [String] {
        schoolWeek(of: date, sessions: sessions, calendar: paris).map {
            "\(weekdayText($0, calendar: paris)) \(dayNumberText($0, calendar: paris))"
        }
    }

    @Test func theWeekGoesFromMondayToFriday() {
        let expected = ["Lun 7", "Mar 8", "Mer 9", "Jeu 10", "Ven 11"]

        #expect(days(day("2026-12-07")) == expected)
        #expect(days(day("2026-12-09").addingTimeInterval(23 * 3600)) == expected)
        #expect(days(day("2026-12-11")) == expected)
    }

    /// The first day of the week of the device, Sunday for some, changes nothing.
    @Test func theWeekStartsOnMondayOnAnyDevice() {
        var calendar = paris
        calendar.firstWeekday = 1
        let week = schoolWeek(of: day("2026-12-09"), sessions: [], calendar: calendar)

        #expect(week.first == paris.startOfDay(for: day("2026-12-07")))
        #expect(week.count == 5)
    }

    @Test func aWeekendDayIsThereForTodayOrForASession() {
        #expect(days(day("2026-12-13")) == ["Lun 7", "Mar 8", "Mer 9", "Jeu 10", "Ven 11", "Dim 13"])
        #expect(
            days(day("2026-12-08"), sessions: [day("2026-12-12"), day("2026-12-09"), day("2026-12-20")])
                == ["Lun 7", "Mar 8", "Mer 9", "Jeu 10", "Ven 11", "Sam 12"])
    }

    /// The clocks change on Sunday 25 October 2026 and on Sunday 28 March 2027.
    @Test func everyDayStartsAtMidnightWhenTheClocksChange() {
        for sunday in [day("2026-10-25").addingTimeInterval(12 * 3600), day("2027-03-28").addingTimeInterval(12 * 3600)] {
            let week = schoolWeek(of: sunday, sessions: [], calendar: paris)
            #expect(week.count == 6)
            #expect(week.allSatisfy { paris.component(.hour, from: $0) == 0 })
            #expect(week.map { paris.component(.weekday, from: $0) } == [2, 3, 4, 5, 6, 1])
        }
    }

    @Test func theWeekCanCrossTheYear() {
        #expect(days(day("2027-01-01")) == ["Lun 28", "Mar 29", "Mer 30", "Jeu 31", "Ven 1"])
    }

    @Test func aSessionTellsItsActivityAndItsPlace() {
        #expect(sessionPlaceText(activity: "Volley-ball", number: 3, count: 6) == "Volley-ball · Séance 3/6")
        #expect(sessionPlaceText(activity: "", number: 1, count: 1) == "Séance 1/1")
    }

    @Test func theDayShownIsNamed() {
        let monday = day("2026-12-07").addingTimeInterval(9 * 3600)

        #expect(homeDayText(monday, today: monday, calendar: paris) == "Aujourd’hui · lundi 7 décembre 2026")
        #expect(
            homeDayText(day("2026-12-08"), today: monday, calendar: paris) == "Mardi 8 décembre 2026")
        #expect(noSessionText(on: monday, today: monday, calendar: paris) == "Aucune séance aujourd’hui")
        #expect(noSessionText(on: day("2026-12-08"), today: monday, calendar: paris) == "Aucune séance ce jour-là")
    }
}
