import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A class of one student with a badminton sequence on 7 and 14 September, and a
/// volleyball one on 5 and 12 October.
@MainActor
struct SequenceStoreTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let classe: SchoolClass
    let eleveA: Student
    let badminton: TeachingSequence
    let volley: TeachingSequence
    let session1: ClassSession
    let session2: ClassSession

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
        classe = database.schoolClass("2de 4")
        eleveA = database.student("Élève A", in: classe)
        badminton = try database.sequence(
            "Badminton", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 14)])
        volley = try database.sequence(
            "Cycle 2", activity: "Volley-ball", owner: .schoolClass(classe),
            dates: [database.day(10, 5), database.day(10, 12)])
        session1 = try #require(badminton.sessionsByDate.first)
        session2 = try #require(badminton.sessionsByDate.last)
    }

    private struct SaveFailure: Error {}

    private var failingStore: SenseiStore {
        SenseiStore(context: context, calendar: database.calendar) { _ in throw SaveFailure() }
    }

    private var days: [Date] {
        badminton.sessionsByDate.map(\.date)
    }

    // MARK: Texts

    @Test func textsAreTrimmedAndSaved() throws {
        try store.updateTexts(of: badminton, title: " Cycle 1 ", activity: " Bad ", objective: " Viser\n")

        #expect(badminton.title == "Cycle 1")
        #expect(badminton.activity == "Bad")
        #expect(badminton.objective == "Viser")
        #expect(!context.hasChanges)
    }

    @Test func anOverlapNamesTheActivityLikeTheHeader() throws {
        try store.updateTexts(of: badminton, title: "Cycle 1", activity: "Badminton", objective: "")

        #expect(throws: StoreError.overlap(activity: "Badminton", end: try database.day(9, 14))) {
            _ = try store.createSequence(
                title: "", activity: "Danse", objective: "", start: database.day(9, 1), sessionCount: 2,
                owner: .schoolClass(classe))
        }
    }

    // MARK: Adding a session

    @Test func addedSessionIsAtStartOfDayAndTheSequenceStartsOnTheFirstOne() throws {
        try store.addSession(on: database.day(9, 1, hour: 15), to: badminton)

        #expect(days == [try database.day(9, 1), try database.day(9, 7), try database.day(9, 14)])
        #expect(badminton.startDate == (try database.day(9, 1)))
        #expect(!context.hasChanges)
    }

    @Test func aWeekAfterTheLastSessionIsProposed() throws {
        #expect(store.proposedSessionDate(for: badminton) == (try database.day(9, 21)))
    }

    @Test func twoSessionsCannotBeOnTheSameDay() throws {
        #expect(throws: StoreError.duplicateDay(try database.day(9, 14))) {
            try store.addSession(on: database.day(9, 14, hour: 18), to: badminton)
        }
        #expect(throws: StoreError.duplicateDay(try database.day(9, 14))) {
            try store.move(session1, to: database.day(9, 14))
        }
        #expect(days == [try database.day(9, 7), try database.day(9, 14)])
    }

    @Test func aSessionCannotEnterAnotherSequence() throws {
        let refusal = StoreError.overlap(activity: "Volley-ball", end: try database.day(10, 12))

        #expect(throws: refusal) { try store.addSession(on: database.day(10, 5), to: badminton) }
        // Past the other sequence: the range of this one would contain it.
        #expect(throws: refusal) { try store.addSession(on: database.day(10, 19), to: badminton) }
        #expect(throws: refusal) { try store.move(session2, to: database.day(10, 6)) }

        #expect(days == [try database.day(9, 7), try database.day(9, 14)])
        #expect(!context.hasChanges)
    }

    @Test func aGroupSequenceDoesNotCountForTheClass() throws {
        let group = database.group("Natation", students: [eleveA])
        _ = try database.sequence("Natation", owner: .group(group), dates: [database.day(9, 21)])

        try store.addSession(on: database.day(9, 21), to: badminton)

        #expect(days.count == 3)
    }

    // MARK: Moving a session

    @Test func movingTheFirstSessionMovesTheStartOfTheSequence() throws {
        try store.move(session1, to: database.day(9, 9, hour: 11))

        #expect(session1.date == (try database.day(9, 9)))
        #expect(badminton.startDate == (try database.day(9, 9)))
        try store.move(session1, to: database.day(9, 21))
        #expect(badminton.startDate == (try database.day(9, 14)))
        #expect(!context.hasChanges)
    }

    @Test func movedValidatedSessionKeepsManualMarksAndFollowsExemptionsOtherwise() throws {
        let eleveB = database.student("Élève B", in: classe)
        let range = try #require(DayRange(start: database.day(9, 9), end: database.day(9, 9)))
        try store.addExemption(range, to: eleveA)
        try store.addExemption(range, to: eleveB)
        try store.setMark(AttendanceMark(status: .absent), for: eleveB, in: session1)
        try store.validate(session1)

        try store.move(session1, to: database.day(9, 9))

        #expect(session1.isValidated)
        #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
        #expect(store.mark(for: eleveB, in: session1)?.status == .absent)
    }

    // MARK: Deleting

    @Test func deletingASessionRemovesItsRecords() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        try store.validate(session1)

        try store.delete(session1)

        #expect(days == [try database.day(9, 14)])
        #expect(badminton.startDate == (try database.day(9, 14)))
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<ClassSession>()) == 3)
        #expect(store.totals(for: eleveA, in: nil).absences == 0)
        #expect(!context.hasChanges)
    }

    @Test func theLastSessionStays() throws {
        try store.delete(session1)

        #expect(throws: StoreError.noSessions) { try store.delete(session2) }
        #expect(days == [try database.day(9, 14)])
    }

    @Test func deletingASequenceRemovesItsSessionsAndRecordsOnly() throws {
        try store.validate(session1)

        try store.delete(badminton)

        #expect(classe.sequences?.map(\.id) == [volley.id])
        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ClassSession>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 1)
        #expect(!context.hasChanges)
    }

    // MARK: Failed saves

    @Test func failedTextChangeRestoresTheTexts() throws {
        #expect(throws: SaveFailure.self) {
            try failingStore.updateTexts(of: badminton, title: "A", activity: "B", objective: "C")
        }

        #expect(badminton.title == "Badminton")
        #expect(badminton.activity == "Badminton")
        #expect(badminton.objective == "")
        #expect(!context.hasChanges)
    }

    @Test func failedAddOrMoveLeavesTheDatesAsTheyWere() throws {
        #expect(throws: SaveFailure.self) {
            try failingStore.addSession(on: database.day(9, 1), to: badminton)
        }
        #expect(throws: SaveFailure.self) {
            try failingStore.move(session1, to: database.day(9, 1))
        }

        #expect(days == [try database.day(9, 7), try database.day(9, 14)])
        #expect(badminton.startDate == (try database.day(9, 7)))
        #expect(!context.hasChanges)
    }

    @Test func failedSessionDeletionKeepsTheSession() throws {
        try store.validate(session1)

        #expect(throws: SaveFailure.self) { try failingStore.delete(session1) }

        #expect(days == [try database.day(9, 7), try database.day(9, 14)])
        #expect(badminton.startDate == (try database.day(9, 7)))
        #expect(session1.attendances?.count == 1)
        #expect(!context.hasChanges)
    }

    @Test func failedSequenceDeletionKeepsTheSequence() throws {
        try store.validate(session1)

        #expect(throws: SaveFailure.self) { try failingStore.delete(badminton) }

        #expect(badminton.schoolClass?.id == classe.id)
        #expect(classe.sequences?.count == 2)
        #expect(days.count == 2)
        #expect(session1.attendances?.count == 1)
        #expect(!context.hasChanges)
    }

    // MARK: Current sequence

    @Test func currentSequenceIsTheOneOfTheDayElseTheLastFinished() throws {
        let sequences = [volley, badminton]

        func current(_ month: Int, _ day: Int) throws -> UUID? {
            sequences.current(on: try database.day(month, day), calendar: database.calendar)?.id
        }
        #expect(try current(9, 10) == badminton.id)
        #expect(try current(9, 30) == badminton.id)
        #expect(try current(10, 5) == volley.id)
        #expect(try current(9, 1) == badminton.id)
        #expect([TeachingSequence]().current(on: Date(), calendar: database.calendar) == nil)
    }
}
