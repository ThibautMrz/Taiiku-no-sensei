import Foundation
import SenseiCore
import SwiftData

enum SequenceOwner {
    case schoolClass(SchoolClass)
    case group(StudentGroup)

    var students: [Student] {
        switch self {
        case .schoolClass(let schoolClass): schoolClass.students ?? []
        case .group(let group): group.students ?? []
        }
    }

    var sequences: [TeachingSequence] {
        switch self {
        case .schoolClass(let schoolClass): schoolClass.sequences ?? []
        case .group(let group): group.sequences ?? []
        }
    }
}

extension TeachingSequence {
    /// Nil only for a sequence that lost both its class and its group.
    var owner: SequenceOwner? {
        if let schoolClass { return .schoolClass(schoolClass) }
        if let group { return .group(group) }
        return nil
    }
}

extension Exemption {
    /// Nil when it ends before it starts.
    func range(in calendar: Calendar) -> DayRange? {
        DayRange(start: startDay.start(in: calendar), end: endDay.start(in: calendar))
    }
}

enum StoreError: Error, Equatable {
    /// The class or group already follows this activity, until `end`.
    case overlap(activity: String, end: Date)
    /// A sequence needs at least one session.
    case noSessions
    /// The sequence already has a session on this day, at the same hours or without any.
    case duplicateDay(Date)
    /// Two slots of one class or group can come at the same moment, on this weekday.
    case slotConflict(weekday: Int)
    /// The timer is on this phase: it cannot be deleted.
    case phaseUnderWay
    /// The drawing of a page is over `maxDrawingBytes`.
    case drawingTooLarge
    /// An old slot of this weekday and start: a new lesson would go past midnight.
    case lateSlot(weekday: Int, start: Int)
    /// The slots and the holidays leave fewer lessons than asked in two years.
    case tooFewLessons(found: Int, asked: Int)
}

/// Reads and writes the data. Every change is saved before the method returns.
@MainActor final class SenseiStore {
    let context: ModelContext
    let calendar: Calendar
    private let commit: @MainActor (ModelContext) throws -> Void

    #if DEBUG
    /// Set by `-fail-saves`, so that UI tests see what a failed save shows.
    static var failsSaves = false
    #endif

    /// Tests give a `commit` that throws, to make a save fail.
    init(
        context: ModelContext, calendar: Calendar = .current,
        commit: @escaping @MainActor (ModelContext) throws -> Void = { try $0.save() }
    ) {
        self.context = context
        self.calendar = calendar
        self.commit = commit
    }

    // MARK: Students

    func addStudents(_ names: [String], to schoolClass: SchoolClass) throws -> [Student] {
        let students = names.map { name in
            let student = Student(fullName: name)
            context.insert(student)
            student.schoolClass = schoolClass
            return student
        }
        try save { students.forEach { $0.schoolClass = nil } }
        return students
    }

    /// The students to list for a sequence: the active ones of its class or group
    /// today, and anyone with a record in it, even archived, moved to another
    /// class or removed from the group since.
    func rows(for sequence: TeachingSequence) -> [Student] {
        let members = (sequence.owner?.students ?? []).filter { !$0.isArchived }
        let recorded = (sequence.sessions ?? []).flatMap { $0.attendances ?? [] }.compactMap(\.student)
        let byID = Dictionary(
            (members + recorded).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return byID.values.sortedByName()
    }

    /// Nil when it was deleted.
    func student(_ id: UUID) throws -> Student? {
        try context.fetch(FetchDescriptor(predicate: #Predicate<Student> { $0.id == id })).first
    }

    /// Nil when it was deleted.
    func session(_ id: UUID) throws -> ClassSession? {
        try context.fetch(FetchDescriptor(predicate: #Predicate<ClassSession> { $0.id == id })).first
    }

    /// Nil when it was deleted.
    func exemption(_ id: UUID) throws -> Exemption? {
        try context.fetch(FetchDescriptor(predicate: #Predicate<Exemption> { $0.id == id })).first
    }

    // MARK: Attendance

    /// The mark to show. Nil when the session was validated without this student, or
    /// when it is still open and the student has left the class or the group.
    func mark(for student: Student, in session: ClassSession) -> AttendanceMark? {
        mark(
            of: record(for: student, in: session), in: session, exemptions: exemptionRanges(of: student),
            isExpected: isExpected(student, in: session.sequence))
    }

    /// The same rule for a caller that already has the record of the student in
    /// this session and the exemptions of the student. `isExpected` counts only
    /// without a record.
    func mark(
        of record: Attendance?, in session: ClassSession, exemptions: [DayRange], isExpected: Bool
    ) -> AttendanceMark? {
        if let record, record.isManual { return record.mark }
        if record == nil && (session.isValidated || !isExpected) { return nil }
        // Computed at each read, so that a later change of exemption applies.
        return SenseiCore.defaultMark(on: date(of: session), exemptions: exemptions, calendar: calendar)
    }

    /// Those the validation records: the active students of the class or group.
    func isExpected(_ student: Student, in sequence: TeachingSequence?) -> Bool {
        !student.isArchived && (sequence?.owner?.students ?? []).contains { $0.id == student.id }
    }

    func exemptionRanges(of student: Student) -> [DayRange] {
        (student.exemptions ?? []).compactMap { $0.range(in: calendar) }
    }

    /// The start of the day of the session, here.
    func date(of session: ClassSession) -> Date { session.day.start(in: calendar) }

    /// The day it is here at this moment.
    func day(_ date: Date) -> SchoolDay { SchoolDay(date, calendar: calendar) }

    /// Sets a mark by hand: a later change of exemption leaves it as it is.
    func setMark(_ mark: AttendanceMark, for student: Student, in session: ClassSession) throws {
        try write(mark, isManual: true, isLateAddition: false, for: student, in: session)
    }

    /// The state chosen by the teacher, with the kit as it was. One that the app
    /// would show by itself is not kept as a mark by hand, so that a later change
    /// of exemption applies.
    func setStatus(_ status: AttendanceStatus, for student: Student, in session: ClassSession) throws {
        let new = (mark(for: student, in: session) ?? AttendanceMark()).withStatus(status)
        if new == markWithoutTaps(for: student, in: session) {
            try undoMark(for: student, in: session)
        } else {
            try writeTap(new, for: student, in: session)
        }
    }

    /// Marks the student absent. A student already absent gets back the mark they
    /// started with, "exempt" on a day of exemption.
    func toggleAbsence(for student: Student, in session: ClassSession) throws {
        var noMemory = MarkMemory()
        try toggleAbsence(for: student, in: session, memory: &noMemory)
    }

    /// The same, with the marks replaced by the taps before: a student already
    /// absent gets back exactly what they had. `memory` changes only once the
    /// mark is saved.
    func toggleAbsence(
        for student: Student, in session: ClassSession, memory: inout MarkMemory
    ) throws {
        if mark(for: student, in: session)?.status == .absent {
            if let previous = memory.mark(of: student.id, in: session.id) {
                try write(
                    previous.mark, isManual: previous.isManual, isLateAddition: previous.isLateAddition,
                    for: student, in: session)
            } else {
                try undoMark(for: student, in: session)
            }
            memory.forget(student.id, in: session.id)
        } else {
            let previous = record(for: student, in: session).map {
                RecordedMark(
                    mark: $0.mark, isManual: $0.isManual, isLateAddition: $0.isLateAddition)
            }
            try writeTap(AttendanceMark(status: .absent), for: student, in: session)
            memory.remember(previous, of: student.id, in: session.id)
        }
    }

    /// Adds or removes the forgotten kit. An absent student has none.
    func toggleKit(for student: Student, in session: ClassSession) throws {
        let normal = defaultMark(for: student, in: session)
        let current = mark(for: student, in: session) ?? normal
        guard current.status != .absent else { return }
        let new = current.togglingKit()
        if new == normal {
            try undoMark(for: student, in: session)
        } else {
            try writeTap(new, for: student, in: session)
        }
    }

    /// Records every active student who has no record yet. A session already
    /// validated is left as it is: students who arrived since were not there.
    func validate(_ session: ClassSession) throws {
        guard !session.isValidated, !session.isCancelled else { return }
        var added: [Attendance] = []
        for student in session.sequence?.owner?.students ?? []
        where !student.isArchived && record(for: student, in: session) == nil {
            let mark = defaultMark(for: student, in: session)
            added.append(addRecord(mark, isManual: false, for: student, in: session))
        }
        session.isValidated = true
        try save {
            for record in added { detach(record) }
            session.isValidated = false
        }
    }

    /// A past session not validated yet. Without any student there is nothing to
    /// validate, nor any board to do it on.
    func needsValidation(_ session: ClassSession, today: Date) -> Bool {
        !session.isValidated && !session.isCancelled
            && session.day < day(today)
            && hasStudents(session)
    }

    /// Someone in the class or group, or a mark kept from a student who left it.
    private func hasStudents(_ session: ClassSession) -> Bool {
        (session.sequence?.owner?.students ?? []).contains { !$0.isArchived }
            || (session.attendances ?? []).contains { $0.student != nil }
    }

    /// Totals over the validated sessions of `sequence`, or of all of them, class
    /// and groups together, when `sequence` is nil. With a `year` such as
    /// "2026-2027", only the sessions held during it.
    func totals(
        for student: Student, in sequence: TeachingSequence?, during year: String? = nil
    ) -> AttendanceTotals {
        let ranges = exemptionRanges(of: student)
        let entries = (student.attendances ?? []).compactMap { record -> AttendanceEntry? in
            guard let session = record.session, !session.isCancelled,
                sequence == nil || session.sequence?.id == sequence?.id,
                year == nil || schoolYear(of: date(of: session), calendar: calendar) == year,
                let mark = mark(of: record, in: session, exemptions: ranges, isExpected: true)
            else { return nil }
            return AttendanceEntry(mark: mark, isValidated: session.isValidated)
        }
        return AttendanceTotals(entries)
    }

    // MARK: Exemptions

    func addExemption(_ range: DayRange, to student: Student) throws {
        let exemption = Exemption(startDay: day(range.start), endDay: day(range.end))
        context.insert(exemption)
        exemption.student = student
        try save { exemption.student = nil }
    }

    func updateExemption(_ exemption: Exemption, to range: DayRange) throws {
        let (oldStart, oldEnd) = (exemption.startDay, exemption.endDay)
        exemption.startDay = day(range.start)
        exemption.endDay = day(range.end)
        try save {
            exemption.startDay = oldStart
            exemption.endDay = oldEnd
        }
    }

    func delete(_ exemption: Exemption) throws {
        // Detached first, so that the student's list is right at once.
        let student = exemption.student
        exemption.student = nil
        context.delete(exemption)
        try save { exemption.student = student }
    }

    // MARK: Classes and groups

    /// What the deletion of a class or a group erases for good. The students of a
    /// group stay.
    func erasedCounts(with owner: SequenceOwner) throws -> (students: Int, sessions: Int) {
        // Read as `delete` does, so that the counts are those of what goes.
        let sessions = try context.fetch(FetchDescriptor<ClassSession>())
            .count { $0.sequence?.owner?.id == owner.id }
        guard case .schoolClass(let schoolClass) = owner else { return (0, sessions) }
        let students = try context.fetch(FetchDescriptor<Student>())
            .count { $0.schoolClass?.id == schoolClass.id }
        return (students, sessions)
    }

    /// Deletes the class with its students and sequences, and what its students
    /// did in groups. Groups stay.
    func delete(_ schoolClass: SchoolClass) throws {
        let students = try context.fetch(FetchDescriptor<Student>())
            .filter { $0.schoolClass?.id == schoolClass.id }
        try deleteContent(of: .schoolClass(schoolClass), students: students)
        context.delete(schoolClass)
        try save()
    }

    /// Deletes the group with its sequences. Students stay.
    func delete(_ group: StudentGroup) throws {
        try deleteContent(of: .group(group), students: [])
        context.delete(group)
        try save()
    }

    /// Deletes one by one the sequences of `owner` and these students, with all
    /// that depends on them. Left to the cascade rule, a failed save crashes the
    /// app: SwiftData stops on `rollback()` (Apple report FB22325366).
    private func deleteContent(of owner: SequenceOwner, students: [Student]) throws {
        let studentIDs = Set(students.map(\.id))
        func isDeleted(_ student: Student?) -> Bool {
            student.map { studentIDs.contains($0.id) } ?? false
        }
        let sessions = try context.fetch(FetchDescriptor<ClassSession>())
            .filter { $0.sequence?.owner?.id == owner.id }
        let sessionIDs = Set(sessions.map(\.id))
        let sequences = try context.fetch(FetchDescriptor<TeachingSequence>())
            .filter { $0.owner?.id == owner.id }
        let exemptions = try context.fetch(FetchDescriptor<Exemption>())
            .filter { isDeleted($0.student) }
        let records = try context.fetch(FetchDescriptor<Attendance>()).filter { record in
            isDeleted(record.student) || (record.session.map { sessionIDs.contains($0.id) } ?? false)
        }
        let plans = try plans(of: sessions)
        let members = try context.fetch(FetchDescriptor<TeamMember>()).filter { member in
            // Those of the sessions that go are in `plans`.
            isDeleted(member.student) && !(member.session.map { sessionIDs.contains($0.id) } ?? false)
        }
        let slots = try context.fetch(FetchDescriptor<TimeSlot>()).filter { slot in
            switch owner {
            case .schoolClass(let schoolClass): slot.schoolClass?.id == schoolClass.id
            case .group(let group): slot.group?.id == group.id
            }
        }
        let sequenceIDs = Set(sequences.map(\.id))
        func isGoing(_ sequence: TeachingSequence?) -> Bool {
            sequence.map { sequenceIDs.contains($0.id) } ?? false
        }
        let uses = try context.fetch(FetchDescriptor<LibraryUse>()).filter { isGoing($0.sequence) }
        let assessments = try context.fetch(FetchDescriptor<Assessment>()).filter { isGoing($0.sequence) }
        let results = try context.fetch(FetchDescriptor<CriterionResult>())
            .filter { isDeleted($0.student) || isGoing($0.assessment?.sequence) }
        let grades = try context.fetch(FetchDescriptor<Grade>())
            .filter { isDeleted($0.student) || isGoing($0.sequence) }
        // What belongs to another object goes before it.
        uses.forEach { context.delete($0) }
        results.forEach { context.delete($0) }
        assessments.forEach { context.delete($0) }
        grades.forEach { context.delete($0) }
        records.forEach { context.delete($0) }
        exemptions.forEach { context.delete($0) }
        members.forEach { context.delete($0) }
        plans.forEach { context.delete($0) }
        slots.forEach { context.delete($0) }
        sessions.forEach { context.delete($0) }
        sequences.forEach { context.delete($0) }
        students.forEach { context.delete($0) }
    }

    // MARK: Saving

    /// Saves, or undoes the pending changes and throws. `rollback()` forgets
    /// them but leaves the objects in memory as they were changed, so `undo`
    /// first puts back the values and relationships the method touched.
    func save(undo: () -> Void = {}) throws {
        do {
            #if DEBUG
            if Self.failsSaves { throw CocoaError(.fileWriteUnknown) }
            #endif
            try commit(context)
        } catch {
            undo()
            context.rollback()
            throw error
        }
    }

    // MARK: Private

    private func record(for student: Student, in session: ClassSession) -> Attendance? {
        (session.attendances ?? []).first { $0.student?.id == student.id }
    }

    /// Writes the mark given by a tap, and remembers whether the student was in
    /// the session before it.
    private func writeTap(
        _ mark: AttendanceMark, for student: Student, in session: ClassSession
    ) throws {
        let isLateAddition =
            record(for: student, in: session)?.isLateAddition ?? session.isValidated
        try write(
            mark, isManual: true, isLateAddition: isLateAddition, for: student, in: session)
    }

    /// Back to what the student had before being marked: no record, or the one
    /// of a student who was in the session when it was validated.
    private func undoMark(for student: Student, in session: ClassSession) throws {
        guard let record = record(for: student, in: session) else { return }
        if session.isValidated && !record.isLateAddition {
            try write(
                defaultMark(for: student, in: session), isManual: false, isLateAddition: false,
                for: student, in: session)
        } else {
            detach(record)
            context.delete(record)
            try save {
                record.student = student
                record.session = session
            }
        }
    }

    /// What `undoMark` would leave.
    private func markWithoutTaps(for student: Student, in session: ClassSession) -> AttendanceMark? {
        let wasThere =
            session.isValidated
            ? record(for: student, in: session).map { !$0.isLateAddition } ?? false
            : isExpected(student, in: session.sequence)
        return wasThere ? defaultMark(for: student, in: session) : nil
    }

    private func write(
        _ mark: AttendanceMark, isManual: Bool, isLateAddition: Bool, for student: Student,
        in session: ClassSession
    ) throws {
        if let record = record(for: student, in: session) {
            let old = (mark: record.mark, isManual: record.isManual, isLate: record.isLateAddition)
            record.mark = mark
            record.isManual = isManual
            record.isLateAddition = isLateAddition
            try save {
                record.mark = old.mark
                record.isManual = old.isManual
                record.isLateAddition = old.isLate
            }
        } else {
            let added = addRecord(mark, isManual: isManual, for: student, in: session)
            added.isLateAddition = isLateAddition
            try save { detach(added) }
        }
    }

    private func addRecord(
        _ mark: AttendanceMark, isManual: Bool, for student: Student, in session: ClassSession
    ) -> Attendance {
        let record = Attendance(mark: mark, isManual: isManual)
        context.insert(record)
        record.student = student
        record.session = session
        return record
    }

    private func detach(_ record: Attendance) {
        record.student = nil
        record.session = nil
    }

    private func defaultMark(for student: Student, in session: ClassSession) -> AttendanceMark {
        SenseiCore.defaultMark(
            on: date(of: session), exemptions: exemptionRanges(of: student), calendar: calendar)
    }
}
