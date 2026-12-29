import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

@MainActor
struct ClassListSnapshotTests {
    let database: TestDatabase
    let today: Date

    init() throws {
        database = try TestDatabase()
        today = try database.day(9, 21, hour: 10)
    }

    private func owners() throws -> [SequenceOwner] {
        activeOwners(
            classes: try database.context.fetch(FetchDescriptor<SchoolClass>()),
            groups: try database.context.fetch(FetchDescriptor<StudentGroup>()))
    }

    private func list(ofGroups: Bool = false) throws -> ClassListSnapshot {
        ClassListSnapshot(
            owners: try owners(), ofGroups: ofGroups, today: today, calendar: database.calendar)
    }

    private func found(_ query: String) throws -> ClassListSnapshot {
        ClassListSnapshot(
            owners: try owners(), students: try database.context.fetch(FetchDescriptor<Student>()),
            query: query, today: today, calendar: database.calendar)
    }

    private func archives(_ query: String) throws -> Archives {
        Archives(
            classes: try database.context.fetch(FetchDescriptor<SchoolClass>()),
            groups: try database.context.fetch(FetchDescriptor<StudentGroup>()),
            students: try database.context.fetch(FetchDescriptor<Student>()), query: query)
    }

    @Test func classesAreGroupedByLevelInOrder() throws {
        database.schoolClass("Tle 6").level = .terminale
        database.schoolClass("2de 10").level = .seconde
        database.schoolClass("2de 9").level = .seconde
        _ = database.group("Natation", students: [])

        let shown = try list()
        #expect(shown.sections.map(\.title) == ["Seconde", "Terminale"])
        #expect(shown.sections.map(\.count) == ["2 classes", "1 classe"])
        #expect(shown.sections.map { $0.lines.map(\.name) } == [["2de 9", "2de 10"], ["Tle 6"]])
        #expect(try list(ofGroups: true).sections.map(\.count) == ["1 groupe"])
        #expect(try list(ofGroups: true).sections.first?.lines.map(\.name) == ["Natation"])
    }

    @Test func aLineTellsTheActivityTheSessionAndTheStudents() throws {
        let classe = database.schoolClass("2de 4")
        _ = database.student("Élève A", in: classe)
        database.student("Élève B", in: classe).isArchived = true
        var line = try #require(try list().sections.first?.lines.first)
        #expect(line.detail == "Aucune séquence")
        #expect(line.students == "1 élève")

        // The last past session is the one that the board opens.
        _ = try database.sequence(
            "", activity: "Volley-ball", owner: .schoolClass(classe),
            dates: [database.day(9, 7), database.day(9, 14), database.day(9, 28)])
        line = try #require(try list().sections.first?.lines.first)
        #expect(line.detail == "Volley-ball · Séance 2/3")
    }

    @Test func aSearchFindsClassesGroupsAndStudentsThatAreNotArchived() throws {
        let classe = database.schoolClass("2de Éole")
        let old = database.schoolClass("2de Eole ancienne")
        old.isArchived = true
        let student = database.student("ÉOLE Zoé", in: classe)
        database.student("Éole Archivé", in: classe).isArchived = true
        let hidden = database.student("Éole Partie", in: old)
        _ = database.group("Groupe éole", students: [student])
        try database.context.save()

        let result = try found("eole")
        #expect(result.sections.map(\.title) == ["Classes", "Groupes"])
        #expect(result.sections.map { $0.lines.map(\.name) } == [["2de Éole"], ["Groupe éole"]])
        #expect(result.students.map(\.id) == [student.id])
        #expect(result.students.map(\.className) == ["2de Éole"])
        #expect(try found("xyz").isEmpty)

        let kept = try archives("eole")
        #expect(kept.classes.map(\.id) == [old.id])
        #expect(kept.groups.isEmpty)
        #expect(kept.students.map(\.fullName) == ["Éole Archivé"])
        #expect(kept.studentsOfClasses.map(\.id) == [hidden.id])
        #expect(try archives("xyz").isEmpty)
        // Without a search, a class stands for its students.
        #expect(try archives("").studentsOfClasses.isEmpty)
        #expect(try !archives("").isEmpty)
    }
}
