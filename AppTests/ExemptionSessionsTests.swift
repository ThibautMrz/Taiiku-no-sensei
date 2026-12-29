import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// The sessions that the exemption editor lists. Badminton in class on 7, 14, 21
/// and 28 September, swimming in a group on 15 September. Today is 16 September.
@MainActor
struct ExemptionSessionsTests {
    let database: TestDatabase
    let store: SenseiStore
    let classe: SchoolClass
    let eleveA: Student
    let inClass: [ClassSession]

    init() throws {
        database = try TestDatabase()
        store = database.store
        classe = database.schoolClass("2de 4")
        eleveA = database.student("Élève A", in: classe)
        let group = database.group("Groupe piscine", students: [eleveA])
        inClass = try database.sequence(
            "", activity: "Badminton", owner: .schoolClass(classe),
            dates: [
                database.day(9, 7), database.day(9, 14), database.day(9, 21), database.day(9, 28),
            ]
        ).sessionsByDate
        _ = try database.sequence(
            "", activity: "Natation", owner: .group(group), dates: [database.day(9, 15)])
    }

    private func sessions(from first: Int, to last: Int, of student: Student? = nil) throws
        -> [ExemptionSession]
    {
        let range = try #require(
            DayRange(start: database.day(9, first), end: database.day(9, last)))
        return ExemptionSession.list(
            for: student ?? eleveA, in: range, store: store, today: try database.day(9, 16))
    }

    @Test func aValidatedSessionAndOneToCome() throws {
        for session in inClass.prefix(2) { try store.validate(session) }
        let listed = try sessions(from: 14, to: 21)

        #expect(listed.map(\.day) == ["lun. 14 sept.", "mar. 15 sept.", "lun. 21 sept."])
        #expect(
            listed.map(\.place) == [
                "Badminton · Séance 2/4", "Natation · Séance 1/1", "Badminton · Séance 3/4",
            ])
        #expect(listed.map(\.state) == ["Validée", "Brouillon", "Brouillon"])
        #expect(listed.map(\.keepsCorrection) == [false, false, false])
        #expect(
            listed.first?.words == "lundi 14 septembre 2026, Badminton · Séance 2/4, séance validée")
    }

    @Test func theTwoBoundsAreIncluded() throws {
        #expect(try sessions(from: 7, to: 7).count == 1)
        #expect(try sessions(from: 8, to: 13).isEmpty)
        #expect(try sessions(from: 7, to: 28).count == 5)
    }

    @Test func aMarkSetByHandIsKept() throws {
        try store.setMark(AttendanceMark(), for: eleveA, in: inClass[1])
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: inClass[2])
        try store.validate(inClass[1])
        let listed = try sessions(from: 14, to: 21)

        #expect(listed.map(\.keepsCorrection) == [true, false, true])
        #expect(
            listed.last?.words
                == "lundi 21 septembre 2026, Badminton · Séance 3/4, brouillon, correction gardée")
        // As told: the exemption leaves these two as they are.
        try store.addExemption(
            try #require(DayRange(start: database.day(9, 14), end: database.day(9, 21))), to: eleveA)
        #expect(store.mark(for: eleveA, in: inClass[1])?.status == .present)
        #expect(store.mark(for: eleveA, in: inClass[2])?.status == .absent)
    }

    /// The exemption would change nothing there.
    @Test func aSessionValidatedWithoutTheStudentIsNotListed() throws {
        try store.validate(inClass[1])
        let late = database.student("Élève B", in: classe)
        #expect(try sessions(from: 14, to: 21, of: late).map(\.day) == ["lun. 21 sept."])
    }

    @Test func anArchivedStudentHasOnlyWhatWasRecorded() throws {
        try store.validate(inClass[1])
        try store.setArchived(true, for: eleveA)
        #expect(try sessions(from: 14, to: 28).map(\.day) == ["lun. 14 sept."])
    }

    @Test func aSessionOfAnotherClassStays() throws {
        try store.validate(inClass[1])
        eleveA.schoolClass = database.schoolClass("2de 5")
        #expect(try sessions(from: 14, to: 28).map(\.day) == ["lun. 14 sept.", "mar. 15 sept."])
    }
}
