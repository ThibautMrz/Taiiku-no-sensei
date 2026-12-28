import Foundation
import SenseiCore
import SwiftData

enum SequenceOwner {
    case schoolClass(SchoolClass)
    case group(StudentGroup)
}

enum StoreError: Error, Equatable {
    case overlap(title: String, end: Date)
    case noSessions
}

@MainActor final class SenseiStore {
    init(context: ModelContext, calendar: Calendar = .current) {}

    func addStudents(_ names: [String], to schoolClass: SchoolClass) throws -> [Student] { [] }
    func createSequence(
        title: String, activity: String, objective: String, start: Date, sessionCount: Int,
        owner: SequenceOwner
    ) throws -> TeachingSequence {
        TeachingSequence(title: title, activity: activity, objective: objective, startDate: start)
    }
    func rows(for sequence: TeachingSequence) -> [Student] { [] }
    func mark(for student: Student, in session: ClassSession) -> AttendanceMark? { nil }
    func setMark(_ mark: AttendanceMark, for student: Student, in session: ClassSession) throws {}
    func validate(_ session: ClassSession) throws {}
    func needsValidation(_ session: ClassSession, today: Date) -> Bool { false }
    func totals(for student: Student, in sequence: TeachingSequence?) -> AttendanceTotals {
        AttendanceTotals([])
    }
    func addExemption(_ range: DayRange, to student: Student) throws {}
    func updateExemption(_ exemption: Exemption, to range: DayRange) throws {}
    func delete(_ exemption: Exemption) throws {}
    func delete(_ schoolClass: SchoolClass) throws {}
    func delete(_ group: StudentGroup) throws {}
}
