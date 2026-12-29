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

    @Test func noDemoArgumentMeansRealData() {
        #expect(DemoData.mode(for: ["Sensei"]) == .off)
    }

    @Test func keepWinsOverResetSoNothingIsErasedByMistake() {
        #expect(DemoData.mode(for: ["Sensei", "-demo", "-demo-keep"]) == .keep)
    }
}
