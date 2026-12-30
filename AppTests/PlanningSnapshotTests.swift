import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// Two classes with a session on Monday 7 September.
@MainActor
struct PlanningSnapshotTests {
    let database: TestDatabase
    let store: SenseiStore
    let classe: SchoolClass
    let other: SchoolClass
    let session1: ClassSession
    let session2: ClassSession

    init() throws {
        database = try TestDatabase()
        store = database.store
        classe = database.schoolClass("2de 4")
        other = database.schoolClass("1re 2")
        session1 = try database.sequence(
            "", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 14)]
        ).sessionsByDate[0]
        session2 = try database.sequence(
            "", activity: "Volley-ball", owner: .schoolClass(other), dates: [database.day(9, 7)]
        ).sessionsByDate[0]
    }

    private func snapshot(groups: [StudentGroup] = [], breaks: [SchoolBreak] = []) -> PlanningSnapshot {
        PlanningSnapshot(
            classes: [classe, other], groups: groups, breaks: breaks, letters: WeekLetters(firstWeeks: []))
    }

    private func plan(_ session: ClassSession, _ start: Int, _ place: String = "") throws {
        try store.move(session, to: session.date, time: LessonTime(start: start, duration: 60), place: place)
    }

    @Test func theSessionsOfADayFollowTheHours() throws {
        try plan(session1, 840, "Gymnase A")
        #expect(snapshot().entries(on: session1.day).map(\.ownerName) == ["2de 4", "1re 2"])
        try plan(session2, 480)

        let entries = snapshot().entries(on: session1.day)
        #expect(entries.map(\.time) == ["8 h – 9 h", "14 h – 15 h"])
        #expect(entries[1].title == "2de 4 · Badminton")
        #expect(entries[1].words == "14 h – 15 h, 2de 4, Badminton, séance 1 sur 2, Gymnase A")
        #expect(entries.allSatisfy { $0.conflicts.isEmpty })
    }

    @Test func conflictsAreToldOnBothSides() throws {
        try plan(session1, 480, "Gymnase A")
        try plan(session2, 510, "gymnase a")
        #expect(snapshot().entries(on: session1.day).map(\.conflicts) == [["Même lieu que 1re 2"], ["Même lieu que 2de 4"]])

        try plan(session2, 510, "Stade")
        #expect(snapshot().entries(on: session1.day).first?.conflicts == ["En même temps que 1re 2"])

        try store.setCancelled(true, for: session2)
        #expect(snapshot().entries(on: session1.day).allSatisfy { $0.conflicts.isEmpty })
    }

    @Test func aGroupSharesItsStudentsWithTheClass() throws {
        let student = database.student("Élève A", in: classe)
        let group = database.group("Natation", students: [student])
        let session = try database.sequence("", owner: .group(group), dates: [database.day(9, 7)]).sessionsByDate[0]
        try plan(session, 480)
        try plan(session1, 480)
        let entry = try #require(snapshot(groups: [group]).entries(on: session.day).first { $0.ownerID == group.id })
        #expect(entry.conflicts == ["Des élèves sont aussi attendus avec 2de 4"])
    }

    @Test func holidaysHaveTheirName() throws {
        let item = try store.addBreak(
            named: "Vacances de Noël", days: store.day(database.day(12, 19))...store.day(database.day(12, 31)))
        let planning = snapshot(breaks: [item])
        #expect(planning.breakName(on: store.day(try database.day(12, 31))) == "Vacances de Noël")
        #expect(planning.breakName(on: session1.day) == nil)
    }

    @Test func sequencesAreSortedByWhatIsLeft() throws {
        func states(_ month: Int, _ day: Int) throws -> [SequenceListSnapshot.State] {
            SequenceListSnapshot(
                classes: [classe, other], groups: [], today: store.day(try database.day(month, day))
            ).items.map(\.state)
        }
        #expect(try states(9, 6) == [.coming, .coming])
        // "1re 2" had its only session on the 7th.
        #expect(try states(9, 7) == [.current, .current])
        #expect(try states(9, 14) == [.finished, .current])
        #expect(try states(9, 15) == [.finished, .finished])
        let item = SequenceListSnapshot(
            classes: [classe], groups: [], today: store.day(try database.day(9, 10))).items.first
        #expect(item?.title == "Badminton · 2de 4" && item?.doneCount == 1 && item?.progress == 0.5)
        #expect(item?.days == "7 – 14 septembre 2026")
    }

    @Test func thePickedDayHoldsUntilTomorrow() throws {
        let selection = AppSelection()
        let today = session1.day
        selection.pickPlanningDay(today.adding(days: 7), today: today)
        #expect(selection.planningDay(on: today) == today.adding(days: 7))
        #expect(selection.planningDay(on: today.adding(days: 1)) == today.adding(days: 1))
    }
}
