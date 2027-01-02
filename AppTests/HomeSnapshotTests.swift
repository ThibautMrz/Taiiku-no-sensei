import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// Today is Monday 21 September 2026, unless a test says otherwise.
@MainActor
struct HomeSnapshotTests {
    let database: TestDatabase
    let store: SenseiStore

    init() throws {
        database = try TestDatabase()
        store = database.store
    }

    private func snapshot(month: Int = 9, day: Int = 21) throws -> HomeSnapshot {
        HomeSnapshot(
            classes: try database.context.fetch(FetchDescriptor<SchoolClass>()),
            groups: try database.context.fetch(FetchDescriptor<StudentGroup>()),
            store: store, today: try database.day(month, day, hour: 11))
    }

    /// Without a student, there would be nothing to validate.
    private func classWithAStudent(_ name: String) -> SchoolClass {
        let schoolClass = database.schoolClass(name)
        _ = database.student("Élève A", in: schoolClass)
        return schoolClass
    }

    private func today(_ home: HomeSnapshot) throws -> HomeSnapshot.Day {
        try #require(home.days.first { $0.isToday })
    }

    @Test func nextLessonIgnoresEarlierCancelledAndUnscheduledSessions() throws {
        let schoolClass = database.schoolClass("2de 4")
        let day = try database.day(9, 21, hour: 11)
        func add(_ minute: Int?) throws -> ClassSession {
            let sequence = try database.sequence("", owner: .schoolClass(schoolClass), dates: [day])
            let session = try #require(sequence.sessionsByDate.first)
            session.time = minute.flatMap { LessonTime.newLesson(at: $0) }
            return session
        }
        _ = try add(480)
        _ = try add(nil)
        let cancelled = try add(720)
        cancelled.isCancelled = true
        let afternoon = try add(840)
        let home = try snapshot()
        #expect(home.nextLesson(at: day, calendar: store.calendar) == afternoon.id)
        let evening = try database.day(9, 21, hour: 18)
        #expect(home.nextLesson(at: evening, calendar: store.calendar) == nil)
        let selection = AppSelection(section: .home)
        selection.homeLessonID = afternoon.id
        selection.forgetChoices()
        #expect(selection.homeLessonID == nil)
    }

    @Test func anEmptyAppHasNothingToShow() throws {
        let home = try snapshot()

        #expect(!home.hasOwner)
        #expect(!home.hasData)
        #expect(home.late.isEmpty)
        #expect(home.days.map(\.number) == ["21", "22", "23", "24", "25"])
        #expect(home.days.allSatisfy { $0.sessions.isEmpty })
    }

    @Test func aDayWithoutSessionSaysSo() throws {
        let classe = database.schoolClass("2de 4")
        _ = try database.sequence("", owner: .schoolClass(classe), dates: [database.day(9, 22)])
        let home = try snapshot()
        let day = try today(home)

        #expect(home.hasOwner)
        #expect(day.sessions.isEmpty)
        #expect(day.title == "Aujourd’hui · lundi 21 septembre 2026")
        #expect(day.emptyText == "Aucune séance aujourd’hui")
        #expect(home.days.map(\.isToday) == [true, false, false, false, false])
        #expect(home.days.map(\.sessions.count) == [0, 1, 0, 0, 0])
        #expect(home.days[0].words == "lundi 21 septembre 2026, aujourd’hui, aucune séance")
        #expect(home.days[1].words == "mardi 22 septembre 2026, 1 séance")
    }

    @Test func twoSessionsOfTheSameDayFollowTheNames() throws {
        let second = database.schoolClass("2de 10")
        let first = database.schoolClass("2de 4")
        let days = [try database.day(9, 14), try database.day(9, 21), try database.day(9, 28)]
        _ = try database.sequence("", activity: "Danse", owner: .schoolClass(second), dates: days)
        // Not in the order of the days.
        let sequence = try database.sequence(
            "", activity: "Volley-ball", owner: .schoolClass(first), dates: days.reversed())
        let sessions = try today(snapshot()).sessions

        #expect(sessions.map(\.ownerName) == ["2de 4", "2de 10"])
        #expect(sessions.map(\.place) == ["Volley-ball · Séance 2/3", "Danse · Séance 2/3"])
        let session = try #require(sessions.first)
        #expect(session.id == sequence.sessionsByDate[1].id)
        #expect(session.sequenceID == sequence.id)
        #expect(session.ownerID == first.id)
        #expect(!session.isGroup && !session.isLate && !session.isValidated)
    }

    /// The day shown first, then what is late, then volleyball.
    @Test func theBannerIsThatOfASessionShown() throws {
        #expect(try snapshot().bannerActivity(on: nil) == "Volley-ball")
        let classe = classWithAStudent("2de 4")
        _ = try database.sequence(
            "", activity: "Danse", owner: .schoolClass(classe), dates: [database.day(9, 18)])
        _ = try database.sequence(
            "", activity: "Ultimate", owner: .schoolClass(classe), dates: [database.day(9, 22)])
        let home = try snapshot()

        #expect(home.bannerActivity(on: home.days[0]) == "Danse")
        #expect(home.bannerActivity(on: home.days[1]) == "Ultimate")
        #expect(sportBanner(for: home.bannerActivity(on: home.days[1])) == nil)
    }

    @Test func aGroupHasItsSessionsToo() throws {
        let classe = database.schoolClass("2de 4")
        let group = database.group("Escalade", students: [database.student("Élève A", in: classe)])
        let sequence = try database.sequence(
            "", activity: "Escalade", owner: .group(group), dates: [database.day(9, 21)])
        let sessions = try today(snapshot()).sessions

        #expect(sessions.map(\.id) == sequence.sessionsByDate.map(\.id))
        #expect(sessions.map(\.ownerID) == [group.id])
        #expect(sessions.map(\.isGroup) == [true])
    }

    @Test func anArchivedClassOrGroupIsLeftOut() throws {
        let classe = classWithAStudent("2de 4")
        let group = database.group("Escalade", students: classe.students ?? [])
        let days = [try database.day(9, 14), try database.day(9, 21)]
        _ = try database.sequence("", owner: .schoolClass(classe), dates: days)
        _ = try database.sequence("", owner: .group(group), dates: days)
        #expect(try snapshot().late.count == 2)

        try store.setArchived(true, for: classe)
        try store.setArchived(true, for: group)
        let home = try snapshot()
        #expect(home.late.isEmpty)
        #expect(home.days.allSatisfy { $0.sessions.isEmpty })
        #expect(!home.hasOwner)
        // Something is still there to back up and to bring back.
        #expect(home.hasData)
    }

    @Test func theOldestLateSessionComesFirst() throws {
        let one = classWithAStudent("1re 2")
        let two = classWithAStudent("2de 4")
        let sequence = try database.sequence(
            "", activity: "Danse", owner: .schoolClass(one),
            dates: [database.day(9, 11), database.day(9, 18), database.day(9, 25)])
        _ = try database.sequence(
            "", owner: .schoolClass(two),
            dates: [database.day(9, 4), database.day(9, 11), database.day(9, 21)])
        let late = try snapshot().late

        #expect(late.map(\.ownerName) == ["2de 4", "1re 2", "2de 4", "1re 2"])
        #expect(late.map(\.day) == ["ven. 4 sept.", "ven. 11 sept.", "ven. 11 sept.", "ven. 18 sept."])
        #expect(late.allSatisfy { $0.isLate })

        try store.validate(sequence.sessionsByDate[0])
        #expect(try snapshot().late.map(\.day) == ["ven. 4 sept.", "ven. 11 sept.", "ven. 18 sept."])
    }

    /// A late session comes from any sequence, not only from the current one.
    @Test func aFinishedSequenceStillHasLateSessions() throws {
        let classe = classWithAStudent("2de 4")
        let old = try database.sequence(
            "", activity: "Danse", owner: .schoolClass(classe), dates: [database.day(9, 7)])
        _ = try database.sequence("", owner: .schoolClass(classe), dates: [database.day(9, 21)])

        #expect(try snapshot().late.map(\.sequenceID) == [old.id])
    }

    @Test func withoutAnyStudentThereIsNothingToValidate() throws {
        let classe = database.schoolClass("2de 0")
        let sequence = try database.sequence(
            "", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 21)])
        let past = sequence.sessionsByDate[0]
        func lateOnBoard() throws -> Int {
            BoardSnapshot(sequence: sequence, store: store, today: try database.day(9, 21)).lateCount
        }

        #expect(try snapshot().late.isEmpty)
        #expect(try lateOnBoard() == 0)
        // The session of the day is still there.
        #expect(try today(snapshot()).sessions.count == 1)

        let eleveA = database.student("Élève A", in: classe)
        #expect(try snapshot().late.map(\.id) == [past.id])
        #expect(try lateOnBoard() == 1)
        // Archived, nobody is left.
        eleveA.isArchived = true
        #expect(try snapshot().late.isEmpty)
        // With a mark, they are still on the board.
        try store.setMark(AttendanceMark(status: .absent), for: eleveA, in: past)
        #expect(try snapshot().late.map(\.id) == [past.id])
        #expect(try lateOnBoard() == 1)
    }

    @Test func aValidatedSessionOfTheDayStays() throws {
        let classe = database.schoolClass("2de 4")
        let sequence = try database.sequence(
            "", owner: .schoolClass(classe), dates: [database.day(9, 21)])
        try store.validate(sequence.sessionsByDate[0])
        let home = try snapshot()

        #expect(try today(home).sessions.map(\.isValidated) == [true])
        #expect(home.late.isEmpty)
    }

    /// The clocks change in the night of Saturday 24 to Sunday 25 October 2026.
    @Test func theChangeOfTimeMovesNoSession() throws {
        let classe = classWithAStudent("2de 4")
        _ = try store.createSequence(
            title: "", activity: "Danse", objective: "", start: try database.day(10, 19, hour: 23),
            sessionCount: 3, owner: .schoolClass(classe))

        let before = try snapshot(month: 10, day: 23)
        #expect(before.days.map(\.sessions.count) == [1, 0, 0, 0, 0])
        #expect(before.late.map(\.day) == ["lun. 19 oct."])
        let onTheDay = try snapshot(month: 10, day: 25)
        #expect(onTheDay.days.map(\.number) == ["19", "20", "21", "22", "23", "25"])
        #expect(try today(onTheDay).sessions.isEmpty)
        let after = try snapshot(month: 10, day: 26)
        #expect(try today(after).sessions.map(\.place) == ["Danse · Séance 2/3"])
        #expect(after.late.map(\.day) == ["lun. 19 oct."])
    }

    @Test func theSidebarTellsTheCurrentActivity() throws {
        let classe = database.schoolClass("2de 4")
        let group = database.group("Escalade", students: [])
        _ = database.schoolClass("1re 2")
        _ = try database.sequence(
            "", activity: "Danse", owner: .schoolClass(classe), dates: [database.day(9, 14), database.day(9, 28)])
        _ = try database.sequence(
            "", activity: "Relais", owner: .schoolClass(classe), dates: [database.day(10, 5)])
        let owners = activeOwners(
            classes: try database.context.fetch(FetchDescriptor<SchoolClass>()), groups: [group])

        // Classes, then groups.
        #expect(owners.map(\.name) == ["1re 2", "2de 4", "Escalade"])
        let day = try database.day(9, 21, hour: 11)
        #expect(
            owners.map { $0.currentActivity(on: day, calendar: database.calendar) } == [nil, "Danse", nil])
    }
}
