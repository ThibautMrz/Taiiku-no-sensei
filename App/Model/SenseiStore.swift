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

enum StoreError: Error, Equatable {
    /// The class or group already follows the sequence `title`, which ends on `end`.
    case overlap(title: String, end: Date)
    /// A sequence needs at least one session.
    case noSessions
}

/// Reads and writes the data. Every change is saved before the method returns.
@MainActor final class SenseiStore {
    let context: ModelContext
    private let calendar: Calendar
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

    // MARK: Sequences

    /// Creates a sequence of weekly sessions, the first one on the day of `start`.
    func createSequence(
        title: String, activity: String, objective: String, start: Date, sessionCount: Int,
        owner: SequenceOwner
    ) throws -> TeachingSequence {
        let firstDay = calendar.startOfDay(for: start)
        let dates = weeklyDates(from: firstDay, count: sessionCount, calendar: calendar)
            .map { calendar.startOfDay(for: $0) }
        guard let range = dayRange(covering: dates) else { throw StoreError.noSessions }

        let others = owner.sequences.sorted { $0.startDate < $1.startDate }.compactMap { other in
            dayRange(covering: (other.sessions ?? []).map(\.date)).map { (title: other.title, range: $0) }
        }
        if let index = firstOverlap(of: range, in: others.map(\.range), calendar: calendar) {
            throw StoreError.overlap(title: others[index].title, end: others[index].range.end)
        }

        let sequence = TeachingSequence(
            title: title, activity: activity, objective: objective, startDate: firstDay)
        context.insert(sequence)
        switch owner {
        case .schoolClass(let schoolClass): sequence.schoolClass = schoolClass
        case .group(let group): sequence.group = group
        }
        for date in dates {
            let session = ClassSession(date: date)
            context.insert(session)
            session.sequence = sequence
        }
        try save {
            sequence.schoolClass = nil
            sequence.group = nil
        }
        return sequence
    }

    // MARK: Attendance

    /// The mark to show, or nil when the session was validated without this student.
    func mark(for student: Student, in session: ClassSession) -> AttendanceMark? {
        let record = record(for: student, in: session)
        if let record, record.isManual { return record.mark }
        if record == nil && session.isValidated { return nil }
        // Computed at each read, so that a later change of exemption applies.
        return defaultMark(for: student, in: session)
    }

    func setMark(_ mark: AttendanceMark, for student: Student, in session: ClassSession) throws {
        if let record = record(for: student, in: session) {
            let (oldMark, wasManual) = (record.mark, record.isManual)
            record.mark = mark
            record.isManual = true
            try save {
                record.mark = oldMark
                record.isManual = wasManual
            }
        } else {
            let added = addRecord(mark, isManual: true, for: student, in: session)
            try save { detach(added) }
        }
    }

    /// Records every active student who has no record yet. A session already
    /// validated is left as it is: students who arrived since were not there.
    func validate(_ session: ClassSession) throws {
        guard !session.isValidated else { return }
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

    func needsValidation(_ session: ClassSession, today: Date) -> Bool {
        !session.isValidated
            && calendar.compare(session.date, to: today, toGranularity: .day) == .orderedAscending
    }

    /// Totals over the validated sessions of `sequence`, or of the whole year,
    /// class and groups together, when `sequence` is nil.
    func totals(for student: Student, in sequence: TeachingSequence?) -> AttendanceTotals {
        let entries = (student.attendances ?? []).compactMap { record -> AttendanceEntry? in
            guard let session = record.session,
                sequence == nil || session.sequence?.id == sequence?.id,
                let mark = mark(for: student, in: session)
            else { return nil }
            return AttendanceEntry(mark: mark, isValidated: session.isValidated)
        }
        return AttendanceTotals(entries)
    }

    // MARK: Exemptions

    func addExemption(_ range: DayRange, to student: Student) throws {
        let exemption = Exemption(
            startDate: calendar.startOfDay(for: range.start), endDate: calendar.startOfDay(for: range.end))
        context.insert(exemption)
        exemption.student = student
        try save { exemption.student = nil }
    }

    func updateExemption(_ exemption: Exemption, to range: DayRange) throws {
        let (oldStart, oldEnd) = (exemption.startDate, exemption.endDate)
        exemption.startDate = calendar.startOfDay(for: range.start)
        exemption.endDate = calendar.startOfDay(for: range.end)
        try save {
            exemption.startDate = oldStart
            exemption.endDate = oldEnd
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

    /// Deletes the class with its students and sequences. Groups stay.
    func delete(_ schoolClass: SchoolClass) throws {
        context.delete(schoolClass)
        try save()
    }

    /// Deletes the group with its sequences. Students stay.
    func delete(_ group: StudentGroup) throws {
        context.delete(group)
        try save()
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
        let exemptions = (student.exemptions ?? []).compactMap {
            DayRange(start: $0.startDate, end: $0.endDate)
        }
        return SenseiCore.defaultMark(on: session.date, exemptions: exemptions, calendar: calendar)
    }

    /// From the first to the last of these dates, in whole days.
    private func dayRange(covering dates: [Date]) -> DayRange? {
        guard let first = dates.min(), let last = dates.max() else { return nil }
        return DayRange(start: calendar.startOfDay(for: first), end: calendar.startOfDay(for: last))
    }
}
