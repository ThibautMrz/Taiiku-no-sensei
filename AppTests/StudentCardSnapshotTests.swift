import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A student with badminton in class on 7 and 14 September, and swimming in a
/// group on 8 and 15 September. Today is 21 September.
@MainActor
struct StudentCardSnapshotTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let classe: SchoolClass
    let eleveA: Student
    let badminton: TeachingSequence
    let natation: TeachingSequence
    let inClass: [ClassSession]
    let inGroup: [ClassSession]

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
        classe = database.schoolClass("2de 4")
        eleveA = database.student("Élève A", in: classe)
        let group = database.group("Groupe piscine", students: [eleveA])
        badminton = try database.sequence(
            "Cycle 1", activity: "Badminton", owner: .schoolClass(classe),
            dates: [database.day(9, 7), database.day(9, 14)])
        natation = try database.sequence(
            "Cycle 2", activity: "Natation", owner: .group(group),
            dates: [database.day(9, 8), database.day(9, 15)])
        inClass = badminton.sessionsByDate
        inGroup = natation.sessionsByDate
    }

    private func makeCard(of student: Student? = nil) throws -> StudentCardSnapshot {
        StudentCardSnapshot(
            student: student ?? eleveA, store: store, today: try database.day(9, 21, hour: 11))
    }

    private func range(_ first: (Int, Int), _ last: (Int, Int)) throws -> DayRange {
        try #require(
            DayRange(start: database.day(first.0, first.1), end: database.day(last.0, last.1)))
    }

    private func validateAll() throws {
        for session in inClass + inGroup { try store.validate(session) }
    }

    // MARK: Identity

    @Test func theStudentHasTheirClassAndGroups() throws {
        _ = database.group("Escalade", students: [eleveA])
        let card = try makeCard()

        #expect(card.name == "Élève A")
        #expect(card.className == "2de 4")
        #expect(card.groupNames == ["Escalade", "Groupe piscine"])
        #expect(!card.isArchived)
    }

    @Test func archivesAreTold() throws {
        try store.setArchived(true, for: eleveA)
        try store.setArchived(true, for: classe)
        try store.setArchived(true, for: try #require(eleveA.groups?.first))
        let card = try makeCard()

        #expect(card.isArchived)
        #expect(card.className == "2de 4 (archivée)")
        #expect(card.groupNames == ["Groupe piscine (archivé)"])
    }

    // MARK: Totals and events

    @Test func classAndGroupAreTogether() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: inClass[0])
        try store.setMark(AttendanceMark(forgotKit: true), for: eleveA, in: inGroup[0])
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: inGroup[1])
        try store.addExemption(try range((9, 14), (9, 14)), to: eleveA)
        try validateAll()
        let card = try makeCard()

        #expect(card.year == store.totals(for: eleveA, in: nil))
        #expect(card.year.absences == 2)
        #expect(card.year.forgottenKits == 1)
        #expect(card.year.exemptions == 1)
        // The one that started last comes first.
        #expect(card.sequences.map(\.id) == [natation.id, badminton.id])
        #expect(card.sequences.map(\.activity) == ["Natation", "Badminton"])
        #expect(
            card.sequences.map(\.details) == [
                "Groupe piscine · du mar. 8 sept. au mar. 15 sept.",
                "2de 4 · du lun. 7 sept. au lun. 14 sept.",
            ])
        #expect(
            card.sequences.map(\.totals) == ["1 absence · 1 oubli", "1 absence · 1 séance dispensée"])
        #expect(
            card.sequences.last?.words
                == "Badminton, 2de 4, du lundi 7 septembre 2026 au lundi 14 septembre 2026, "
                + "1 absence, 1 séance dispensée")
        #expect(card.events.map(\.text) == ["Absence", "Oubli de matériel", "Absence"])
        #expect(card.events.map(\.isAbsence) == [true, false, true])
        #expect(card.events.map(\.activity) == ["Natation", "Natation", "Badminton"])
        #expect(card.events.map(\.day) == ["mar. 15 sept.", "mar. 8 sept.", "lun. 7 sept."])
        #expect(card.events.first?.spokenDay == "mardi 15 septembre 2026")
    }

    @Test func onlyValidatedSessionsCount() throws {
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: inClass[0])
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: inClass[1])
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: inGroup[0])
        try store.validate(inClass[0])
        let card = try makeCard()

        #expect(card.year.absences == 1)
        #expect(card.sequences.map(\.activity) == ["Badminton"])
        #expect(card.events.map(\.day) == ["lun. 7 sept."])
    }

    @Test func anExemptStudentCanForgetTheirKit() throws {
        try store.addExemption(try range((9, 1), (9, 30)), to: eleveA)
        try store.toggleKit(for: eleveA, in: inClass[0])
        try store.validate(inClass[0])
        let card = try makeCard()

        #expect(card.year.exemptions == 1)
        #expect(card.events.map(\.text) == ["Oubli de matériel"])
    }

    @Test func aStudentWithoutAnythingHasEmptyLists() throws {
        let late = database.student("Élève B", in: classe)
        let card = try makeCard(of: late)

        #expect(card.year == AttendanceTotals([]))
        #expect(card.groupNames.isEmpty)
        #expect(card.sequences.isEmpty)
        #expect(card.events.isEmpty)
        #expect(card.exemptions.isEmpty)
    }

    @Test func aStudentAlwaysThereHasASentence() throws {
        try validateAll()
        let card = try makeCard()

        #expect(card.sequences.map(\.totals) == ["Aucune absence ni oubli.", "Aucune absence ni oubli."])
        #expect(card.events.isEmpty)
    }

    // MARK: Exemptions

    @Test func overlappingExemptionsAreAllListedAndCountOnce() throws {
        try store.addExemption(try range((9, 7), (9, 14)), to: eleveA)
        try store.addExemption(try range((9, 14), (9, 14)), to: eleveA)
        try store.validate(inClass[1])
        let card = try makeCard()

        #expect(card.exemptions.map(\.text) == ["Le lun. 14 sept.", "Du lun. 7 sept. au lun. 14 sept."])
        #expect(
            card.exemptions.last?.words == "du lundi 7 septembre 2026 au lundi 14 septembre 2026")
        #expect(card.exemptions.last?.range == (try range((9, 7), (9, 14))))
        #expect(card.year.exemptions == 1)
    }

    @Test func aChangedExemptionCorrectsTheTotalsButNotAMarkSetByHand() throws {
        try store.setMark(AttendanceMark(), for: eleveA, in: inClass[0])
        try validateAll()
        try store.addExemption(try range((9, 7), (9, 14)), to: eleveA)
        // Badminton on 14 September, swimming on the 8th.
        #expect(try makeCard().year.exemptions == 2)

        let id = try #require(try makeCard().exemptions.first?.id)
        try store.updateExemption(
            try #require(try store.exemption(id)), to: try range((9, 7), (9, 8)))
        #expect(try makeCard().year.exemptions == 1)
        #expect(try makeCard().exemptions.map(\.text) == ["Du lun. 7 sept. au mar. 8 sept."])

        try store.delete(try #require(try store.exemption(id)))
        #expect(try makeCard().year.exemptions == 0)
        #expect(try makeCard().exemptions.isEmpty)
        #expect(try store.exemption(id) == nil)
    }

    @Test func exemptionsOfAnArchivedStudentStay() throws {
        try store.addExemption(try range((9, 7), (9, 14)), to: eleveA)
        try store.validate(inClass[0])
        try store.setArchived(true, for: eleveA)

        #expect(try makeCard().exemptions.count == 1)
        #expect(try makeCard().year.exemptions == 1)
    }
}
