import Foundation
import SenseiCore
import SwiftData

@Model final class SchoolClass {
    var id: UUID
    var name: String
    var levelRaw: String
    var trackRaw: String
    var schoolYear: String
    var isArchived: Bool
    @Relationship(inverse: \Student.schoolClass) var students: [Student]?
    @Relationship(inverse: \TeachingSequence.schoolClass) var sequences: [TeachingSequence]?

    init(name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String) {
        id = UUID()
        self.name = name
        levelRaw = level.rawValue
        trackRaw = track.rawValue
        self.schoolYear = schoolYear
        isArchived = false
    }
}

@Model final class StudentGroup {
    var id: UUID
    var name: String
    var schoolYear: String
    var isArchived: Bool
    @Relationship(inverse: \Student.groups) var students: [Student]?
    @Relationship(inverse: \TeachingSequence.group) var sequences: [TeachingSequence]?

    init(name: String, schoolYear: String) {
        id = UUID()
        self.name = name
        self.schoolYear = schoolYear
        isArchived = false
    }
}

@Model final class Student {
    var id: UUID
    var fullName: String
    var isArchived: Bool
    var schoolClass: SchoolClass?
    var groups: [StudentGroup]?
    @Relationship(inverse: \Attendance.student) var attendances: [Attendance]?
    @Relationship(inverse: \Exemption.student) var exemptions: [Exemption]?

    init(fullName: String) {
        id = UUID()
        self.fullName = fullName
        isArchived = false
    }
}

@Model final class TeachingSequence {
    var id: UUID
    var title: String
    var activity: String
    var objective: String
    var startDate: Date
    var schoolClass: SchoolClass?
    var group: StudentGroup?
    @Relationship(inverse: \ClassSession.sequence) var sessions: [ClassSession]?

    init(title: String, activity: String, objective: String, startDate: Date) {
        id = UUID()
        self.title = title
        self.activity = activity
        self.objective = objective
        self.startDate = startDate
    }
}

@Model final class ClassSession {
    var id: UUID
    var date: Date
    var isValidated: Bool
    var sequence: TeachingSequence?
    @Relationship(inverse: \Attendance.session) var attendances: [Attendance]?

    init(date: Date) {
        id = UUID()
        self.date = date
        isValidated = false
    }
}

@Model final class Attendance {
    var id: UUID
    var statusRaw: String
    var forgotKit: Bool
    var isManual: Bool
    var student: Student?
    var session: ClassSession?

    init(mark: AttendanceMark, isManual: Bool) {
        id = UUID()
        statusRaw = mark.status.rawValue
        forgotKit = mark.forgotKit
        self.isManual = isManual
    }
}

@Model final class Exemption {
    var id: UUID
    var startDate: Date
    var endDate: Date
    var student: Student?

    init(startDate: Date, endDate: Date) {
        id = UUID()
        self.startDate = startDate
        self.endDate = endDate
    }
}

enum SenseiDatabase {
    static var schema: Schema {
        Schema([
            SchoolClass.self, StudentGroup.self, Student.self, TeachingSequence.self,
            ClassSession.self, Attendance.self, Exemption.self,
        ])
    }

    static func inMemory() throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [configuration])
    }

    static func container(at url: URL) throws -> ModelContainer {
        try inMemory()
    }
}
