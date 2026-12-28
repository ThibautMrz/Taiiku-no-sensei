import Foundation
import Testing

@testable import SenseiCore

struct StudentCardTextTests {
    private let today = day("2026-12-28")
    private let present = AttendanceMark()
    private let absent = AttendanceMark(status: .absent)
    private let forgot = AttendanceMark(forgotKit: true)
    private let exempt = AttendanceMark(status: .exempt)

    private func text(_ marks: [AttendanceMark]) -> String {
        sequenceTotalsText(
            AttendanceTotals(marks.map { AttendanceEntry(mark: $0, isValidated: true) }))
    }

    @Test func totalsOfASequenceCountEverything() {
        #expect(text([absent]) == "1 absence")
        #expect(text([absent, absent, forgot]) == "2 absences · 1 oubli")
        #expect(text([forgot, forgot, exempt]) == "2 oublis · 1 séance dispensée")
        #expect(text([exempt, exempt]) == "2 séances dispensées")
    }

    @Test func totalsOfASequenceWithoutAnythingAreASentence() {
        #expect(text([]) == "Aucune absence ni oubli.")
        #expect(text([present]) == "Aucune absence ni oubli.")
    }

    @Test func onlyAbsencesAndForgottenKitsAreEvents() {
        #expect(eventText(absent) == "Absence")
        #expect(eventText(forgot) == "Oubli de matériel")
        #expect(eventText(AttendanceMark(status: .exempt, forgotKit: true)) == "Oubli de matériel")
        #expect(eventText(present) == nil)
        #expect(eventText(exempt) == nil)
    }

    @Test func periodHasItsTwoDays() throws {
        let range = try #require(DayRange(start: day("2026-12-08"), end: day("2027-01-01")))
        #expect(periodText(range, today: today, calendar: paris) == "du mar. 8 déc. au ven. 1er janv.")
        #expect(
            periodWords(range, calendar: paris)
                == "du mardi 8 décembre 2026 au vendredi 1er janvier 2027")
    }

    @Test func periodOfOneDay() throws {
        let range = try #require(DayRange(start: day("2026-12-08"), end: day("2026-12-08")))
        #expect(periodText(range, today: today, calendar: paris) == "le mar. 8 déc.")
        #expect(periodWords(range, calendar: paris) == "le mardi 8 décembre 2026")
    }

    @Test func aTextAloneStartsWithACapital() {
        #expect(startingWithCapital("du mar. 8 déc.") == "Du mar. 8 déc.")
        #expect(startingWithCapital("") == "")
    }
}
