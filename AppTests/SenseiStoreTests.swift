import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A class of two students with a sequence on 7 and 14 September.
@MainActor
struct SenseiStoreTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let classe: SchoolClass
    let eleveA: Student
    let eleveB: Student
    let classSequence: TeachingSequence
    let session1: ClassSession
    let session2: ClassSession

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
        classe = database.schoolClass("2de 4")
        eleveA = database.student("Élève A", in: classe)
        eleveB = database.student("Élève B", in: classe)
        classSequence = try database.sequence(
            "Badminton", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 14)])
        session1 = try #require(classSequence.sessionsByDate.first)
        session2 = try #require(classSequence.sessionsByDate.last)
    }

    // MARK: Students

    @Test func addedStudentsJoinTheClassAndNamesakesAreKept() throws {
        let added = try store.addStudents(["Élève Z", "Élève Z"], to: classe)

        #expect(added.map(\.fullName) == ["Élève Z", "Élève Z"])
        #expect(Set(added.map(\.id)).count == 2)
        #expect(classe.students?.count == 4)
        #expect(!context.hasChanges)
    }

    @Test func rowsAreInNaturalOrderAndNamesakesKeepTheirPlace() throws {
        let other = database.schoolClass("2de 5")
        let ten = database.student("Élève 10", in: other)
        let nine = database.student("Élève 9", in: other)
        let twins = [database.student("Élève 2", in: other), database.student("Élève 2", in: other)]
        let sequence = try database.sequence(
            "Danse", owner: .schoolClass(other), dates: [database.day(9, 7)])

        let expected = twins.sorted { $0.id.uuidString < $1.id.uuidString } + [nine, ten]
        #expect(store.rows(for: sequence).map(\.id) == expected.map(\.id))
    }

    @Test func archivedStudentKeepsHistory() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        try store.validate(session1)
        eleveA.isArchived = true
        let gone = database.student("Élève C", in: classe)
        gone.isArchived = true
        try context.save()

        #expect(store.rows(for: classSequence).map(\.fullName) == ["Élève A", "Élève B"])
        #expect(store.mark(for: eleveA, in: session1)?.status == .absent)
        #expect(store.totals(for: eleveA, in: classSequence).absences == 1)
    }

    @Test func rowsOfAGroupSequenceAreTheGroupStudents() throws {
        let group = database.group("Groupe badminton", students: [eleveB])
        let sequence = try database.sequence("Volley", owner: .group(group), dates: [database.day(9, 8)])

        #expect(store.rows(for: sequence).map(\.fullName) == ["Élève B"])
    }

    @Test func studentRemovedFromAGroupStaysListedWhenTheyHaveARecord() throws {
        let group = database.group("Groupe badminton", students: [eleveA, eleveB])
        let sequence = try database.sequence("Volley", owner: .group(group), dates: [database.day(9, 8)])
        let session = try #require(sequence.sessionsByDate.first)
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session)

        group.students = []
        try context.save()

        // Élève B has no record there.
        #expect(store.rows(for: sequence).map(\.fullName) == ["Élève A"])
        #expect(store.mark(for: eleveA, in: session)?.status == .absent)
    }

    @Test func studentMovedToAnotherClassStaysListedWhenTheyHaveARecord() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)

        let other = database.schoolClass("2de 5")
        eleveA.schoolClass = other
        eleveB.schoolClass = other
        try context.save()

        #expect(store.rows(for: classSequence).map(\.fullName) == ["Élève A"])
    }

    @Test func memberWithSeveralRecordsIsListedOnce() throws {
        try store.validate(session1)
        try store.validate(session2)

        #expect(store.rows(for: classSequence).map(\.fullName) == ["Élève A", "Élève B"])
    }

    @Test func validateDoesNotRecordARemovedStudentListedForAnOldRecord() throws {
        let group = database.group("Groupe badminton", students: [eleveA, eleveB])
        let sequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8), database.day(9, 15)])
        let first = try #require(sequence.sessionsByDate.first)
        let second = try #require(sequence.sessionsByDate.last)
        try store.validate(first)

        group.students = [eleveB]
        try context.save()
        try store.validate(second)

        #expect(store.rows(for: sequence).map(\.fullName) == ["Élève A", "Élève B"])
        #expect(store.mark(for: eleveA, in: second) == nil)
        #expect(second.attendances?.compactMap { $0.student?.fullName } == ["Élève B"])
    }

    // MARK: Marks

    @Test func openSessionShowsTheDefaultMark() throws {
        #expect(store.mark(for: eleveA, in: session1) == AttendanceMark())
        try store.addExemption(try #require(DayRange(start: session1.date, end: session1.date)), to: eleveA)
        #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
        #expect(store.mark(for: eleveA, in: session2)?.status == .present)
    }

    @Test func setMarkIsSavedAndReplacesTheEarlierMark() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveA, in: session1)

        #expect(store.mark(for: eleveA, in: session1) == AttendanceMark(forgotKit: true))
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 1)
        #expect(try context.fetch(FetchDescriptor<Attendance>()).first?.isManual == true)
        #expect(!context.hasChanges)
    }

    @Test func validateRecordsEveryActiveStudentWithoutAMark() throws {
        let archived = database.student("Élève C", in: classe)
        archived.isArchived = true
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)

        try store.validate(session1)

        #expect(session1.isValidated)
        let records = try context.fetch(FetchDescriptor<Attendance>())
        #expect(records.count == 2)
        #expect(records.first { $0.student?.id == eleveA.id }?.isManual == true)
        #expect(records.first { $0.student?.id == eleveB.id }?.isManual == false)
        #expect(store.mark(for: archived, in: session1) == nil)
        #expect(!context.hasChanges)
    }

    @Test func lateStudentHasNoMarkInValidatedSession() throws {
        try store.validate(session1)
        let late = try #require(try store.addStudents(["Élève Z"], to: classe).first)
        #expect(store.mark(for: late, in: session1) == nil)
        #expect(store.mark(for: late, in: session2) == AttendanceMark())
    }

    @Test func validatingAgainDoesNotMarkALateStudent() throws {
        try store.validate(session1)
        let late = database.student("Élève Z", in: classe)

        try store.validate(session1)

        #expect(session1.isValidated)
        #expect(store.mark(for: late, in: session1) == nil)
    }

    @Test func setMarkInAValidatedSessionRecordsALateOrArchivedStudent() throws {
        eleveB.isArchived = true
        try store.validate(session1)
        let late = database.student("Élève Z", in: classe)

        try store.setMark(AttendanceMark(status: .absent), for: late, in: session1)
        try store.setMark(AttendanceMark(status: .absent), for: eleveB, in: session1)

        #expect(store.mark(for: late, in: session1)?.status == .absent)
        #expect(store.mark(for: eleveB, in: session1)?.status == .absent)
        #expect(store.totals(for: late, in: nil).absences == 1)
    }

    // MARK: Exemptions

    @Test func lateExemptionFixesValidatedSessionButKeepsManualMark() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveB, in: session1)
        try store.validate(session1)
        let range = try #require(DayRange(start: session1.date, end: session1.date))
        try store.addExemption(range, to: eleveA)
        try store.addExemption(range, to: eleveB)
        #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
        #expect(store.mark(for: eleveB, in: session1)?.status == .absent)
        #expect(store.totals(for: eleveA, in: classSequence).exemptions == 1)
        #expect(!context.hasChanges)
    }

    @Test func changingOrDeletingAnExemptionCorrectsAValidatedSession() throws {
        let first = try #require(DayRange(start: session1.date, end: session1.date))
        let second = try #require(DayRange(start: session2.date, end: session2.date))
        try store.addExemption(first, to: eleveA)
        try store.validate(session1)
        #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
        let exemption = try #require(eleveA.exemptions?.first)

        try store.updateExemption(exemption, to: second)
        #expect(store.mark(for: eleveA, in: session1)?.status == .present)
        #expect(store.mark(for: eleveA, in: session2)?.status == .exempt)
        #expect(!context.hasChanges)

        try store.updateExemption(exemption, to: first)
        try store.delete(exemption)
        #expect(store.mark(for: eleveA, in: session1)?.status == .present)
        #expect(store.totals(for: eleveA, in: nil).exemptions == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exemption>()) == 0)
        #expect(!context.hasChanges)
    }

    @Test func exemptionDatesAreStoredAsStartOfDay() throws {
        let range = try #require(
            DayRange(start: database.day(9, 7, hour: 15), end: database.day(9, 14, hour: 9)))

        try store.addExemption(range, to: eleveA)

        let exemption = try #require(eleveA.exemptions?.first)
        #expect(exemption.startDate == (try database.day(9, 7)))
        #expect(exemption.endDate == (try database.day(9, 14)))
    }

    // MARK: Totals

    @Test func yearTotalsAddClassAndGroup() throws {
        let group = database.group("Groupe badminton", students: [eleveA])
        let groupSequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8)])
        let groupSession = try #require(groupSequence.sessionsByDate.first)
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: groupSession)
        try store.validate(session1)
        try store.validate(groupSession)

        #expect(store.totals(for: eleveA, in: classSequence).absences == 1)
        #expect(store.totals(for: eleveA, in: nil).absences == 2)
    }

    @Test func totalsCountValidatedSessionsOnly() throws {
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveA, in: session1)
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session2)
        try store.validate(session1)

        let totals = store.totals(for: eleveA, in: nil)
        #expect(totals.forgottenKits == 1)
        #expect(totals.absences == 0)
    }

    // MARK: Validation reminder

    @Test func todayIsNotLate() throws {
        #expect(!store.needsValidation(session1, today: try database.day(9, 7, hour: 23)))
        #expect(!store.needsValidation(session1, today: try database.day(9, 6)))
    }

    @Test func yesterdayNeedsValidation() throws {
        let today = try database.day(9, 8)
        #expect(store.needsValidation(session1, today: today))
        try store.validate(session1)
        #expect(!store.needsValidation(session1, today: today))
    }

    // MARK: Sequences

    @Test func createSequenceMakesWeeklySessionsAtStartOfDay() throws {
        // The clocks change on 25 October.
        let sequence = try store.createSequence(
            title: "Volley", activity: "Volley-ball", objective: "Attaquer",
            start: database.day(10, 19, hour: 14), sessionCount: 3, owner: .schoolClass(classe))

        #expect(sequence.startDate == (try database.day(10, 19)))
        #expect(
            sequence.sessionsByDate.map(\.date)
                == [try database.day(10, 19), try database.day(10, 26), try database.day(11, 2)])
        #expect(sequence.schoolClass?.id == classe.id)
        #expect(sequence.group == nil)
        #expect(sequence.activity == "Volley-ball")
        #expect(sequence.objective == "Attaquer")
        #expect(!context.hasChanges)
    }

    @Test func overlapIsRefused() throws {
        let end = try database.day(9, 14)
        // Starts on the day the existing sequence ends.
        #expect(throws: StoreError.overlap(activity: "Badminton", end: end)) {
            _ = try store.createSequence(
                title: "Volley", activity: "Volley-ball", objective: "",
                start: database.day(9, 14, hour: 16), sessionCount: 2, owner: .schoolClass(classe))
        }
        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ClassSession>()) == 2)
    }

    @Test func overlapIsRefusedForTheSameGroup() throws {
        let group = database.group("Groupe badminton", students: [eleveA])
        _ = try database.sequence("Volley", owner: .group(group), dates: [database.day(9, 8)])

        #expect(throws: StoreError.overlap(activity: "Badminton", end: try database.day(9, 8))) {
            _ = try store.createSequence(
                title: "Danse", activity: "Danse", objective: "", start: database.day(9, 1),
                sessionCount: 2, owner: .group(group))
        }
    }

    @Test func sameDatesAllowedForAnotherClass() throws {
        let other = database.schoolClass("2de 5")
        let group = database.group("Groupe badminton", students: [eleveA])

        for owner in [SequenceOwner.schoolClass(other), .group(group)] {
            _ = try store.createSequence(
                title: "Volley", activity: "Volley-ball", objective: "", start: database.day(9, 7),
                sessionCount: 2, owner: owner)
        }
        // And the week after the existing sequence, for the same class.
        _ = try store.createSequence(
            title: "Danse", activity: "Danse", objective: "", start: database.day(9, 21),
            sessionCount: 1, owner: .schoolClass(classe))

        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 4)
    }

    @Test func sequenceWithoutSessionsIsRefused() throws {
        #expect(throws: StoreError.noSessions) {
            _ = try store.createSequence(
                title: "Volley", activity: "Volley-ball", objective: "", start: database.day(10, 5),
                sessionCount: 0, owner: .schoolClass(classe))
        }
        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 1)
    }

    // MARK: Deletion

    @Test func deletingClassKeepsGroupAndOtherStudents() throws {
        let other = database.schoolClass("2de 5")
        let outsider = database.student("Élève d'une autre classe", in: other)
        let group = database.group("Groupe badminton", students: [eleveA, outsider])
        let groupSequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8)])
        let groupSession = try #require(groupSequence.sessionsByDate.first)
        try store.validate(session1)
        try store.validate(groupSession)
        try store.addExemption(try #require(DayRange(start: session1.date, end: session1.date)), to: eleveA)

        try store.delete(classe)

        #expect(group.students?.map(\.fullName) == ["Élève d'une autre classe"])
        #expect(try context.fetchCount(FetchDescriptor<Exemption>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<SchoolClass>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ClassSession>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 1)
        #expect(!context.hasChanges)
    }

    @Test func deletingGroupKeepsItsStudents() throws {
        let group = database.group("Groupe badminton", students: [eleveA])
        let groupSequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8)])
        try store.validate(try #require(groupSequence.sessionsByDate.first))

        try store.delete(group)

        #expect(try context.fetchCount(FetchDescriptor<StudentGroup>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<TeachingSequence>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<ClassSession>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(eleveA.groups?.isEmpty ?? true)
        #expect(!context.hasChanges)
    }

    private struct SaveFailure: Error {}

    private var failingStore: SenseiStore {
        SenseiStore(context: context, calendar: database.calendar) { _ in throw SaveFailure() }
    }

    @Test func failedClassDeletionKeepsEverything() throws {
        let outsider = database.student("Élève C", in: database.schoolClass("2de 5"))
        let group = database.group("Groupe badminton", students: [eleveA, outsider])
        let groupSequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8)])
        let groupSession = try #require(groupSequence.sessionsByDate.first)
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: session1)
        try store.validate(session1)
        try store.validate(groupSession)
        try store.addExemption(try #require(DayRange(start: session2.date, end: session2.date)), to: eleveA)

        #expect(throws: SaveFailure.self) { try failingStore.delete(classe) }

        #expect(!context.hasChanges)
        #expect(try context.fetchCount(FetchDescriptor<SchoolClass>()) == 2)
        #expect(Set((classe.students ?? []).map(\.id)) == [eleveA.id, eleveB.id])
        #expect(classe.sequences?.map(\.id) == [classSequence.id])
        #expect(classSequence.sessions?.count == 2)
        #expect(session1.attendances?.count == 2)
        #expect(groupSession.attendances?.count == 2)
        #expect(Set((group.students ?? []).map(\.id)) == [eleveA.id, outsider.id])
        #expect(store.mark(for: eleveA, in: session1)?.status == .absent)
        #expect(store.mark(for: eleveA, in: session2)?.status == .exempt)
        // Nothing is left half deleted: the same deletion then works.
        try store.delete(classe)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 1)
        #expect(group.students?.map(\.id) == [outsider.id])
    }

    @Test func failedGroupDeletionKeepsEverything() throws {
        let group = database.group("Groupe badminton", students: [eleveA, eleveB])
        let groupSequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8)])
        let groupSession = try #require(groupSequence.sessionsByDate.first)
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: groupSession)
        try store.validate(groupSession)

        #expect(throws: SaveFailure.self) { try failingStore.delete(group) }

        #expect(!context.hasChanges)
        #expect(try context.fetchCount(FetchDescriptor<StudentGroup>()) == 1)
        #expect(Set((group.students ?? []).map(\.id)) == [eleveA.id, eleveB.id])
        #expect(group.sequences?.map(\.id) == [groupSequence.id])
        #expect(groupSession.attendances?.count == 2)
        #expect(store.mark(for: eleveA, in: groupSession)?.status == .absent)
        try store.delete(group)
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 2)
    }

    @Test func failedExemptionChangesLeaveEverythingAsItWas() throws {
        let first = try #require(DayRange(start: session1.date, end: session1.date))
        let second = try #require(DayRange(start: session2.date, end: session2.date))
        try store.addExemption(first, to: eleveA)
        let exemption = try #require(eleveA.exemptions?.first)

        #expect(throws: SaveFailure.self) { try failingStore.delete(exemption) }
        #expect(!context.hasChanges)
        #expect(exemption.student?.id == eleveA.id)
        #expect(eleveA.exemptions?.map(\.id) == [exemption.id])
        #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
        #expect(try context.fetchCount(FetchDescriptor<Exemption>()) == 1)

        #expect(throws: SaveFailure.self) { try failingStore.updateExemption(exemption, to: second) }
        #expect(throws: SaveFailure.self) { try failingStore.addExemption(second, to: eleveA) }
        #expect(!context.hasChanges)
        #expect(eleveA.exemptions?.count == 1)
        #expect(store.mark(for: eleveA, in: session1)?.status == .exempt)
        #expect(store.mark(for: eleveA, in: session2) == AttendanceMark())

        // The same deletion then works.
        try store.delete(exemption)
        #expect(try context.fetchCount(FetchDescriptor<Exemption>()) == 0)
        #expect(store.mark(for: eleveA, in: session1) == AttendanceMark())
    }
}
