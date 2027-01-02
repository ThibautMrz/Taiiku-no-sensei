import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// A whole year in a database on the disk: 8 classes of 30 students, 36 sessions
/// each and all the marks. The times are printed, not checked: they depend on the
/// Mac, and an iPad has others.
@MainActor
struct FullYearTests {
    private static let classCount = 8, studentCount = 30, sessionCount = 36, sequenceCount = 4

    private let calendar: Calendar
    private let now: Date

    init() throws {
        var paris = Calendar(identifier: .gregorian)
        paris.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        calendar = paris
        now = try #require(paris.date(from: DateComponents(year: 2027, month: 6, day: 30, hour: 18)))
    }

    /// Only fictitious students. Each class has its sequences one after the other.
    private func fullYear() throws -> BackupContent {
        let start = try #require(calendar.date(from: DateComponents(year: 2026, month: 9, day: 1)))
        let perSequence = Self.sessionCount / Self.sequenceCount
        var year = BackupContent()
        for number in 1...Self.classCount {
            let schoolClass = BackupContent.SchoolClass(
                id: UUID(), name: "2de \(number)", level: .seconde, track: .gt, schoolYear: "2026-2027",
                isArchived: false)
            year.schoolClasses.append(schoolClass)
            let students = (1...Self.studentCount).map {
                BackupContent.Student(
                    id: UUID(), fullName: "Élève \(number)-\($0)", isArchived: false,
                    schoolClassID: schoolClass.id)
            }
            year.students += students
            year.exemptions.append(
                BackupContent.Exemption(
                    id: UUID(), startDay: SchoolDay(start, calendar: calendar),
                    endDay: SchoolDay(
                        try #require(calendar.date(byAdding: .day, value: 20, to: start)), calendar: calendar),
                    studentID: students[0].id))
            for week in 0..<Self.sessionCount {
                let date = try #require(calendar.date(byAdding: .day, value: 7 * week + number % 5, to: start))
                if week % perSequence == 0 {
                    year.sequences.append(
                        BackupContent.TeachingSequence(
                            id: UUID(), title: "Séquence \(week / perSequence + 1)", activity: "Badminton",
                            objective: "", startDay: SchoolDay(date, calendar: calendar), schoolClassID: schoolClass.id, groupID: nil))
                }
                let session = BackupContent.ClassSession(
                    id: UUID(), day: SchoolDay(date, calendar: calendar), isValidated: true,
                    sequenceID: try #require(year.sequences.last).id)
                year.sessions.append(session)
                for (place, student) in students.enumerated() {
                    let isAbsent = (place + week) % 11 == 0
                    let forgotKit = !isAbsent && (place + week) % 7 == 0
                    year.attendances.append(
                        BackupContent.Attendance(
                            id: UUID(), status: isAbsent ? .absent : .present, forgotKit: forgotKit,
                            isManual: isAbsent || forgotKit, studentID: student.id, sessionID: session.id))
                }
            }
        }
        return year
    }

    /// 300 drawn pages of 200 KB, which nothing can compress: more than a real year.
    @Test func aYearOfDrawnPagesIsExportedAndRestored() async throws {
        let directory = URL.temporaryDirectory.appending(path: "DrawnYear-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        var year = BackupContent()
        let day = SchoolDay(now, calendar: calendar)
        let schoolClass = BackupContent.SchoolClass(
            id: UUID(), name: "2de 1", level: .seconde, track: .gt, schoolYear: "2026-2027", isArchived: false)
        let sequence = BackupContent.TeachingSequence(
            id: UUID(), title: "", activity: "Badminton", objective: "", startDay: day,
            schoolClassID: schoolClass.id, groupID: nil)
        year.schoolClasses = [schoolClass]
        year.sequences = [sequence]
        var generator = SystemRandomNumberGenerator()
        for number in 0..<300 {
            let session = BackupContent.ClassSession(
                id: UUID(), day: day.adding(days: number), isValidated: true, sequenceID: sequence.id)
            year.sessions.append(session)
            let words = (0..<25_000).map { _ in generator.next() as UInt64 }
            year.notebookPages.append(
                BackupContent.NotebookPage(
                    id: UUID(), sessionID: session.id, text: "Page \(number)",
                    drawing: words.withUnsafeBytes { Data($0) }))
        }
        let container = try SenseiDatabase.container(at: directory.appending(path: "Sensei.store"))
        let service = BackupService(context: container.mainContext)
        try timed("drawn pages, restore (main thread)") { try service.restore(year) }
        let content = try timed("drawn pages, read (main thread)") {
            try BackupService(context: ModelContext(container)).content()
        }
        let key = try #require(RecoveryKey(bytes: Data(1...20)))
        var start = ContinuousClock.now
        let backup = try await prepareBackup(content, createdAt: now, key: key)
        report("drawn pages, encode, encrypt and check", since: start)
        print("FULL YEAR drawn pages, file: \(backup.file.count) bytes, limit \(maximumBackupSize)")
        guard case .encrypted(let envelope) = try backupFileKind(backup.file) else {
            Issue.record("The file is not encrypted")
            return
        }
        start = .now
        let file = try await openBackup(envelope, with: key)
        try await rehearseRestore(file)
        report("drawn pages, open and try", since: start)
        print("FULL YEAR drawn pages, peak memory of all the tests: \(peakMemory() / 1_000_000) MB")
        #expect(Set(file.content.notebookPages.map(\.drawing)) == Set(year.notebookPages.map(\.drawing)))
    }

    private func peakMemory() -> Int64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? info.ledger_phys_footprint_peak : -1
    }

    /// Runs `work` and prints how long it took, to be read in the log of the run.
    private func timed<Result>(_ name: String, _ work: () throws -> Result) rethrows -> Result {
        let start = ContinuousClock.now
        let result = try work()
        report(name, since: start)
        return result
    }

    private func report(_ name: String, since start: ContinuousClock.Instant) {
        let milliseconds = (ContinuousClock.now - start) / .milliseconds(1)
        print("FULL YEAR \(name): \(Int(milliseconds)) ms")
    }

    @Test func aFullYearIsExportedAndRestored() async throws {
        let directory = URL.temporaryDirectory.appending(path: "FullYear-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Sensei.store")
        let year = try fullYear()
        #expect(year.attendances.count == 8640)

        // The year on the device. An empty device takes the same time.
        let container = try SenseiDatabase.container(at: url)
        let context = container.mainContext
        let service = BackupService(context: context)
        try timed("restore on an empty device (main thread)") { try service.restore(year) }

        // Read again by a context that knows nothing yet, as after a launch.
        let reopened = BackupService(context: ModelContext(container))
        let content = try timed("read for an export (main thread)") { try reopened.content() }
        let key = try #require(RecoveryKey(bytes: Data(1...20)))
        var start = ContinuousClock.now
        let backup = try await prepareBackup(content, createdAt: now, key: key)
        report("encode, encrypt and check", since: start)
        print("FULL YEAR file: \(backup.file.count) bytes")

        guard case .encrypted(let envelope) = try backupFileKind(backup.file) else {
            Issue.record("The file is not encrypted")
            return
        }
        start = .now
        let file = try await openBackup(envelope, with: key)
        report("open the file", since: start)
        start = .now
        try await rehearseRestore(file)
        report("trial in memory", since: start)

        // Over the same data: all is deleted, then written again.
        try timed("restore over a full year (main thread)") { try service.restore(file.content) }
        #expect(!context.hasChanges)

        // Compared from the file on the disk, past every object in memory.
        let saved = try BackupService(context: ModelContext(SenseiDatabase.container(at: url))).content()
        #expect(try encodeBackup(saved, createdAt: now) == encodeBackup(year, createdAt: now))
        #expect(BackupCounts(saved) == BackupCounts(year))

        // What else reads whole tables.
        let store = SenseiStore(context: context, calendar: calendar)
        let first = try #require(try context.fetch(FetchDescriptor<SchoolClass>()).first)
        let sequence = try #require(first.sequences?.first)
        let board = timed("board of a sequence (main thread)") {
            BoardSnapshot(sequence: sequence, store: store, today: now)
        }
        #expect(board.rows.count == Self.studentCount)
        let session = try #require(sequence.sessionsByDate.first)
        try timed("delete a session (main thread)") { try store.delete(session) }
        try timed("delete a class (main thread)") { try store.delete(first) }
        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 8640 / 8 * 7)
    }
}
