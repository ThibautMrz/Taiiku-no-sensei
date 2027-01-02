import Foundation
import SenseiCore
import SwiftData
import Testing
import UniformTypeIdentifiers

@testable import Sensei

/// The two halves of the service with the plain content between them, in a form
/// that is easy to compare.
extension BackupService {
    fileprivate func export(now: Date) throws -> Data {
        try encodeBackup(content(), createdAt: now)
    }

    fileprivate func restore(_ file: Data) throws {
        try restore(decodeBackupFile(file).content)
    }
}

/// A class of 28 students with a sequence on 7 and 14 September, and a group
/// with a sequence of its own.
@MainActor
struct BackupServiceTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let service: BackupService
    let classe: SchoolClass
    let students: [Student]
    let group: StudentGroup
    let session1: ClassSession
    let session2: ClassSession
    let groupSession: ClassSession
    let now: Date

    private struct SaveFailure: Error {}

    init() throws {
        database = try TestDatabase()
        store = database.store
        context = database.context
        service = BackupService(context: context)
        now = try database.day(12, 28)
        let schoolClass = database.schoolClass("2de 4")
        classe = schoolClass
        var added: [Student] = []
        for number in 10..<38 { added.append(database.student("Élève \(number)", in: schoolClass)) }
        students = added
        group = database.group("Groupe badminton", students: [added[0], added[1]])
        let sequence = try database.sequence(
            "Badminton", owner: .schoolClass(schoolClass),
            dates: [database.day(9, 7), database.day(9, 14)])
        session1 = try #require(sequence.sessionsByDate.first)
        session2 = try #require(sequence.sessionsByDate.last)
        let groupSequence = try database.sequence(
            "Volley", owner: .group(group), dates: [database.day(9, 8)])
        groupSession = try #require(groupSequence.sessionsByDate.first)
    }

    private var failingService: BackupService {
        BackupService(
            store: SenseiStore(context: context, calendar: database.calendar) { _ in throw SaveFailure() })
    }

    /// Marks of every kind, an exemption, and archived objects.
    private func fill() throws {
        try store.setMark(AttendanceMark(status: .absent), for: students[0], in: session1)
        try store.setMark(AttendanceMark(forgotKit: true), for: students[1], in: session1)
        try store.validate(session1)
        let late = try #require(try store.addStudents(["Élève Z"], to: classe).first)
        try store.toggleAbsence(for: late, in: session1)
        try store.setMark(AttendanceMark(status: .absent), for: students[1], in: groupSession)
        try store.addExemption(
            try #require(DayRange(start: session1.date, end: session2.date)), to: students[2])
        try store.setArchived(true, for: students[3])
        let old = SchoolClass(
            name: "Tle 6", level: .terminale, track: .pro, schoolYear: "2025-2026", isArchived: true)
        context.insert(old)
        try addAssessment()
        try addPlanning()
        try store.writePage(text: "Bon début", drawing: Data([0, 1, 2, 255]), of: session1)
        try store.writePage(text: "Seulement du texte", drawing: nil, of: groupSession)
        try store.setColor(3, of: .schoolClass(classe))
        try store.setColor(0, of: .group(group))
        try context.save()
    }

    /// A framework of one criterion, followed by the sequence of the class, with a
    /// result of each kind and two grades.
    private func addAssessment() throws {
        let sequence = try #require(session1.sequence)
        let framework = AssessmentFramework(
            name: "Badminton 2de", activity: "Badminton", level: .seconde, track: nil, levelCount: 2)
        context.insert(framework)
        let criterion = FrameworkCriterion(name: "Servir", details: "Court et long", position: 0, gradeMoment: .formative)
        context.insert(criterion)
        criterion.framework = framework
        for (rank, points) in [(1, 0), (2, 7.5)] {
            let level = CriterionLevel(rank: rank, details: "Niveau \(rank)", points: points)
            context.insert(level)
            level.criterion = criterion
        }
        sequence.framework = framework
        for (moment, rank) in [(AssessmentMoment.diagnostic, nil), (.final, 2)] as [(AssessmentMoment, Int?)] {
            let assessment = Assessment(moment: moment, day: rank == nil ? nil : session2.day)
            context.insert(assessment)
            assessment.sequence = sequence
            let result = CriterionResult(rank: rank)
            context.insert(result)
            result.assessment = assessment
            result.criterion = criterion
            result.student = students[0]
        }
        for isCorrection in [true, false] {
            let grade = Grade(title: "Note", day: session2.day, value: 14.5, isCorrection: isCorrection)
            context.insert(grade)
            grade.student = students[0]
            if isCorrection { grade.sequence = sequence }
        }
    }

    /// Something of each kind, some of it archived or cancelled.
    private func addPlanning() throws {
        let time = try #require(LessonTime(start: 840, duration: 115))
        try store.addSlot(WeeklySlot(weekday: 1, time: time, place: "Gymnase A"), to: .schoolClass(classe))
        let group = try #require(groupSession.sequence?.group)
        try store.addSlot(WeeklySlot(weekday: 4, cycle: .b, time: time), to: .group(group))
        try store.addBreak(named: "Noël", days: store.day(database.day(12, 19))...store.day(database.day(1, 3, year: 2027)))
        try store.startWeeksA(on: store.day(database.day(8, 31)))
        try store.move(session2, to: session2.date, time: time, place: "Gymnase A")
        try store.setCancelled(true, for: session2)
        try store.prepare(
            session2, objective: "Attaquer", notes: "Apporter le filet",
            phases: [
                PhaseDraft(title: "Échauffement", durationMinutes: 15), PhaseDraft(title: "Matchs", details: "3 contre 3"),
            ])
        let document = LibraryItem(
            title: "Ateliers", activity: "Badminton", kind: .pdf, fileHash: String(repeating: "0a", count: 32),
            fileName: "Ateliers.pdf", byteCount: 12)
        context.insert(document)
        let uses = [LibraryUse(), LibraryUse()]
        for use in uses {
            context.insert(use)
            use.item = document
        }
        uses[0].session = session2
        uses[1].sequence = session2.sequence
        let item = try store.createItem(named: "Volants", quantity: 24)
        try store.book(12, of: item, for: session2)
        try store.setReady(true, for: try #require(session2.bookings?.first))
        try store.update(try store.createItem(named: "Filet", quantity: 1), name: "Filet", quantity: 1, isArchived: true)
    }

    /// What is really saved, read past the objects in memory.
    private func savedData() throws -> Data {
        try BackupService(context: ModelContext(database.container)).export(now: now)
    }

    // MARK: Refused files

    @Test func badFileKeepsCurrentData() throws {
        #expect(throws: BackupError.corrupt) { try service.restore(Data("abc".utf8)) }
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 28)
        #expect(!context.hasChanges)
    }

    @Test func newerFileKeepsCurrentData() throws {
        let before = try service.export(now: now)
        let newer = Data(#"{"formatVersion":5,"content":{"videos":[]}}"#.utf8)

        #expect(throws: BackupError.newerVersion(5)) { try service.restore(newer) }
        #expect(try service.export(now: now) == before)
        #expect(!context.hasChanges)
    }

    // MARK: Restored files

    @Test func restoreReplacesEverything() throws {
        let saved = try service.export(now: now)
        try store.delete(classe)
        try service.restore(saved)
        #expect(try service.export(now: now) == saved)
        #expect(try savedData() == saved)
        #expect(!context.hasChanges)
    }

    @Test func everyValueIsBackAfterARestore() throws {
        try fill()
        let saved = try service.export(now: now)
        let classID = classe.id
        _ = database.schoolClass("2de 9")
        try store.setMark(AttendanceMark(), for: students[0], in: session1)

        try service.restore(saved)

        #expect(try service.export(now: now) == saved)
        let classes = try context.fetch(FetchDescriptor<SchoolClass>())
        #expect(Set(classes.map(\.name)) == ["2de 4", "Tle 6"])
        let old = try #require(classes.first { $0.name == "Tle 6" })
        #expect(old.isArchived && old.level == .terminale && old.track == .pro)
        let restored = try #require(classes.first { $0.id == classID })
        #expect(restored.students?.count == 29)
        let sequence = try #require(restored.sequences?.first)
        let session = try #require(sequence.sessionsByDate.first)
        #expect(session.isValidated)
        #expect(session.date == (try database.day(9, 7)))

        let byName = Dictionary(uniqueKeysWithValues: (restored.students ?? []).map { ($0.fullName, $0) })
        let absent = try #require(byName["Élève 10"])
        #expect(store.mark(for: absent, in: session)?.status == .absent)
        #expect(Set((absent.groups ?? []).map(\.name)) == ["Groupe badminton"])
        #expect(store.mark(for: try #require(byName["Élève 11"]), in: session)?.forgotKit == true)
        #expect(store.mark(for: try #require(byName["Élève 12"]), in: session)?.status == .exempt)
        #expect(byName["Élève 13"]?.isArchived == true)
        // Added after the validation: a second tap takes this student out again.
        let late = try #require(byName["Élève Z"])
        #expect(store.mark(for: late, in: session)?.status == .absent)
        try store.toggleAbsence(for: late, in: session)
        #expect(store.mark(for: late, in: session) == nil)
    }

    @Test func aFileRestoresAnEmptyDevice() throws {
        try fill()
        let saved = try service.export(now: now)
        let other = try TestDatabase()
        let otherService = BackupService(context: other.context)

        try otherService.restore(saved)

        #expect(try otherService.export(now: now) == saved)
    }

    /// As in a file made after two devices were synchronised: an absence noted twice
    /// counts once.
    @Test func twoMarksOfOneStudentInOneSessionBecomeOne() async throws {
        try store.validate(session1)
        var changed = try service.content()
        changed.attendances.append(
            .init(
                id: UUID(), status: .absent, forgotKit: false, isManual: true, studentID: students[0].id,
                sessionID: session1.id))
        let file = try decodeBackupFile(encodeBackup(changed, createdAt: now))
        #expect(file.duplicateCount == 1)

        try await rehearseRestore(file)
        try service.restore(file.content)

        #expect(try context.fetchCount(FetchDescriptor<Attendance>()) == 28)
        let restored = try context.fetch(FetchDescriptor<Student>())
        let student = try #require(restored.first { $0.id == file.content.attendances.first { $0.status == .absent }?.studentID })
        #expect(store.totals(for: student, in: nil).absences == 1)
    }

    /// Two marks already in the database do not go into the file.
    @Test func anExportHasNoDuplicate() throws {
        for status in [AttendanceStatus.present, .absent] {
            let record = Attendance(mark: AttendanceMark(status: status), isManual: true)
            context.insert(record)
            record.student = students[0]
            record.session = session1
        }
        try context.save()
        #expect(try service.content().attendances.map(\.status) == [.absent])
    }

    @Test func assessmentsAreBackAfterARestore() throws {
        try fill()
        try service.restore(service.export(now: now))

        let sequence = try #require(try context.fetch(FetchDescriptor<TeachingSequence>()).first { $0.framework != nil })
        let criterion = try #require(sequence.framework?.criteria?.first)
        #expect(sequence.framework?.level == .seconde)
        #expect(criterion.gradeMoment == .formative)
        #expect(Set((criterion.levels ?? []).map(\.points)) == [0, 7.5])
        let results = (sequence.assessments ?? []).flatMap { $0.results ?? [] }
        #expect(results.count == 2)
        #expect(results.contains { $0.rank == nil } && results.contains { $0.rank == 2 })
        #expect(results.allSatisfy { $0.student?.fullName == "Élève 10" && $0.criterion?.id == criterion.id })
        #expect(sequence.grades?.map(\.value) == [14.5])
        #expect(results.first?.student?.grades?.count == 2)
    }

    @Test func thePlanningIsBackAfterARestore() throws {
        try fill()
        try service.restore(service.export(now: now))

        let session = try #require(try context.fetch(FetchDescriptor<ClassSession>()).first { $0.isCancelled })
        #expect(session.time == LessonTime(start: 840, duration: 115))
        #expect(session.place == "Gymnase A" && session.objective == "Attaquer" && session.notes == "Apporter le filet")
        #expect(session.phaseDrafts.map(\.title) == ["Échauffement", "Matchs"])
        #expect(session.libraryUses?.map { $0.item?.fileName } == ["Ateliers.pdf"])
        #expect(session.sequence?.libraryUses?.count == 1)
        let booking = try #require(session.bookings?.first)
        #expect(booking.isReady && booking.quantity == 12 && booking.item?.name == "Volants")
        let slots = try context.fetch(FetchDescriptor<TimeSlot>())
        #expect(slots.count == 2 && slots.contains { $0.group != nil && $0.slot?.cycle == .b })
        #expect(try context.fetch(FetchDescriptor<SchoolBreak>()).map(\.name) == ["Noël"])
        #expect(try store.weekLetters().firstWeeks.count == 1)
        #expect(try context.fetch(FetchDescriptor<EquipmentItem>()).filter(\.isArchived).map(\.name) == ["Filet"])
    }

    @Test func deletingTheClassErasesItsPlanningAndKeepsTheEquipment() throws {
        try fill()
        try store.delete(classe)
        #expect(try context.fetchCount(FetchDescriptor<SessionPhase>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<EquipmentBooking>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<EquipmentItem>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<LibraryUse>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<LibraryItem>()) == 1)
        #expect(try context.fetch(FetchDescriptor<TimeSlot>()).map { $0.group != nil } == [true])
    }

    /// Deleting a class erases what its students did, and keeps the framework.
    @Test func deletingTheClassErasesItsAssessments() throws {
        try fill()
        try store.delete(classe)
        #expect(try context.fetchCount(FetchDescriptor<Assessment>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<CriterionResult>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Grade>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<AssessmentFramework>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<CriterionLevel>()) == 2)
    }

    @Test func deletingTheSequenceKeepsTheGradesThatStandAlone() throws {
        try fill()
        try store.delete(try #require(session1.sequence))
        #expect(try context.fetchCount(FetchDescriptor<Assessment>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<CriterionResult>()) == 0)
        #expect(try context.fetch(FetchDescriptor<Grade>()).map(\.isCorrection) == [false])
    }

    @Test func anAbsentStudentHasNoForgottenKit() throws {
        var content = try decodeBackup(service.export(now: now))
        content.attendances = [
            .init(
                id: UUID(), status: .absent, forgotKit: true, isManual: true, studentID: students[0].id,
                sessionID: session1.id)
        ]

        try service.restore(encodeBackup(content, createdAt: now))

        let record = try #require(try context.fetch(FetchDescriptor<Attendance>()).first)
        #expect(record.mark == AttendanceMark(status: .absent))
        #expect(!record.forgotKit)
    }

    // MARK: Failed save

    @Test func failedRestoreKeepsEverything() throws {
        let other = try service.export(now: now)
        try fill()
        let before = try service.export(now: now)

        #expect(throws: SaveFailure.self) { try failingService.restore(other) }

        #expect(!context.hasChanges)
        #expect(try service.export(now: now) == before)
        #expect(try savedData() == before)
        // The objects on screen are still the right ones.
        #expect(!classe.isGone)
        #expect(classe.name == "2de 4")
        #expect(classe.students?.count == 29)
        #expect(classe.sequences?.count == 1)
        #expect(session1.attendances?.count == 29)
        #expect(Set((group.students ?? []).map(\.id)) == [students[0].id, students[1].id])
        #expect(store.mark(for: students[0], in: session1)?.status == .absent)
        #expect(store.mark(for: students[2], in: session2)?.status == .exempt)

        // Nothing is left half done: the same file can then be restored.
        try service.restore(other)
        #expect(try service.export(now: now) == other)
        #expect(try savedData() == other)
    }

    // MARK: Exported files

    @Test func whatLostItsOwnerDoesNotSpoilTheFile() throws {
        let before = try service.export(now: now)
        let session = ClassSession(day: store.day(now))
        let record = Attendance()
        context.insert(session)
        context.insert(record)
        record.session = session
        record.student = students[0]
        context.insert(Attendance())
        let reversed = Exemption(startDay: store.day(now), endDay: store.day(try database.day(12, 1)))
        context.insert(reversed)
        reversed.student = students[0]
        // An assessment without a sequence, and results that lost a side.
        let assessment = Assessment(moment: .final)
        context.insert(assessment)
        let result = CriterionResult(rank: 1)
        context.insert(result)
        result.assessment = assessment
        result.student = students[0]
        context.insert(CriterionResult(rank: 1))
        context.insert(Grade(day: store.day(now), value: 12, isCorrection: false))
        try context.save()

        #expect(try service.export(now: now) == before)
    }

    // MARK: Encrypted files

    private var key: RecoveryKey {
        get throws { try #require(RecoveryKey(text: "TEST-TEST-TEST-TEST-TEST-TEST-TEST-1234")) }
    }

    private var otherKey: RecoveryKey {
        get throws { try #require(RecoveryKey(text: "TEST-TEST-TEST-TEST-TEST-TEST-TEST-1235")) }
    }

    /// Writes this file in a place of its own, for the time of `work`.
    private func withFile(_ data: Data, _ work: (URL) async throws -> Void) async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).senseibackup")
        try data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        try await work(url)
    }

    private func envelope(of data: Data) throws -> BackupEnvelope {
        guard case .encrypted(let envelope) = try backupFileKind(data) else { throw BackupError.corrupt }
        return envelope
    }

    /// From the data of one device to that of another, through a real file.
    @Test func anEncryptedFileRestoresAnotherDevice() async throws {
        try fill()
        let backup = try await prepareBackup(service.content(), createdAt: now, key: key)
        let text = String(decoding: backup.file, as: UTF8.self)
        #expect(!text.contains("lève") && !text.contains("2de 4") && !text.contains("schoolClasses"))

        var opened: BackupFileContent?
        try await withFile(backup.file) { url in
            guard case .encrypted(let envelope) = try await readBackup(at: url) else {
                Issue.record("The file is not encrypted")
                return
            }
            opened = try await openBackup(envelope, with: key)
        }
        let file = try #require(opened)
        #expect(file.createdAt == now)
        try await rehearseRestore(file)

        let other = try TestDatabase()
        let otherService = BackupService(context: other.context)
        try otherService.restore(file.content)

        #expect(try otherService.export(now: now) == service.export(now: now))
        #expect(try otherService.counts() == service.counts())
        // Links, hand-set marks, archives and exemptions, one by one.
        let restored = try other.context.fetch(FetchDescriptor<Student>())
        let byName = Dictionary(uniqueKeysWithValues: restored.map { ($0.fullName, $0) })
        let absent = try #require(byName["Élève 10"])
        #expect(absent !== students[0] && absent.id == students[0].id)
        #expect(absent.schoolClass?.name == "2de 4")
        #expect(absent.groups?.map(\.name) == ["Groupe badminton"])
        let record = try #require(absent.attendances?.first { $0.session?.id == session1.id })
        #expect(record.isManual && record.mark.status == .absent)
        #expect(byName["Élève 12"]?.exemptions?.first?.endDate == session2.date)
        #expect(byName["Élève 12"]?.attendances?.first?.isManual == false)
        #expect(byName["Élève 13"]?.isArchived == true)
        #expect(byName["Élève Z"]?.attendances?.first?.isLateAddition == true)
        let classes = try other.context.fetch(FetchDescriptor<SchoolClass>())
        #expect(classes.first { $0.name == "Tle 6" }?.isArchived == true)
    }

    @Test func twoCopiesOfTheSameDataAreNotTheSameFile() async throws {
        let first = try await prepareBackup(service.content(), createdAt: now, key: key)
        let second = try await prepareBackup(service.content(), createdAt: now, key: key)
        #expect(first.plain == second.plain)
        #expect(first.file != second.file)
        #expect(try envelope(of: first.file).salt != envelope(of: second.file).salt)
    }

    @Test func anotherKeyOpensNothing() async throws {
        let backup = try await prepareBackup(service.content(), createdAt: now, key: key)
        let envelope = try envelope(of: backup.file)
        let otherKey = try otherKey
        await #expect(throws: BackupCipherError.wrongKey) {
            _ = try await openBackup(envelope, with: otherKey)
        }
    }

    @Test func aBadFileIsRefusedBeforeAnyChange() async throws {
        let before = try service.export(now: now)
        let whole = try await prepareBackup(service.content(), createdAt: now, key: key).file
        for bad in [Data(), Data("abc".utf8), Data(whole.dropLast()), Data(whole.prefix(whole.count / 2))] {
            try await withFile(bad) { url in
                await #expect(throws: BackupError.corrupt) { _ = try await readBackup(at: url) }
            }
        }
        try await withFile(Data(#"{"formatVersion":5,"sealed":1}"#.utf8)) { url in
            await #expect(throws: BackupError.newerVersion(5)) { _ = try await readBackup(at: url) }
        }
        #expect(try service.export(now: now) == before)
        #expect(!context.hasChanges)
    }

    /// Made before the backups were encrypted.
    @Test func anOldPlainFileNeedsNoKey() async throws {
        try fill()
        let plain = try service.export(now: now)
        try await withFile(plain) { url in
            guard case .plain(let file) = try await readBackup(at: url) else {
                Issue.record("The file is taken for an encrypted one")
                return
            }
            #expect(file.createdAt == now)
            try await rehearseRestore(file)
            let other = try TestDatabase()
            try BackupService(context: other.context).restore(file.content)
            #expect(try BackupService(context: other.context).export(now: now) == plain)
        }
    }

    /// One byte more than allowed, and the file is refused though it is a good one.
    @Test func aFileThatIsTooLargeIsRefused() async throws {
        let backup = try await prepareBackup(service.content(), createdAt: now, key: key)
        try await withFile(backup.file) { url in
            _ = try await readBackup(at: url, maximumSize: backup.file.count)
            await #expect(throws: BackupError.tooLarge) {
                _ = try await readBackup(at: url, maximumSize: backup.file.count - 1)
            }
        }
        // Nothing is drawn here: the limit is that of the whole file.
        let (content, sameKey, size) = (try service.content(), try key, backup.file.count)
        await #expect(throws: BackupError.tooLarge) {
            _ = try await prepareBackup(content, createdAt: now, key: sameKey, maximumSize: size - 1)
        }
        #expect(maximumBackupSize == 200_000_000)
    }

    /// The key of the device, then the reason to ask for that of the file.
    @Test func theKeyOfTheFileIsAskedForOnlyWhenNeeded() async throws {
        let backup = try await prepareBackup(service.content(), createdAt: now, key: key)
        let envelope = try envelope(of: backup.file)
        func request(_ store: any RecoveryKeyStore) async throws -> KeyRequest? {
            switch try await openBackup(envelope, on: DeviceKey(store: store)) {
            case .opened(let file):
                #expect(file.createdAt == now)
                return nil
            case .needsKey(let request): return request
            }
        }

        #expect(try await request(InMemoryRecoveryKeyStore(key)) == nil)
        #expect(try await request(InMemoryRecoveryKeyStore(otherKey)) == .otherKey)
        #expect(try await request(InMemoryRecoveryKeyStore()) == .noDeviceKey)
        // A backup is refused then, but not a restore.
        let unreadable = UnreadableRecoveryKeyStore()
        #expect(throws: (any Error).self) { try DeviceKey(store: unreadable).readOrCreate() }
        #expect(try await request(unreadable) == .unreadableDeviceKey)
        #expect(try await openBackup(envelope, with: key).createdAt == now)

        // The right key does not hide that the content is damaged.
        let damaged = BackupEnvelope(
            salt: envelope.salt, keyCheck: envelope.keyCheck, sealed: Data(envelope.sealed.dropLast()))
        let device = DeviceKey(store: InMemoryRecoveryKeyStore(try key))
        await #expect(throws: BackupCipherError.damaged) { _ = try await openBackup(damaged, on: device) }
    }

    // MARK: Trial in memory

    @Test func theTrialLeavesTheRealDataAlone() async throws {
        let before = try service.export(now: now)
        let id = UUID()
        let file = BackupFileContent(
            createdAt: now,
            content: BackupContent(schoolClasses: [
                .init(
                    id: id, name: "1re 1", level: .premiere, track: .gt, schoolYear: "2026-2027",
                    isArchived: false)
            ]))

        try await rehearseRestore(file)

        #expect(!context.hasChanges)
        #expect(try service.export(now: now) == before)
        #expect(try savedData() == before)
        #expect(BackupCounts(file.content).students == 0)
        #expect(
            try service.counts()
                == BackupCounts(schoolClasses: 1, groups: 1, students: 28, sequences: 2, sessions: 3))
    }

    @Test func theTrialAcceptsWhatARestoreCorrects() async throws {
        var content = try service.content()
        content.attendances = [
            .init(
                id: UUID(), status: .absent, forgotKit: true, isManual: true, studentID: students[0].id,
                sessionID: session1.id)
        ]
        try await rehearseRestore(BackupFileContent(createdAt: now, content: content))
    }

    /// A sequence of a class and of a group at once: it would come back otherwise.
    @Test func theTrialRefusesWhatDoesNotComeBackTheSame() async throws {
        var content = try service.content()
        for index in content.sequences.indices {
            content.sequences[index].schoolClassID = classe.id
            content.sequences[index].groupID = group.id
        }
        let file = BackupFileContent(createdAt: now, content: content)
        await #expect(throws: BackupError.corrupt) { try await rehearseRestore(file) }
    }

    // MARK: Written file

    @Test func onlyTheRightFileIsVerified() async throws {
        let backup = try await prepareBackup(service.content(), createdAt: now, key: key)
        let sameWithAnotherKey = try await prepareBackup(service.content(), createdAt: now, key: otherKey)
        let anotherDay = try await prepareBackup(
            service.content(), createdAt: now.addingTimeInterval(86_400), key: key)

        try await withFile(backup.file) { url in #expect(await isVerified(backup, writtenAt: url)) }
        let others = [
            sameWithAnotherKey.file, anotherDay.file, backup.plain, Data(backup.file.dropLast(9)), Data(),
        ]
        for other in others {
            try await withFile(other) { url in #expect(await !isVerified(backup, writtenAt: url)) }
        }
        let missing = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).senseibackup")
        #expect(await !isVerified(backup, writtenAt: missing))
    }

    // MARK: Files and texts

    @Test func theFileTypeIsDeclaredByTheApp() throws {
        #expect(UTType.senseiBackup.preferredFilenameExtension == "senseibackup")
        #expect(UTType.senseiBackup.conforms(to: .data))
        #expect(UTType(filenameExtension: "senseibackup") == .senseiBackup)
    }

    @Test func aFileIsReadWhereItIs() async throws {
        let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).senseibackup")
        try Data("abc".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(try await readBackupFile(at: url) == Data("abc".utf8))
        await #expect(throws: (any Error).self) {
            try await readBackupFile(at: url.appendingPathExtension("missing"))
        }
    }

    @Test func everyProblemTellsThatTheDataIsKept() {
        #expect(BackupProblem(reading: BackupError.corrupt) == .damaged)
        #expect(BackupProblem(reading: BackupError.newerVersion(2)) == .newerVersion)
        #expect(BackupProblem(reading: BackupError.tooLarge) == .fileTooLarge)
        #expect(BackupProblem(writing: BackupError.tooLarge) == .backupTooLarge)
        #expect(BackupProblem.backupTooLarge.message.contains("200 Mo. Aucune nouvelle sauvegarde n'a été créée."))
        #expect(!BackupProblem.backupTooLarge.message.contains("dessin"))
        #expect(BackupProblem(reading: BackupError.drawingTooLarge) == .drawingTooLarge)
        #expect(BackupProblem(reading: CocoaError(.fileReadNoPermission)) == .unreadable)
        #expect(BackupProblem(reading: BackupCipherError.damaged) == .damaged)
        for problem in BackupProblem.allCases {
            #expect(problem.message.hasSuffix("Tes données actuelles sont conservées."))
        }
        #expect(BackupProblem.newerVersion.message.contains("version plus récente de l'appli"))
        #expect(BackupProblem.damaged.message.contains("abîmé"))
    }

    /// A damaged salt looks like a wrong key.
    @Test func aWrongKeyMayAlsoBeADamagedFile() {
        #expect(TypedKeyProblem.wrong.message.contains("n'ouvre pas ce fichier"))
        #expect(TypedKeyProblem.wrong.message.contains("le fichier est abîmé"))
        #expect(TypedKeyProblem.incomplete.message.contains("pas complète"))
    }

    @Test func noSpaceLeftHasItsOwnMessage() {
        let causes: [any Error] = [
            CocoaError(.fileWriteOutOfSpace), POSIXError(.ENOSPC),
            // As the system may wrap it.
            NSError(
                domain: NSCocoaErrorDomain, code: CocoaError.fileWriteUnknown.rawValue,
                userInfo: [NSUnderlyingErrorKey: NSError(domain: NSPOSIXErrorDomain, code: Int(ENOSPC))]),
        ]
        for cause in causes { #expect(BackupProblem(writing: cause) == .noSpace) }
        #expect(BackupProblem.noSpace.message.contains("plus assez de place"))
        #expect(BackupProblem(writing: CocoaError(.fileWriteNoPermission)) == .notWritten)
        #expect(BackupProblem(writing: CocoaError(.fileWriteUnknown)) == .notWritten)
    }
}

struct LastBackupTests {
    @Test func theLineFollowsCopiesChecksAndRestores() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        func value(_ key: String) -> Double? { defaults.object(forKey: key) as? Double }
        func state() throws -> LastCopy {
            LastBackup.state(
                last: try #require(value("last")), verified: value(LastBackup.verifiedKey(for: "last")),
                restored: value(LastBackup.restoredKey(for: "last")))
        }
        let first = Date(timeIntervalSinceReferenceDate: 1000)
        let now = first.addingTimeInterval(500)

        LastBackup.recordCopy(of: first, in: defaults, key: "last")
        #expect(try state() == .unverified)
        LastBackup.recordCheck(of: first, in: defaults, key: "last")
        #expect(try state() == .verified)
        LastBackup.recordCopy(of: first.addingTimeInterval(1), in: defaults, key: "last")
        #expect(try state() == .unverified)

        // The very copy verified above: its data was taken back all the same.
        LastBackup.recordRestore(of: first, now: now, in: defaults, key: "last")
        #expect(try state() == .restored)
        #expect(value("last") == 1000)
        // Until the next copy, even one of the same date.
        LastBackup.recordCopy(of: first, in: defaults, key: "last")
        #expect(try state() != .restored)
        // From a device whose clock is ahead.
        LastBackup.recordRestore(of: now.addingTimeInterval(60), now: now, in: defaults, key: "last")
        #expect(try state() == .restored)
        #expect(value("last") == 1500)

        // A view would not follow a key with a dot.
        let keys = [LastBackup.key, LastBackup.verifiedKey, LastBackup.restoredKey]
        #expect(Set(keys).count == 3 && !keys.contains { $0.contains(".") })
    }

    @Test func aRestoreTakesTheDateOfTheFile() {
        let now = Date(timeIntervalSinceReferenceDate: 1000)
        #expect(LastBackup.seconds(restoring: Date(timeIntervalSinceReferenceDate: 400), now: now) == 400)
        // Made by a device whose clock is ahead.
        #expect(LastBackup.seconds(restoring: Date(timeIntervalSinceReferenceDate: 4000), now: now) == 1000)
        #expect(LastBackup.date(400) == Date(timeIntervalSinceReferenceDate: 400))
        #expect(LastBackup.date(nil) == nil)
    }

    @Test func demoArgumentsSetTheLastBackup() throws {
        let name = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let now = Date.now
        func last(after arguments: [String]) -> Date? {
            LastBackup.prepareDemo(for: ["Sensei"] + arguments, in: defaults, now: now)
            return LastBackup.date(defaults.object(forKey: LastBackup.demoKey) as? Double)
        }

        #expect(last(after: ["-no-backup"]) == nil)
        #expect(last(after: ["-demo"]) == now)
        #expect(last(after: ["-demo-keep", "-no-backup"]) == now)
        let old = try #require(last(after: ["-demo", "-old-backup"]))
        #expect(backupIsDue(last: old, now: now, hasData: true, calendar: .current))
        #expect(last(after: ["-demo", "-no-backup"]) == nil)
    }
}
