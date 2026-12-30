import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A class of three students with sessions on 7, 14, 21 and 28 September.
/// Today is 21 September.
@MainActor
struct BoardSnapshotTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let classe: SchoolClass
    let eleveA: Student
    let eleveB: Student
    let eleveC: Student
    let sequence: TeachingSequence
    let sessions: [ClassSession]

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
        classe = database.schoolClass("2de 4")
        // Not in the order of the names.
        eleveC = database.student("Élève C", in: classe)
        eleveA = database.student("Élève A", in: classe)
        eleveB = database.student("Élève B", in: classe)
        sequence = try database.sequence(
            "Badminton", owner: .schoolClass(classe),
            dates: [
                // Not in the order of the days.
                database.day(9, 14), database.day(9, 7), database.day(9, 21), database.day(9, 28),
            ])
        sessions = sequence.sessionsByDate
    }

    private func snapshot(month: Int = 9, day: Int = 21) throws -> BoardSnapshot {
        BoardSnapshot(sequence: sequence, store: store, today: try database.day(month, day, hour: 11))
    }

    private func row(_ student: Student, in snapshot: BoardSnapshot) throws -> BoardSnapshot.Row {
        try #require(snapshot.rows.first { $0.id == student.id })
    }

    private func exempt(_ student: Student, _ days: ClassSession...) throws {
        let dates = days.map(\.date)
        let range = try #require(DayRange(start: dates.min()!, end: dates.max()!))
        try store.addExemption(range, to: student)
    }

    @Test func aCancelledSessionIsShownAndCountsNowhere() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: sessions[0])
        try store.validate(sessions[0])
        #expect(try !row(eleveA, in: snapshot()).totals.isEmpty)

        try store.setCancelled(true, for: sessions[0])
        let board = try snapshot()

        let cancelled = try #require(board.sessions.first)
        #expect(cancelled.isCancelled && !cancelled.isValidated && !cancelled.isLate)
        let rowA = try row(eleveA, in: board)
        #expect(rowA.totals.isEmpty)
        // The mark stays, to be read and to count again.
        #expect(rowA.cells[0].text == "A" && rowA.cells[0].words == "absent, séance annulée")
        #expect(try row(eleveB, in: board).cells[0].text.isEmpty)
        #expect(board.counts(at: 0) == .init(present: 0, forgottenKits: 0, absent: 0, exempt: 0))

        try store.setCancelled(false, for: sessions[0])
        #expect(try !row(eleveA, in: snapshot()).totals.isEmpty)
        #expect(try snapshot().counts(at: 0).absent == 1)
    }

    // MARK: Columns

    @Test func columnsFollowTheDates() throws {
        let board = try snapshot()

        #expect(board.sessions.map(\.id) == sessions.map(\.id))
        #expect(board.sessions.map(\.number) == [1, 2, 3, 4])
        #expect(board.sessions.map(\.day) == ["07/09", "14/09", "21/09", "28/09"])
        #expect(board.sessions.first?.spokenDay == "7 septembre")
        #expect(board.sessions.first?.fullDay == "lun. 7 sept.")
    }

    @Test func lateAndUpcomingSessionsAreTold() throws {
        try store.validate(sessions[0])
        let board = try snapshot()

        #expect(board.sessions.map(\.isValidated) == [true, false, false, false])
        #expect(board.sessions.map(\.isLate) == [false, true, false, false])
        #expect(board.sessions.map(\.isUpcoming) == [false, false, false, true])
        #expect(board.lateCount == 1)
        #expect(board.oldestLateID == sessions[1].id)
    }

    @Test func theOldestLateSessionComesFirst() throws {
        #expect(try snapshot().lateCount == 2)
        #expect(try snapshot().oldestLateID == sessions[0].id)
        #expect(try snapshot(day: 7).oldestLateID == nil)
    }

    // MARK: Choosing a session

    @Test func todayIsChosenElseTheLatestPastElseTheFirst() throws {
        #expect(try snapshot().defaultSessionID == sessions[2].id)
        #expect(try snapshot(day: 23).defaultSessionID == sessions[2].id)
        #expect(try snapshot(day: 1).defaultSessionID == sessions[0].id)
    }

    @Test func theChosenSessionStaysWhileItExists() throws {
        #expect(try snapshot().selectedIndex(chosen: nil) == 2)
        #expect(try snapshot().selectedIndex(chosen: sessions[0].id) == 0)
        #expect(try snapshot().selectedIndex(chosen: UUID()) == 2)
    }

    @Test func aSessionChosenAnotherDayGivesWayToTheOneOfTheDay() throws {
        let choice = DayChoice(sessions[1].id, on: try database.day(9, 14, hour: 9))
        func selected(on day: Int) throws -> Int? {
            let today = try database.day(9, day, hour: 11)
            return try snapshot(day: day).selectedIndex(
                chosen: choice.id(on: today, calendar: database.calendar))
        }

        #expect(try selected(on: 14) == 1)
        #expect(try selected(on: 21) == 2)
    }

    @Test func fourPreviousSessionsAtMost() throws {
        let board = try snapshot()
        #expect(board.previousIndices(before: 0) == 0..<0)
        #expect(board.previousIndices(before: 3) == 0..<3)
        #expect(board.previousIndices(before: 9) == 5..<9)
    }

    // MARK: Rows

    @Test func rowsAreSortedWithOneCellPerSession() throws {
        let board = try snapshot()

        #expect(board.rows.map(\.name) == ["Élève A", "Élève B", "Élève C"])
        #expect(board.rows.allSatisfy { $0.cells.count == 4 })
        #expect(board.rows.allSatisfy { $0.className == nil })
    }

    @Test func untouchedSessionIsEmptyAndValidatedOneIsTicked() throws {
        #expect(try row(eleveA, in: snapshot()).cells.map(\.text) == ["", "", "", ""])

        try store.validate(sessions[0])

        #expect(try row(eleveA, in: snapshot()).cells.map(\.text) == ["✓", "", "", ""])
    }

    @Test func marksAndTotalsOfEachStudent() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: sessions[0])
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveA, in: sessions[1])
        // Not validated: shown, but not counted.
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: sessions[2])
        try exempt(eleveB, sessions[1], sessions[2])
        try store.setMark(AttendanceMark(status: .exempt, forgotKit: true), for: eleveB, in: sessions[1])
        try store.validate(sessions[0])
        try store.validate(sessions[1])
        let board = try snapshot()

        let first = try row(eleveA, in: board)
        #expect(first.cells.map(\.text) == ["A", "O", "A", ""])
        #expect(first.cells.map(\.isValidated) == [true, true, false, false])
        #expect(first.totals == "1 abs. · 1 oubli")
        #expect(first.totalsWords == "1 absence, 1 oubli")
        let second = try row(eleveB, in: board)
        #expect(second.cells.map(\.text) == ["✓", "D + O", "D", ""])
        #expect(second.totals == "1 oubli · dispense")
        #expect(try row(eleveC, in: board).totals == "")
    }

    @Test func aChangedExemptionMovesTheLetters() throws {
        try exempt(eleveA, sessions[0], sessions[1])
        try store.validate(sessions[0])
        #expect(try row(eleveA, in: snapshot()).cells.map(\.text) == ["D", "D", "", ""])

        let exemption = try #require(eleveA.exemptions?.first)
        let later = try #require(DayRange(start: sessions[1].date, end: sessions[2].date))
        try store.updateExemption(exemption, to: later)

        #expect(try row(eleveA, in: snapshot()).cells.map(\.text) == ["✓", "D", "D", ""])
        #expect(try row(eleveA, in: snapshot()).totals == "")
    }

    @Test func aStudentWhoArrivedLaterWasNotInTheSession() throws {
        try store.validate(sessions[0])
        let late = database.student("Élève D", in: classe)
        try context.save()

        #expect(try row(late, in: snapshot()).cells.map(\.text) == ["–", "", "", ""])
        #expect(try row(late, in: snapshot()).cells[0].mark == nil)
    }

    @Test func archivedStudentWithRecordsIsTold() throws {
        try store.validate(sessions[0])
        try store.setArchived(true, for: eleveB)

        #expect(try row(eleveB, in: snapshot()).isArchived)
        #expect(try !row(eleveA, in: snapshot()).isArchived)
    }

    @Test func groupRowsHaveTheirClass() throws {
        let group = database.group("Natation", students: [eleveA])
        let swimming = try database.sequence(
            "Natation", owner: .group(group), dates: [database.day(9, 8)])

        let board = BoardSnapshot(sequence: swimming, store: store, today: try database.day(9, 8))

        #expect(board.rows.map(\.className) == ["2de 4"])
    }

    /// The snapshot has its own way to the records: it must tell what the store tells.
    @Test func snapshotAgreesWithTheStore() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: sessions[0])
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveC, in: sessions[1])
        try exempt(eleveB, sessions[0], sessions[3])
        try store.validate(sessions[0])
        _ = try store.addStudents(["Élève D"], to: classe)
        try store.validate(sessions[1])
        let board = try snapshot()

        for student in store.rows(for: sequence) {
            let shown = try row(student, in: board)
            #expect(shown.cells.map(\.mark) == sessions.map { store.mark(for: student, in: $0) })
            #expect(shown.totals == totalsText(store.totals(for: student, in: sequence)))
        }
    }

    // MARK: Counters

    @Test func anOpenSessionCountsEveryoneAsPresentAtFirst() throws {
        let counts = try snapshot().counts(at: 0)

        #expect(counts == BoardSnapshot.Counts(present: 3, forgottenKits: 0, absent: 0, exempt: 0))
    }

    @Test func aForgottenKitIsStillPresent() throws {
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveA, in: sessions[0])
        try store.setMark(AttendanceMark(status: .absent), for: eleveB, in: sessions[0])
        try store.setMark(AttendanceMark(status: .exempt), for: eleveC, in: sessions[0])
        let board = try snapshot()

        #expect(
            board.counts(at: 0) == BoardSnapshot.Counts(present: 1, forgottenKits: 1, absent: 1, exempt: 1))
        // Each session has its own.
        #expect(
            board.counts(at: 1) == BoardSnapshot.Counts(present: 3, forgottenKits: 0, absent: 0, exempt: 0))
    }

    @Test func theKitOfAnExemptStudentIsNotAmongThePresent() throws {
        try store.setMark(AttendanceMark(status: .exempt, forgotKit: true), for: eleveA, in: sessions[0])

        #expect(
            try snapshot().counts(at: 0)
                == BoardSnapshot.Counts(present: 2, forgottenKits: 0, absent: 0, exempt: 1))
    }

    @Test func aStudentWhoWasNotInTheSessionIsNotCounted() throws {
        try store.validate(sessions[0])
        _ = try store.addStudents(["Élève D"], to: classe)
        let board = try snapshot()

        #expect(board.counts(at: 0).present == 3)
        #expect(board.counts(at: 1).present == 4)
    }

    /// An archived student and one removed from a group stay in the rows for their
    /// records, but nobody expects them in a session still to validate.
    @Test func aStudentWhoLeftIsNotCountedInADraft() throws {
        let group = database.group("Natation", students: [eleveA, eleveC])
        let swimming = try database.sequence(
            "Natation", owner: .group(group), dates: [database.day(9, 8), database.day(9, 15)])
        let inGroup = swimming.sessionsByDate
        try store.validate(sessions[0])
        try store.validate(inGroup[0])
        try store.setArchived(true, for: eleveB)
        group.students = [eleveA]
        try context.save()

        let board = try snapshot()
        #expect(board.rows.count == 3)
        #expect(board.counts(at: 0).present == 3)
        #expect(board.counts(at: 1).present == 2)
        #expect(try row(eleveB, in: board).cells.map(\.mark) == [AttendanceMark(), nil, nil, nil])
        #expect(store.mark(for: eleveB, in: sessions[1]) == nil)
        // The sessions held without them are not told one by one.
        #expect(board.history(of: try row(eleveB, in: board), except: 1).map(\.word) == ["Présent"])

        let swim = BoardSnapshot(sequence: swimming, store: store, today: try database.day(9, 15))
        #expect(swim.rows.count == 2)
        #expect(swim.counts(at: 0).present == 2)
        #expect(swim.counts(at: 1).present == 1)
        #expect(store.mark(for: eleveC, in: inGroup[1]) == nil)

        // The number stays the same once the session is validated.
        try store.validate(sessions[1])
        #expect(try snapshot().counts(at: 1).present == 2)
    }

    @Test func aStudentWhoLeftCanStillBeMarkedInADraft() throws {
        try store.validate(sessions[0])
        try store.setArchived(true, for: eleveB)

        try store.toggleAbsence(for: eleveB, in: sessions[1])
        #expect(store.mark(for: eleveB, in: sessions[1])?.status == .absent)
        #expect(try snapshot().counts(at: 1).absent == 1)
        try store.toggleAbsence(for: eleveB, in: sessions[1])
        #expect(store.mark(for: eleveB, in: sessions[1]) == nil)
        // "Present" is really written: nothing else would tell it.
        try store.setStatus(.absent, for: eleveB, in: sessions[1])
        try store.setStatus(.present, for: eleveB, in: sessions[1])
        #expect(store.mark(for: eleveB, in: sessions[1]) == AttendanceMark())
        #expect(try snapshot().counts(at: 1).present == 3)
    }

    // MARK: The other sessions of a student

    @Test func theHistoryStartsWithTheMostRecent() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: sessions[0])
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveA, in: sessions[2])
        try store.validate(sessions[0])
        try store.validate(sessions[1])
        let board = try snapshot()

        let history = board.history(of: try row(eleveA, in: board), except: 1)
        #expect(history.map(\.word) == ["Oubli", "Absent"])
        #expect(history.map(\.session.spokenDay) == ["21 septembre", "7 septembre"])
        #expect(history.map(\.cell.isValidated) == [false, true])
        // The presence of a validated session is told, not that of an open one.
        #expect(
            board.history(of: try row(eleveB, in: board), except: 3).map(\.word) == ["Présent", "Présent"])
        #expect(board.history(of: try row(eleveB, in: board), except: 0).map(\.session.number) == [2])
    }

    @Test func theHistoryTellsWhereTheStudentWasNotInTheSession() throws {
        try store.validate(sessions[0])
        let late = try #require(try store.addStudents(["Élève D"], to: classe).first)
        let board = try snapshot()

        #expect(board.history(of: try row(late, in: board), except: 2).map(\.word) == ["Non inscrit"])
    }

    // MARK: The two buttons

    @Test func absentTwiceGivesBackPresent() throws {
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0])?.status == .absent)
        #expect(!context.hasChanges)

        try store.toggleAbsence(for: eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())
        #expect(!context.hasChanges)
    }

    @Test func absentTwiceGivesBackExemptOnADayOfExemption() throws {
        try exempt(eleveA, sessions[0])

        try store.toggleAbsence(for: eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0])?.status == .absent)
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0])?.status == .exempt)
    }

    @Test func aMarkSetThenUndoneFollowsALaterExemption() throws {
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])
        try store.toggleKit(for: eleveC, in: sessions[0])
        try store.validate(sessions[0])
        for student in [eleveA, eleveB, eleveC] { try exempt(student, sessions[0]) }

        #expect(store.mark(for: eleveA, in: sessions[0])?.status == .exempt)
        #expect(store.mark(for: eleveB, in: sessions[0])?.status == .exempt)
        #expect(store.mark(for: eleveC, in: sessions[0]) == AttendanceMark(forgotKit: true))
    }

    @Test func forgottenKitKeepsTheExemptionAndNeedsAStudentWhoIsThere() throws {
        try exempt(eleveA, sessions[0])
        try store.toggleKit(for: eleveA, in: sessions[0])
        #expect(
            store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(status: .exempt, forgotKit: true))

        try store.toggleAbsence(for: eleveB, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])
        #expect(store.mark(for: eleveB, in: sessions[0]) == AttendanceMark(status: .absent))
    }

    @Test func undoneTapLeavesNoRecordInAnOpenSession() throws {
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect((sessions[0].attendances ?? []).isEmpty)
        #expect(!context.hasChanges)
    }

    @Test func undoneTapGivesBackNotInTheSession() throws {
        try store.validate(sessions[0])
        let late = try #require(try store.addStudents(["Élève D"], to: classe).first)

        try store.toggleAbsence(for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0])?.status == .absent)
        try store.toggleAbsence(for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == nil)
        try store.toggleKit(for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == AttendanceMark(forgotKit: true))
        // From one button to the other, then back.
        try store.toggleAbsence(for: late, in: sessions[0])
        try store.toggleAbsence(for: late, in: sessions[0])

        #expect(store.mark(for: late, in: sessions[0]) == nil)
        #expect(sessions[0].attendances?.count == 3)
        #expect(!context.hasChanges)
    }

    @Test func undoneTapKeepsTheRecordOfAStudentWhoWasInTheSession() throws {
        // One marked before the validation, the other after.
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        try store.validate(sessions[0])
        try store.toggleAbsence(for: eleveA, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])
        try store.toggleKit(for: eleveB, in: sessions[0])

        #expect(sessions[0].attendances?.count == 3)
        #expect(sessions[0].attendances?.allSatisfy { !$0.isManual } == true)
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())
        #expect(store.mark(for: eleveB, in: sessions[0]) == AttendanceMark())
    }

    @Test func presentChosenByHandStaysAfterAnUndoneTap() throws {
        try store.validate(sessions[0])
        let late = try #require(try store.addStudents(["Élève D"], to: classe).first)

        try store.setMark(AttendanceMark(), for: late, in: sessions[0])
        try store.toggleAbsence(for: late, in: sessions[0])
        try store.toggleAbsence(for: late, in: sessions[0])

        #expect(store.mark(for: late, in: sessions[0]) == AttendanceMark())
    }

    // MARK: A state chosen in the inspector or with the long press

    @Test func absentCorrectedWithPresentFollowsALaterExemption() throws {
        // One corrected before the validation, the other after.
        try store.setStatus(.absent, for: eleveA, in: sessions[0])
        try store.setStatus(.present, for: eleveA, in: sessions[0])
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        try store.validate(sessions[0])
        try store.toggleAbsence(for: eleveB, in: sessions[0])
        try store.setStatus(.present, for: eleveB, in: sessions[0])
        // Already present: choosing it again writes nothing by hand.
        try store.setStatus(.present, for: eleveC, in: sessions[0])
        #expect(sessions[0].attendances?.count == 3)
        for student in [eleveA, eleveB, eleveC] { try exempt(student, sessions[0]) }

        for student in [eleveA, eleveB, eleveC] {
            #expect(try row(student, in: snapshot()).cells[0].text == "D")
            #expect(store.totals(for: student, in: sequence).exemptions == 1)
        }
    }

    @Test func presentOnADayOfExemptionStaysAMarkByHand() throws {
        try exempt(eleveA, sessions[0])
        try store.setStatus(.present, for: eleveA, in: sessions[0])
        try store.validate(sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())

        // Back to the exemption: it follows it again.
        try store.setStatus(.exempt, for: eleveA, in: sessions[0])
        try store.delete(try #require(eleveA.exemptions?.first))
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())
        #expect(store.totals(for: eleveA, in: sequence).exemptions == 0)
    }

    @Test func aChosenStateKeepsTheForgottenKit() throws {
        try store.toggleKit(for: eleveA, in: sessions[0])
        try store.setStatus(.exempt, for: eleveA, in: sessions[0])
        #expect(
            store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(status: .exempt, forgotKit: true))
        try store.setStatus(.present, for: eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(forgotKit: true))
    }

    /// A wrong long press on "–" can be undone.
    @Test func aStateChosenForAStudentWhoWasNotThereCanBeUndone() throws {
        try store.validate(sessions[0])
        let late = try #require(try store.addStudents(["Élève D"], to: classe).first)

        try store.setStatus(.absent, for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0])?.status == .absent)
        try store.toggleAbsence(for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == nil)

        // "Present" adds them for good, until the kit is tapped twice.
        try store.setStatus(.present, for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == AttendanceMark())
        try store.toggleKit(for: late, in: sessions[0])
        try store.toggleKit(for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == nil)
        #expect(sessions[0].attendances?.count == 3)
    }

    // MARK: The mark before "Absent"

    /// Taps "Absent" twice, as on the board.
    private func tapAbsentTwice(_ student: Student, in session: ClassSession) throws {
        var memory = MarkMemory()
        try store.toggleAbsence(for: student, in: session, memory: &memory)
        #expect(store.mark(for: student, in: session) == AttendanceMark(status: .absent))
        try store.toggleAbsence(for: student, in: session, memory: &memory)
        #expect(memory == MarkMemory())
        #expect(!context.hasChanges)
    }

    @Test func absentTwiceGivesBackTheForgottenKit() throws {
        try store.toggleKit(for: eleveA, in: sessions[0])
        try tapAbsentTwice(eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(forgotKit: true))

        // The same once the session is validated.
        try store.validate(sessions[0])
        try tapAbsentTwice(eleveA, in: sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(forgotKit: true))
    }

    @Test func absentTwiceGivesBackAMarkSetByHand() throws {
        try exempt(eleveB, sessions[0])
        try store.setMark(AttendanceMark(status: .exempt), for: eleveA, in: sessions[0])
        try store.setMark(AttendanceMark(), for: eleveB, in: sessions[0])

        for _ in ["open", "validated"] {
            try tapAbsentTwice(eleveA, in: sessions[0])
            try tapAbsentTwice(eleveB, in: sessions[0])
            #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(status: .exempt))
            #expect(store.mark(for: eleveB, in: sessions[0]) == AttendanceMark())
            try store.validate(sessions[0])
        }
        #expect(sessions[0].attendances?.filter(\.isManual).count == 2)
    }

    @Test func absentTwiceWithoutARecordLeavesNone() throws {
        try tapAbsentTwice(eleveA, in: sessions[0])

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())
    }

    @Test func absentTwiceGivesBackTheMarkOfALateAddition() throws {
        try store.validate(sessions[0])
        let late = try #require(try store.addStudents(["Élève D"], to: classe).first)
        try store.toggleKit(for: late, in: sessions[0])

        try tapAbsentTwice(late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == AttendanceMark(forgotKit: true))
        // Still an addition: undone, the student was not in the session.
        try store.toggleKit(for: late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == nil)
        try tapAbsentTwice(late, in: sessions[0])
        #expect(store.mark(for: late, in: sessions[0]) == nil)
    }

    @Test func absentTwiceKeepsARecordOfTheValidation() throws {
        try store.validate(sessions[0])
        try tapAbsentTwice(eleveA, in: sessions[0])

        #expect(sessions[0].attendances?.count == 3)
        #expect(sessions[0].attendances?.allSatisfy { !$0.isManual } == true)
        try exempt(eleveA, sessions[0])
        #expect(store.mark(for: eleveA, in: sessions[0])?.status == .exempt)
    }

    @Test func aValidationBetweenTheTwoTapsKeepsTheStudentInTheSession() throws {
        var memory = MarkMemory()
        try store.toggleKit(for: eleveB, in: sessions[0])
        try store.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)
        try store.toggleAbsence(for: eleveB, in: sessions[0], memory: &memory)
        try store.validate(sessions[0])
        try store.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)
        try store.toggleAbsence(for: eleveB, in: sessions[0], memory: &memory)

        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())
        #expect(store.mark(for: eleveB, in: sessions[0]) == AttendanceMark(forgotKit: true))
        #expect(sessions[0].attendances?.count == 3)
    }

    /// As after a relaunch, or a state chosen with the long press.
    @Test func withoutAMemoryTheDefaultMarkComesBack() throws {
        var memory = MarkMemory()
        try store.toggleKit(for: eleveA, in: sessions[0])
        try store.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)
        memory.forget(eleveA.id, in: sessions[0].id)
        try store.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)

        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark())
    }

    /// Taps "Absent" for the first student in the first session.
    private func tapFails(on failing: SenseiStore, memory: inout MarkMemory) -> Bool {
        do {
            try failing.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)
            return false
        } catch {
            return error is SaveFailure
        }
    }

    @Test func aFailedTapLeavesTheMemoryAsItWas() throws {
        let failing = SenseiStore(context: context, calendar: database.calendar) { _ in
            throw SaveFailure()
        }
        var memory = MarkMemory()
        try store.toggleKit(for: eleveA, in: sessions[0])

        let firstFailed = tapFails(on: failing, memory: &memory)
        #expect(firstFailed)
        #expect(memory == MarkMemory())
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(forgotKit: true))

        try store.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)
        let secondFailed = tapFails(on: failing, memory: &memory)
        #expect(secondFailed)
        #expect(store.mark(for: eleveA, in: sessions[0])?.status == .absent)
        // The second tap works once the save does.
        try store.toggleAbsence(for: eleveA, in: sessions[0], memory: &memory)
        #expect(store.mark(for: eleveA, in: sessions[0]) == AttendanceMark(forgotKit: true))
    }

    private struct SaveFailure: Error {}

    @Test func failedToggleLeavesTheBoardAsItWas() throws {
        let failing = SenseiStore(context: context, calendar: database.calendar) { _ in
            throw SaveFailure()
        }
        try store.toggleAbsence(for: eleveA, in: sessions[2])
        try store.toggleAbsence(for: eleveC, in: sessions[1])
        try store.validate(sessions[1])
        let before = try snapshot()

        // One record deleted, one changed, one new, one validation.
        #expect(throws: SaveFailure.self) { try failing.toggleAbsence(for: eleveA, in: sessions[2]) }
        #expect(throws: SaveFailure.self) { try failing.toggleAbsence(for: eleveC, in: sessions[1]) }
        #expect(throws: SaveFailure.self) { try failing.toggleKit(for: eleveB, in: sessions[2]) }
        #expect(throws: SaveFailure.self) { try failing.validate(sessions[2]) }

        #expect(try snapshot() == before)
        #expect(!context.hasChanges)
    }
}
