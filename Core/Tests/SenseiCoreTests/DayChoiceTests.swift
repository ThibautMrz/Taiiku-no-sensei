import Foundation
import Testing

@testable import SenseiCore

struct DayChoiceTests {
    private let id = UUID()

    @Test func aChoiceHoldsUntilTheEndOfItsDay() {
        let choice = DayChoice(id, on: day("2026-12-08").addingTimeInterval(8 * 3600))

        #expect(choice.id(on: day("2026-12-08"), calendar: paris) == id)
        #expect(choice.id(on: day("2026-12-08").addingTimeInterval(86_399), calendar: paris) == id)
    }

    @Test func aChoiceIsForgottenOnAnotherDay() {
        // Less than a minute apart, but on two days.
        let choice = DayChoice(id, on: day("2026-12-09").addingTimeInterval(-30))

        #expect(choice.id(on: day("2026-12-09"), calendar: paris) == nil)
        #expect(choice.id(on: day("2026-12-15"), calendar: paris) == nil)
        #expect(choice.id(on: day("2026-12-07"), calendar: paris) == nil)
    }

    @Test func withoutAChoiceThereIsNothing() {
        #expect(DayChoice().id(on: day("2026-12-08"), calendar: paris) == nil)
        #expect(DayChoice(nil, on: day("2026-12-08")).id(on: day("2026-12-08"), calendar: paris) == nil)
    }
}
