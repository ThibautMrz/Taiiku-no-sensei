import Foundation
import Testing

@testable import Sensei

struct LaunchModeTests {
    @Test func demoArgumentResetsTheTestDatabase() {
        #expect(DemoData.mode(for: ["Sensei", "-demo"]) == .reset)
    }

    @Test func demoKeepArgumentReopensTheTestDatabase() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-keep"]) == .keep)
    }

    @Test func demoEmptyArgumentResetsTheTestDatabaseWithoutFillingIt() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-empty"]) == .empty)
    }

    @Test func demoLongArgumentFillsTheTestDatabaseWithALargeClass() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-long"]) == .long)
    }

    @Test func demoLateArgumentLeavesTwoSessionsToValidate() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-late"]) == .late)
    }

    @Test func demoYearsArgumentAddsTheYearBefore() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-years"]) == .years)
    }

    @Test func demoLessonAndDemoLimitsHaveTheirOwnData() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-lesson"]) == .lesson)
        #expect(DemoData.mode(for: ["Sensei", "-demo-limits"]) == .limits)
        #expect(DemoData.mode(for: ["Sensei", "-demo-planning"]) == .planning)
    }

    @Test func theDayOfTheDemoNeedsTheDemoData() throws {
        let zone = try #require(TimeZone(identifier: "Europe/Paris"))
        // 5 August 2027 at 23:00 in Paris.
        let now = Date(timeIntervalSince1970: 1_817_499_600)
        func days(_ arguments: String...) -> Int {
            DemoData.daysToDemoDay(for: ["Sensei"] + arguments, now: now, timeZone: zone)
        }

        #expect(days("-demo", "-demo-today", "2027-08-07") == 2)
        #expect(days("-demo-keep", "-demo-today", "2026-08-05") == -365)
        #expect(days("-demo-today", "2027-08-07") == 0)
        #expect(days("-demo") == 0)
        #expect(days("-demo", "-demo-today") == 0)
        #expect(days("-demo", "-demo-today", "demain") == 0)
    }

    @Test func noDemoArgumentMeansRealData() {
        #expect(DemoData.mode(for: ["Sensei"]) == .off)
    }

    @Test func keepWinsOverResetSoNothingIsErasedByMistake() {
        #expect(DemoData.mode(for: ["Sensei", "-demo", "-demo-keep"]) == .keep)
    }
}
