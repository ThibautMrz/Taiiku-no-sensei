import Foundation
import SwiftData

/// The database of the first version of the app, before days lost their time zone.
/// Never change this file: SwiftData recognises an old database by it.
enum SenseiSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchoolClass.self, StudentGroup.self, Student.self, TeachingSequence.self,
            ClassSession.self, Attendance.self, Exemption.self,
        ]
    }

    @Model final class SchoolClass {
        var id: UUID = UUID()
        var name: String = ""
        var levelRaw: String = "seconde"
        var trackRaw: String = "gt"
        var schoolYear: String = ""
        var isArchived: Bool = false
        @Relationship(deleteRule: .cascade, inverse: \Student.schoolClass)
        var students: [Student]?
        @Relationship(deleteRule: .cascade, inverse: \TeachingSequence.schoolClass)
        var sequences: [TeachingSequence]?

        init() {}
    }

    @Model final class StudentGroup {
        var id: UUID = UUID()
        var name: String = ""
        var schoolYear: String = ""
        var isArchived: Bool = false
        @Relationship(deleteRule: .nullify, inverse: \Student.groups)
        var students: [Student]?
        @Relationship(deleteRule: .cascade, inverse: \TeachingSequence.group)
        var sequences: [TeachingSequence]?

        init() {}
    }

    @Model final class Student {
        var id: UUID = UUID()
        var fullName: String = ""
        var isArchived: Bool = false
        var schoolClass: SchoolClass?
        var groups: [StudentGroup]?
        @Relationship(deleteRule: .cascade, inverse: \Attendance.student)
        var attendances: [Attendance]?
        @Relationship(deleteRule: .cascade, inverse: \Exemption.student)
        var exemptions: [Exemption]?

        init() {}
    }

    @Model final class TeachingSequence {
        var id: UUID = UUID()
        var title: String = ""
        var activity: String = ""
        var objective: String = ""
        var startDate: Date = Date.distantPast
        var schoolClass: SchoolClass?
        var group: StudentGroup?
        @Relationship(deleteRule: .cascade, inverse: \ClassSession.sequence)
        var sessions: [ClassSession]?

        init() {}
    }

    @Model final class ClassSession {
        var id: UUID = UUID()
        var date: Date = Date.distantPast
        var isValidated: Bool = false
        var sequence: TeachingSequence?
        @Relationship(deleteRule: .cascade, inverse: \Attendance.session)
        var attendances: [Attendance]?

        init() {}
    }

    @Model final class Attendance {
        var id: UUID = UUID()
        var statusRaw: String = "present"
        var forgotKit: Bool = false
        var isManual: Bool = false
        var isLateAddition: Bool = false
        var student: Student?
        var session: ClassSession?

        init() {}
    }

    @Model final class Exemption {
        var id: UUID = UUID()
        var startDate: Date = Date.distantPast
        var endDate: Date = Date.distantPast
        var student: Student?

        init() {}
    }
}
