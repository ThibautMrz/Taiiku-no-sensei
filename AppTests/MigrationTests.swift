import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A database written by an older version of the app, opened by this one.
@MainActor
struct MigrationTests {
    private typealias Old = SenseiSchemaV1

    private let paris: Calendar
    private let directory = URL.temporaryDirectory.appending(path: "Migration-\(UUID().uuidString)")
    private var url: URL { directory.appending(path: "Sensei.store") }

    init() throws {
        paris = try Self.calendar("Europe/Paris")
    }

    private static func calendar(_ zone: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: zone))
        return calendar
    }

    /// A class with a sequence over the change of clocks, an exemption, a mark and a
    /// group. As the first version did, the schema is given without a version.
    private func writeOldDatabase(extraMarks: [String] = []) throws -> (session: UUID, record: UUID) {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let schema = Schema(Old.models)
        let container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let context = ModelContext(container)
        func midnight(_ month: Int, _ day: Int) throws -> Date {
            try #require(paris.date(from: DateComponents(year: 2026, month: month, day: day)))
        }

        let schoolClass = Old.SchoolClass()
        schoolClass.name = "2de 4"
        schoolClass.schoolYear = "2026-2027"
        context.insert(schoolClass)
        let student = Old.Student()
        student.fullName = "Élève A"
        context.insert(student)
        student.schoolClass = schoolClass
        let group = Old.StudentGroup()
        group.name = "Groupe badminton"
        context.insert(group)
        group.students = [student]
        let sequence = Old.TeachingSequence()
        sequence.activity = "Badminton"
        sequence.startDate = try midnight(10, 19)
        context.insert(sequence)
        sequence.schoolClass = schoolClass
        var sessions: [Old.ClassSession] = []
        for (month, day) in [(10, 19), (10, 26)] {
            let session = Old.ClassSession()
            session.date = try midnight(month, day)
            session.isValidated = month == 10 && day == 19
            context.insert(session)
            session.sequence = sequence
            sessions.append(session)
        }
        let record = Old.Attendance()
        record.statusRaw = "absent"
        record.isManual = true
        context.insert(record)
        record.student = student
        record.session = sessions[0]
        for status in extraMarks {
            let extra = Old.Attendance()
            extra.statusRaw = status
            extra.isManual = true
            context.insert(extra)
            extra.student = student
            extra.session = sessions[0]
        }
        let exemption = Old.Exemption()
        exemption.startDate = try midnight(10, 25)
        exemption.endDate = try midnight(11, 2)
        context.insert(exemption)
        exemption.student = student
        try context.save()
        return (sessions[0].id, record.id)
    }

    /// Also when the device is in another time zone on the day of the update.
    @Test(arguments: ["Europe/Paris", "America/New_York", "Asia/Tokyo"])
    func anOldDatabaseKeepsEverything(_ zone: String) throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let old = try writeOldDatabase()
        let calendar = try Self.calendar(zone)

        // Twice: the second time, there is nothing left to do.
        for _ in 0..<2 {
            let container = try SenseiDatabase.container(at: url, calendar: calendar)
            let context = ModelContext(container)
            let content = try BackupDatabase(context: context).content()
            #expect(content.schoolClasses.map(\.name) == ["2de 4"])
            #expect(content.students.map(\.fullName) == ["Élève A"])
            #expect(content.groups.map(\.studentIDs) == [content.students.map(\.id)])
            #expect(content.sequences.map(\.startDay.text) == ["2026-10-19"])
            #expect(content.sessions.map(\.day.text).sorted() == ["2026-10-19", "2026-10-26"])
            #expect(content.sessions.first { $0.isValidated }?.id == old.session)
            #expect(content.exemptions.map(\.startDay.text) == ["2026-10-25"])
            #expect(content.exemptions.map(\.endDay.text) == ["2026-11-02"])
            let record = try #require(content.attendances.first)
            #expect(record.id == old.record && record.sessionID == old.session)
            #expect(record.status == .absent && record.isManual)
            #expect(content.frameworks.isEmpty)
        }
    }

    /// Version 1 could restore two marks of one student in one session: an absence then
    /// counted twice.
    @Test func anOldDatabaseLosesItsDuplicateMarks() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        let old = try writeOldDatabase(extraMarks: ["present", "absent", "exempt"])

        for _ in 0..<2 {
            let container = try SenseiDatabase.container(at: url, calendar: paris)
            let context = ModelContext(container)
            let records = try context.fetch(FetchDescriptor<Attendance>())
            #expect(records.count == 1)
            #expect(records.first?.mark.status == .absent)
            #expect(records.first?.session?.id == old.session)
            let main = container.mainContext
            let student = try #require(try main.fetch(FetchDescriptor<Student>()).first)
            #expect(SenseiStore(context: main, calendar: paris).totals(for: student, in: nil).absences == 1)
        }
    }

    /// That of version 1.0, the first one installed, with something in each list.
    @Test func aDatabaseOfVersion2KeepsEverything() throws {
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let sessionID = try writeVersion2()

        // Twice: the second time, there is nothing left to do.
        for _ in 0..<2 {
            let container = try SenseiDatabase.container(at: url, calendar: paris)
            let content = try BackupDatabase(context: ModelContext(container)).content()
            #expect(content.schoolClasses.map(\.name) == ["2de 4"])
            #expect(content.schoolClasses.first?.colorIndex == nil)
            #expect(content.groups.map(\.studentIDs) == [content.students.map(\.id)])
            #expect(content.sequences.map(\.startDay.text) == ["2026-12-14"])
            #expect(content.sequences.first?.frameworkID == content.frameworks.first?.id)
            let session = try #require(content.sessions.first)
            #expect(session.id == sessionID && session.day.text == "2026-12-14" && session.isValidated)
            #expect(session.startMinute == 555 && session.durationMinutes == 55 && session.place == "Gymnase A")
            #expect(session.objective == "Attaquer" && session.notes == "Filet")
            #expect(session.report.observations == "Bien" && session.report.followUp == "Servir")
            #expect(content.attendances.map(\.status) == [.absent])
            #expect(content.exemptions.map(\.endDay.text) == ["2026-12-20"])
            #expect(content.frameworks.first?.criteria.first?.levels.map(\.points) == [7.5])
            #expect(content.assessments.count == 1 && content.results.map(\.rank) == [1])
            #expect(content.grades.map(\.value) == [14.5])
            #expect(content.timeSlots.map(\.durationMinutes) == [55])
            #expect(content.breaks.map(\.name) == ["Noël"] && content.weekStarts.count == 1)
            #expect(content.phases.map(\.title) == ["Matchs"])
            #expect(content.equipment.map(\.quantity) == [24] && content.bookings.map(\.quantity) == [12])
            #expect(content.teams.map(\.name) == ["Bleue"])
            #expect(content.members.first?.teamID == content.teams.first?.id)
            #expect(content.library.map(\.title) == ["Site"])
            #expect(content.libraryUses.map(\.sessionID) == [sessionID])
            #expect(content.notebookPages.isEmpty)
        }

        // And the notebook can be written in it.
        let container = try SenseiDatabase.container(at: url, calendar: paris)
        let store = SenseiStore(context: container.mainContext, calendar: paris)
        try store.writePage(text: "Bon début", drawing: Data([1, 2]), of: try #require(try store.session(sessionID)))
        let saved = try BackupDatabase(context: ModelContext(container)).content().notebookPages
        #expect(saved.map(\.text) == ["Bon début"] && saved.map(\.drawing) == [Data([1, 2])])
    }

    /// Gives the id of the session. Written as version 1.0 does: with its version.
    private func writeVersion2() throws -> UUID {
        typealias Old = SenseiSchemaV2
        let schema = Schema(versionedSchema: Old.self)
        let container = try ModelContainer(
            for: schema, configurations: [ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)])
        let context = ModelContext(container)
        func add<Model: PersistentModel>(_ model: Model, _ fill: (Model) -> Void) -> Model {
            context.insert(model)
            fill(model)
            return model
        }
        let schoolClass = add(Old.SchoolClass()) { $0.name = "2de 4" }
        let student = add(Old.Student()) {
            $0.fullName = "Élève A"
            $0.schoolClass = schoolClass
        }
        _ = add(Old.StudentGroup()) {
            $0.name = "Groupe badminton"
            $0.students = [student]
        }
        let framework = add(Old.AssessmentFramework()) { $0.levelCount = 2 }
        let criterion = add(Old.FrameworkCriterion()) { $0.framework = framework }
        _ = add(Old.CriterionLevel()) {
            $0.points = 7.5
            $0.criterion = criterion
        }
        let sequence = add(Old.TeachingSequence()) {
            $0.activity = "Badminton"
            $0.startDayNumber = 20_261_214
            $0.schoolClass = schoolClass
            $0.framework = framework
        }
        let session = add(Old.ClassSession()) {
            $0.dayNumber = 20_261_214
            $0.isValidated = true
            $0.startMinute = 555
            $0.durationMinutes = 55
            $0.place = "Gymnase A"
            $0.objective = "Attaquer"
            $0.notes = "Filet"
            $0.observations = "Bien"
            $0.followUp = "Servir"
            $0.sequence = sequence
        }
        _ = add(Old.Attendance()) {
            $0.statusRaw = "absent"
            $0.student = student
            $0.session = session
        }
        _ = add(Old.Exemption()) {
            $0.startDayNumber = 20_261_215
            $0.endDayNumber = 20_261_220
            $0.student = student
        }
        let assessment = add(Old.Assessment()) { $0.sequence = sequence }
        _ = add(Old.CriterionResult()) {
            $0.rank = 1
            $0.assessment = assessment
            $0.criterion = criterion
            $0.student = student
        }
        _ = add(Old.Grade()) {
            $0.dayNumber = 20_261_214
            $0.value = 14.5
            $0.student = student
        }
        _ = add(Old.TimeSlot()) { $0.schoolClass = schoolClass }
        _ = add(Old.SchoolBreak()) {
            $0.name = "Noël"
            $0.startDayNumber = 20_261_219
            $0.endDayNumber = 20_270_103
        }
        _ = add(Old.WeekLetterStart()) { $0.dayNumber = 20_260_831 }
        _ = add(Old.SessionPhase()) {
            $0.title = "Matchs"
            $0.session = session
        }
        let item = add(Old.EquipmentItem()) { $0.quantity = 24 }
        _ = add(Old.EquipmentBooking()) {
            $0.quantity = 12
            $0.item = item
            $0.session = session
        }
        let team = add(Old.SessionTeam()) {
            $0.name = "Bleue"
            $0.session = session
        }
        _ = add(Old.TeamMember()) {
            $0.student = student
            $0.session = session
            $0.team = team
        }
        let link = add(Old.LibraryItem()) {
            $0.title = "Site"
            $0.link = "https://example.org"
        }
        _ = add(Old.LibraryUse()) {
            $0.item = link
            $0.session = session
        }
        try context.save()
        return session.id
    }

    /// The same board, whatever the time zone of the device.
    @Test func theDaysStayTheSameOnATrip() throws {
        let database = try TestDatabase()
        let schoolClass = database.schoolClass("2de 4")
        let student = database.student("Élève A", in: schoolClass)
        let sequence = try database.sequence(
            "Badminton", owner: .schoolClass(schoolClass), dates: [database.day(12, 14), database.day(12, 21)])
        let first = try #require(sequence.sessionsByDate.first)
        try database.store.addExemption(
            try #require(DayRange(start: database.day(12, 14), end: database.day(12, 14))), to: student)

        for zone in ["America/New_York", "Pacific/Auckland"] {
            let calendar = try Self.calendar(zone)
            let store = SenseiStore(context: database.context, calendar: calendar)
            let today = try #require(calendar.date(from: DateComponents(year: 2026, month: 12, day: 14, hour: 9)))
            let board = BoardSnapshot(sequence: sequence, store: store, today: today)
            #expect(board.sessions.map(\.day) == ["14/12", "21/12"])
            #expect(board.defaultSessionID == first.id)
            #expect(!store.needsValidation(first, today: today))
            #expect(store.mark(for: student, in: first)?.status == .exempt)
        }
    }
}
