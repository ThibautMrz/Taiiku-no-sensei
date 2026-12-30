import Foundation
import Testing

@testable import SenseiCore

struct BoardTextTests {
    private let present = AttendanceMark()
    private let absent = AttendanceMark(status: .absent)
    private let forgot = AttendanceMark(forgotKit: true)
    private let exempt = AttendanceMark(status: .exempt)
    private let exemptWithoutKit = AttendanceMark(status: .exempt, forgotKit: true)

    private func totals(_ marks: [AttendanceMark]) -> AttendanceTotals {
        AttendanceTotals(marks.map { AttendanceEntry(mark: $0, isValidated: true) })
    }

    // MARK: Cells

    @Test func validatedSessionShowsEveryMark() {
        #expect(cellText(present, isValidated: true) == "✓")
        #expect(cellText(absent, isValidated: true) == "A")
        #expect(cellText(forgot, isValidated: true) == "O")
        #expect(cellText(exempt, isValidated: true) == "D")
        #expect(cellText(exemptWithoutKit, isValidated: true) == "D + O")
        #expect(cellText(nil, isValidated: true) == "–")
    }

    @Test func openSessionNeverShowsADefaultPresence() {
        #expect(cellText(present, isValidated: false) == "")
        #expect(cellText(absent, isValidated: false) == "A")
        #expect(cellText(forgot, isValidated: false) == "O")
        #expect(cellText(exempt, isValidated: false) == "D")
    }

    @Test func aMarkHasAWord() {
        #expect(markWord(present) == "Présent")
        #expect(markWord(absent) == "Absent")
        #expect(markWord(forgot) == "Oubli")
        #expect(markWord(exempt) == "Dispensé")
        #expect(markWord(exemptWithoutKit) == "Dispensé + oubli")
        #expect(markWord(nil) == "Non inscrit")
    }

    @Test func theForgottenKitsOfThePresentStudentsAreTold() {
        #expect(presentKitsText(0) == nil)
        #expect(presentKitsText(1) == "dont 1 oubli")
        #expect(presentKitsText(3) == "dont 3 oublis")
    }

    @Test func cellsAreReadInWords() {
        #expect(cellWords(present, isValidated: true) == "présent")
        #expect(cellWords(absent, isValidated: true) == "absent")
        #expect(cellWords(forgot, isValidated: true) == "présent, oubli de matériel")
        #expect(cellWords(exempt, isValidated: true) == "dispensé")
        #expect(cellWords(exemptWithoutKit, isValidated: true) == "dispensé, oubli de matériel")
        #expect(cellWords(nil, isValidated: true) == "non inscrit")
        #expect(cellWords(present, isValidated: false) == "séance non validée")
        #expect(cellWords(absent, isValidated: false) == "absent, séance non validée")
        #expect(cellWords(present, isValidated: true, isCancelled: true) == "séance annulée")
        #expect(cellWords(absent, isValidated: true, isCancelled: true) == "absent, séance annulée")
    }

    // MARK: Totals

    @Test func totalsAreShort() {
        #expect(totalsText(totals([present])) == "")
        #expect(totalsText(totals([absent])) == "1 abs.")
        #expect(totalsText(totals([absent, absent, forgot])) == "2 abs. · 1 oubli")
        #expect(totalsText(totals([forgot, forgot])) == "2 oublis")
        #expect(totalsText(totals([exempt, exempt])) == "dispense")
        #expect(totalsText(totals([absent, exemptWithoutKit])) == "1 abs. · 1 oubli · dispense")
    }

    @Test func totalsHaveAShortVersion() {
        #expect(totalsLetters(totals([present])) == "")
        #expect(totalsLetters(totals([absent, absent, forgot])) == "2 A · 1 O")
        #expect(totalsLetters(totals([absent, exemptWithoutKit])) == "1 A · 1 O · D")
        #expect(totalsLetters(totals([exempt, exempt])) == "D")
    }

    @Test func totalsAreReadInWords() {
        #expect(totalsWords(totals([present])) == "aucune absence, aucun oubli")
        #expect(totalsWords(totals([absent])) == "1 absence")
        #expect(totalsWords(totals([absent, absent, forgot, exempt])) == "2 absences, 1 oubli, dispense")
    }

    // MARK: Sessions

    @Test func sessionsToValidateFollowTheirNumber() {
        #expect(sessionsToValidateText(0) == "Aucune séance à valider")
        #expect(sessionsToValidateText(1) == "1 séance à valider")
        #expect(sessionsToValidateText(3) == "3 séances à valider")
    }

    @Test func dayOfAColumn() {
        #expect(numericDayText(day("2026-12-08"), calendar: paris) == "08/12")
        #expect(numericDayText(day("2027-01-12"), calendar: paris) == "12/01")
        #expect(spokenDayText(day("2026-12-08"), calendar: paris) == "8 décembre")
        #expect(spokenDayText(day("2026-12-01"), calendar: paris) == "1er décembre")
        #expect(spokenDayText(day("2026-12-11"), calendar: paris) == "11 décembre")
    }
}
