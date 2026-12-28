import Foundation
import SenseiCore
import SwiftData

// The rules of CloudKit apply to every model, so that synchronisation can be
// turned on later: a default value for each attribute, optional relationships
// and no unique constraint. Each relationship is declared on one side only,
// with its inverse.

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

    var level: SchoolLevel {
        get { SchoolLevel(rawValue: levelRaw) ?? .seconde }
        set { levelRaw = newValue.rawValue }
    }

    var track: SchoolTrack {
        get { SchoolTrack(rawValue: trackRaw) ?? .gt }
        set { trackRaw = newValue.rawValue }
    }

    init(
        name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String,
        isArchived: Bool = false, id: UUID = UUID()
    ) {
        self.id = id
        self.name = name
        levelRaw = level.rawValue
        trackRaw = track.rawValue
        self.schoolYear = schoolYear
        self.isArchived = isArchived
    }
}

/// Students of one or several classes. Deleting a group keeps its students.
@Model final class StudentGroup {
    var id: UUID = UUID()
    var name: String = ""
    var schoolYear: String = ""
    var isArchived: Bool = false
    @Relationship(deleteRule: .nullify, inverse: \Student.groups)
    var students: [Student]?
    @Relationship(deleteRule: .cascade, inverse: \TeachingSequence.group)
    var sequences: [TeachingSequence]?

    init(name: String, schoolYear: String, isArchived: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.name = name
        self.schoolYear = schoolYear
        self.isArchived = isArchived
    }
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

    init(fullName: String, isArchived: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.fullName = fullName
        self.isArchived = isArchived
    }
}

/// Belongs to a class or to a group, never both.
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

    init(title: String, activity: String, objective: String, startDate: Date, id: UUID = UUID()) {
        self.id = id
        self.title = title
        self.activity = activity
        self.objective = objective
        self.startDate = startDate
    }
}

@Model final class ClassSession {
    var id: UUID = UUID()
    var date: Date = Date.distantPast
    var isValidated: Bool = false
    var sequence: TeachingSequence?
    @Relationship(deleteRule: .cascade, inverse: \Attendance.session)
    var attendances: [Attendance]?

    init(date: Date, isValidated: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.date = date
        self.isValidated = isValidated
    }
}

/// A record of one student for one session. When `isManual` is false it was
/// written by the validation, and the mark shown follows the exemptions.
@Model final class Attendance {
    var id: UUID = UUID()
    var statusRaw: String = "present"
    var forgotKit: Bool = false
    var isManual: Bool = false
    /// Added by a tap in a session already validated, whose student was not in
    /// it. Undoing the tap deletes the record.
    var isLateAddition: Bool = false
    var student: Student?
    var session: ClassSession?

    var mark: AttendanceMark {
        get {
            AttendanceMark(status: AttendanceStatus(rawValue: statusRaw) ?? .present, forgotKit: forgotKit)
        }
        set {
            statusRaw = newValue.status.rawValue
            forgotKit = newValue.forgotKit
        }
    }

    init(mark: AttendanceMark = AttendanceMark(), isManual: Bool = false, id: UUID = UUID()) {
        self.id = id
        statusRaw = mark.status.rawValue
        forgotKit = mark.forgotKit
        self.isManual = isManual
    }
}

/// Whole days during which a student does not practise. The reason is never asked.
@Model final class Exemption {
    var id: UUID = UUID()
    var startDate: Date = Date.distantPast
    var endDate: Date = Date.distantPast
    var student: Student?

    init(startDate: Date, endDate: Date, id: UUID = UUID()) {
        self.id = id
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

    /// Opens the database stored in this file, creating it when it does not exist.
    static func container(at url: URL) throws -> ModelContainer {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        return try container(ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
    }

    static func inMemory() throws -> ModelContainer {
        try container(
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private static func container(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: [configuration])
    }
}
