import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

@MainActor
struct DemoDataTests {
    @Test func demoDataFillsTheScreens() throws {
        let database = try TestDatabase()
        let context = database.context
        let today = try database.day(12, 28, hour: 10)

        try DemoData.load(into: context, calendar: database.calendar, today: today)

        let classes = try context.fetch(FetchDescriptor<SchoolClass>())
        #expect(Set(classes.map(\.name)) == ["2de 4", "Tle 6"])
        #expect(classes.allSatisfy { $0.schoolYear == "2026-2027" })
        let seconde = try #require(classes.first { $0.name == "2de 4" })
        let names = (seconde.students ?? []).map(\.fullName)
        #expect(names.count == 28)
        #expect(Set(names).isSuperset(of: ["Élève A", "Élève Z", "Élève AA", "Élève AB"]))

        let group = try #require(try context.fetch(FetchDescriptor<StudentGroup>()).first)
        #expect(group.name == "Groupe badminton")
        #expect(Set((group.students ?? []).compactMap { $0.schoolClass?.name }) == ["2de 4", "Tle 6"])

        let sequences = (seconde.sequences ?? []).sortedByStart()
        #expect(sequences.map(\.activity) == ["Badminton", "Volley-ball"])
        let sequence = try #require(sequences.first)
        let sessions = sequence.sessionsByDate
        #expect(sessions.count == 6)
        let startOfToday = database.calendar.startOfDay(for: today)
        #expect(sessions.filter { $0.date < startOfToday }.count == 3)
        #expect(sessions.filter { database.store.needsValidation($0, today: today) }.count == 1)

        let totals = (seconde.students ?? []).map { database.store.totals(for: $0, in: sequence) }
        #expect(totals.contains { $0.absences > 0 })
        #expect(totals.contains { $0.forgottenKits > 0 })
        let eleveD = try #require(seconde.students?.first { $0.fullName == "Élève D" })
        let exempted = sessions.filter { database.store.mark(for: eleveD, in: $0)?.status == .exempt }
        #expect(exempted.count > 1)
    }

    @Test func demoPlanningHasAPreparedSessionToday() throws {
        let database = try TestDatabase()
        try DemoData.loadPlanning(
            into: database.context, calendar: database.calendar, today: database.day(12, 15, hour: 10))

        let day = SchoolDay(number: 20_261_215)
        let sessions = try database.context.fetch(FetchDescriptor<ClassSession>()).filter { $0.day == day }.inOrder()
        #expect(sessions.map { $0.sequence?.activity } == ["Handball", "Volley-ball"])
        #expect(sessions.last?.phases?.count == 5)
        #expect(sessions.last?.bookingsByName.filter(\.isReady).count == 2)
        #expect(try database.context.fetchCount(FetchDescriptor<ClassSession>()) == 24)
    }

    @Test func demoLateHasALateSessionBeforeTheOneShownFirst() throws {
        let database = try TestDatabase()
        let today = try database.day(12, 28, hour: 10)

        try DemoData.load(
            into: database.context, calendar: database.calendar, today: today, lateCount: 2)

        let sessions = try database.context.fetch(FetchDescriptor<TeachingSequence>())
            .first { $0.activity == "Badminton" }?.sessionsByDate ?? []
        #expect(
            sessions.map { database.store.needsValidation($0, today: today) }
                == [false, true, true, false, false, false])
    }

    @Test func demoYearsHasAStudentFollowedTwoYears() throws {
        let database = try TestDatabase()
        let today = try database.day(12, 28, hour: 10)
        try DemoData.load(into: database.context, calendar: database.calendar, today: today)
        try DemoData.addLastYear(to: database.context, calendar: database.calendar, today: today)

        let eleveB = try #require(
            try database.context.fetch(FetchDescriptor<Student>()).first { $0.fullName == "Élève B" })
        let card = StudentCardSnapshot(student: eleveB, store: database.store, today: today)
        #expect(card.year.absences == 2)
        #expect(card.pastYears.map(\.words) == ["Année 2025-2026, 1 absence, 1 oubli"])
        #expect(card.followed.map(\.activity) == ["Badminton", "Handball"])
    }

    @Test func demoLessonHasThirtyStudentsToday() throws {
        let database = try TestDatabase()
        let today = try database.day(12, 15, hour: 10)
        try DemoData.loadLesson(into: database.context, calendar: database.calendar, today: today)

        let sequence = try #require(try database.context.fetch(FetchDescriptor<TeachingSequence>()).first)
        let board = BoardSnapshot(sequence: sequence, store: database.store, today: today)
        #expect(board.rows.count == 30)
        #expect(board.sessions.map(\.isValidated) == [true, true, false, false, false, false])
        #expect(board.selectedIndex(chosen: nil) == 2)
        #expect(board.lateCount == 0)
    }

    @Test func demoLimitsHasOneStudentAndNone() throws {
        let database = try TestDatabase()
        let today = try database.day(12, 15, hour: 10)
        try DemoData.loadLimits(into: database.context, calendar: database.calendar, today: today)

        let sequences = try database.context.fetch(FetchDescriptor<TeachingSequence>())
        let counts = sequences.map {
            BoardSnapshot(sequence: $0, store: database.store, today: today).rows.count
        }
        #expect(counts.sorted() == [0, 1])
    }

    @Test func demoResetsItsOwnStoreAndDemoKeepReopensIt() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        func classNames(_ container: ModelContainer) throws -> [String] {
            try container.mainContext.fetch(FetchDescriptor<SchoolClass>()).map(\.name).sorted()
        }
        func addClass(_ name: String, to container: ModelContainer) throws {
            container.mainContext.insert(
                SchoolClass(name: name, level: .seconde, track: .gt, schoolYear: "2026-2027"))
            try container.mainContext.save()
        }
        let real = try SenseiDatabase.container(at: directory.appending(path: "Sensei.store"))
        try addClass("1re 1", to: real)

        do {
            let demo = try DemoData.container(.reset, in: directory)
            #expect(try classNames(demo) == ["2de 4", "Tle 6"])
            try addClass("2de 9", to: demo)
        }
        do {
            let kept = try DemoData.container(.keep, in: directory)
            #expect(try classNames(kept) == ["2de 4", "2de 9", "Tle 6"])
        }
        let reset = try DemoData.container(.reset, in: directory)
        #expect(try classNames(reset) == ["2de 4", "Tle 6"])
        #expect(try classNames(real) == ["1re 1"])
    }
}
