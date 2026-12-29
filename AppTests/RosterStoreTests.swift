import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

@MainActor
struct RosterStoreTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
    }

    private struct SaveFailure: Error {}

    private var failingStore: SenseiStore {
        SenseiStore(context: context, calendar: database.calendar) { _ in throw SaveFailure() }
    }

    // MARK: Failed saves

    @Test func failedUpdateThrowsAndRestoresTheValues() throws {
        let classe = database.schoolClass("2de 4")
        try context.save()

        #expect(throws: SaveFailure.self) {
            try failingStore.update(
                classe, name: "1re 2", level: .premiere, track: .pro, schoolYear: "2027-2028")
        }

        #expect(classe.name == "2de 4")
        #expect(classe.level == .seconde)
        #expect(classe.track == .gt)
        #expect(classe.schoolYear == "2026-2027")
        #expect(!context.hasChanges)
    }

    @Test func failedMembershipChangeThrowsAndRestoresTheRelationships() throws {
        let classe = database.schoolClass("2de 4")
        let member = database.student("Élève A", in: classe)
        let other = database.student("Élève B", in: classe)
        let group = database.group("Natation", students: [member])
        try context.save()

        #expect(throws: SaveFailure.self) {
            try failingStore.update(group, name: "Escalade", schoolYear: "2027-2028", members: [other])
        }

        #expect(group.name == "Natation")
        #expect(group.students?.map(\.id) == [member.id])
        #expect(member.groups?.map(\.id) == [group.id])
        #expect((other.groups ?? []).isEmpty)
        #expect(!context.hasChanges)
    }

    @Test func failedAddLeavesTheClassAsItWas() throws {
        let classe = database.schoolClass("2de 4")
        let student = database.student("Élève A", in: classe)
        try context.save()

        #expect(throws: SaveFailure.self) {
            _ = try failingStore.addStudent(named: "Élève B", to: classe)
        }

        #expect(classe.students?.map(\.id) == [student.id])
        #expect(!context.hasChanges)
    }

    /// One save for the whole list: nothing of it stays when it fails.
    @Test func failedImportWritesNothing() throws {
        let classe = database.schoolClass("2de 4")
        let student = database.student("Élève A", in: classe)
        try context.save()
        var saves = 0
        let failing = SenseiStore(context: context, calendar: database.calendar) { _ in
            saves += 1
            throw SaveFailure()
        }

        #expect(throws: SaveFailure.self) {
            _ = try failing.addStudents(["Élève B", "Élève C", "Élève C"], to: classe)
        }

        #expect(saves == 1)
        #expect(classe.students?.map(\.id) == [student.id])
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 1)
        #expect(!context.hasChanges)
    }

    // MARK: Deletion

    @Test func aDeletionCountsWhatItReallyErases() throws {
        let classe = database.schoolClass("2de 4")
        let student = database.student("Élève A", in: classe)
        let archived = database.student("Élève B", in: classe)
        archived.isArchived = true
        _ = database.student("Élève C", in: database.schoolClass("Tle 6"))
        let group = database.group("Natation", students: [student])
        _ = try database.sequence(
            "Volley", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 14)])
        _ = try database.sequence("Natation", owner: .group(group), dates: [database.day(9, 8)])

        let ofClass = try store.erasedCounts(with: .schoolClass(classe))
        #expect(ofClass.students == 2)
        #expect(ofClass.sessions == 2)
        // Its students stay.
        let ofGroup = try store.erasedCounts(with: .group(group))
        #expect(ofGroup.students == 0)
        #expect(ofGroup.sessions == 1)

        let students = try context.fetchCount(FetchDescriptor<Student>())
        let sessions = try context.fetchCount(FetchDescriptor<ClassSession>())
        try store.delete(classe)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == students - ofClass.students)
        #expect(try context.fetchCount(FetchDescriptor<ClassSession>()) == sessions - ofClass.sessions)
    }

    // MARK: Classes

    @Test func createdClassIsSavedWithATrimmedName() throws {
        let created = try store.createClass(
            name: "  2de 9 ", level: .premiere, track: .pro, schoolYear: "2026-2027")

        #expect(created.name == "2de 9")
        #expect(created.level == .premiere)
        #expect(created.track == .pro)
        #expect(created.schoolYear == "2026-2027")
        #expect(try context.fetch(FetchDescriptor<SchoolClass>()).map(\.id) == [created.id])
        #expect(!context.hasChanges)
    }

    @Test func updatedClassTakesEveryField() throws {
        let classe = database.schoolClass("2de 4")

        try store.update(classe, name: " 1re 2 ", level: .premiere, track: .pro, schoolYear: "2027-2028")

        #expect(classe.name == "1re 2")
        #expect(classe.level == .premiere)
        #expect(classe.track == .pro)
        #expect(classe.schoolYear == "2027-2028")
        #expect(!context.hasChanges)
    }

    @Test func archivedClassCanComeBackAndKeepsItsStudentsAsTheyAre() throws {
        let classe = database.schoolClass("2de 4")
        let student = database.student("Élève A", in: classe)

        try store.setArchived(true, for: classe)
        #expect(classe.isArchived)
        #expect(!student.isArchived)
        #expect(!context.hasChanges)

        try store.setArchived(false, for: classe)
        #expect(!classe.isArchived)
        #expect(!context.hasChanges)
    }

    // MARK: Groups

    @Test func groupTakesStudentsOfSeveralClasses() throws {
        let first = database.student("Élève A", in: database.schoolClass("2de 4"))
        let second = database.student("Élève B", in: database.schoolClass("Tle 6"))

        let group = try store.createGroup(
            name: " Natation ", schoolYear: "2026-2027", members: [first, second])

        #expect(group.name == "Natation")
        #expect(group.schoolYear == "2026-2027")
        #expect(Set((group.students ?? []).map(\.id)) == [first.id, second.id])
        #expect(try context.fetch(FetchDescriptor<StudentGroup>()).map(\.id) == [group.id])
        #expect(!context.hasChanges)
    }

    @Test func newGroupLeavesArchivedStudentsOut() throws {
        let classe = database.schoolClass("2de 4")
        let active = database.student("Élève A", in: classe)
        let archived = database.student("Élève B", in: classe)
        archived.isArchived = true

        let group = try store.createGroup(
            name: "Natation", schoolYear: "2026-2027", members: [active, archived])

        #expect(group.students?.map(\.id) == [active.id])
        #expect(!context.hasChanges)
    }

    @Test func updatedGroupDropsRemovedMembersAndKeepsArchivedOnes() throws {
        let classe = database.schoolClass("2de 4")
        let removed = database.student("Élève A", in: classe)
        let archived = database.student("Élève B", in: classe)
        let kept = database.student("Élève C", in: classe)
        let added = database.student("Élève D", in: classe)
        archived.isArchived = true
        let group = database.group("Natation", students: [removed, archived, kept])

        try store.update(group, name: " Escalade ", schoolYear: "2027-2028", members: [kept, added])

        #expect(group.name == "Escalade")
        #expect(group.schoolYear == "2027-2028")
        #expect(Set((group.students ?? []).map(\.id)) == [archived.id, kept.id, added.id])
        #expect(removed.schoolClass?.id == classe.id)
        #expect(!context.hasChanges)
    }

    @Test func archivedGroupCanComeBack() throws {
        let student = database.student("Élève A", in: database.schoolClass("2de 4"))
        let group = database.group("Natation", students: [student])

        try store.setArchived(true, for: group)
        #expect(group.isArchived)
        #expect(!student.isArchived)
        #expect(!context.hasChanges)

        try store.setArchived(false, for: group)
        #expect(!group.isArchived)
        #expect(group.students?.map(\.id) == [student.id])
        #expect(!context.hasChanges)
    }

    // MARK: Students

    @Test func studentAddedByHandJoinsTheClassWithATrimmedName() throws {
        let classe = database.schoolClass("2de 4")

        let student = try store.addStudent(named: " Élève A \n", to: classe)

        #expect(student.fullName == "Élève A")
        #expect(student.schoolClass?.id == classe.id)
        #expect(classe.students?.map(\.id) == [student.id])
        #expect(!context.hasChanges)
    }

    @Test func renamedStudentKeepsATrimmedName() throws {
        let student = database.student("Élève A", in: database.schoolClass("2de 4"))

        try store.rename(student, to: "  Élève Z ")

        #expect(student.fullName == "Élève Z")
        #expect(!context.hasChanges)
    }

    @Test func archivedStudentCanComeBack() throws {
        let classe = database.schoolClass("2de 4")
        let student = database.student("Élève A", in: classe)

        try store.setArchived(true, for: student)
        #expect(student.isArchived)
        #expect(student.schoolClass?.id == classe.id)
        #expect(!context.hasChanges)

        try store.setArchived(false, for: student)
        #expect(!student.isArchived)
        #expect(!context.hasChanges)
    }
}
