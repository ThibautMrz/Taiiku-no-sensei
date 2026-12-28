import Testing

@testable import Sensei

struct LaunchModeTests {
    @Test func demoArgumentResetsTheTestDatabase() {
        #expect(DemoData.mode(for: ["Sensei", "-demo"]) == .reset)
    }

    @Test func demoKeepArgumentReopensTheTestDatabase() {
        #expect(DemoData.mode(for: ["Sensei", "-demo-keep"]) == .keep)
    }

    @Test func noDemoArgumentMeansRealData() {
        #expect(DemoData.mode(for: ["Sensei"]) == .off)
    }

    @Test func keepWinsOverResetSoNothingIsErasedByMistake() {
        #expect(DemoData.mode(for: ["Sensei", "-demo", "-demo-keep"]) == .keep)
    }
}
