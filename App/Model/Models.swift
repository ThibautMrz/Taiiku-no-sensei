import Foundation
import SenseiCore
import SwiftData

// The rules of CloudKit apply to every model, so that synchronisation can be
// turned on later: a default value for each attribute, optional relationships
// and no unique constraint. Each relationship is declared on one side only,
// with its inverse.
//
// This is version 3 of the schema. It is frozen: FrozenSchemaTests fails when a stored
// property changes. A change makes a version 4, and version 3 then goes to a file of its
// own, as SenseiSchemaV2 is. The rules are in docs/version-1.1.md.
//
// A day is stored as the number of a SchoolDay. The dates of version 1 are only kept
// to be read once, by SenseiDatabase.

@Model final class SchoolClass {
    var id: UUID = UUID()
    var name: String = ""
    var levelRaw: String = "seconde"
    var trackRaw: String = "gt"
    var schoolYear: String = ""
    var isArchived: Bool = false
    /// From 0 to `classColorCount` - 1. Nil when the teacher chose none.
    var colorIndex: Int?
    @Relationship(deleteRule: .cascade, inverse: \Student.schoolClass)
    var students: [Student]?
    @Relationship(deleteRule: .cascade, inverse: \TeachingSequence.schoolClass)
    var sequences: [TeachingSequence]?
    @Relationship(deleteRule: .cascade, inverse: \TimeSlot.schoolClass)
    var timeSlots: [TimeSlot]?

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
    /// As that of a class.
    var colorIndex: Int?
    @Relationship(deleteRule: .nullify, inverse: \Student.groups)
    var students: [Student]?
    @Relationship(deleteRule: .cascade, inverse: \TeachingSequence.group)
    var sequences: [TeachingSequence]?
    @Relationship(deleteRule: .cascade, inverse: \TimeSlot.group)
    var timeSlots: [TimeSlot]?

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
    @Relationship(deleteRule: .cascade, inverse: \CriterionResult.student)
    var results: [CriterionResult]?
    @Relationship(deleteRule: .cascade, inverse: \Grade.student)
    var grades: [Grade]?
    @Relationship(deleteRule: .cascade, inverse: \TeamMember.student)
    var teamMembers: [TeamMember]?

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
    fileprivate var startDate: Date = Date.distantPast
    var startDayNumber: Int = 0
    var schoolClass: SchoolClass?
    var group: StudentGroup?
    /// How its students are assessed. Nil when they are not.
    var framework: AssessmentFramework?
    @Relationship(deleteRule: .cascade, inverse: \ClassSession.sequence)
    var sessions: [ClassSession]?
    @Relationship(deleteRule: .cascade, inverse: \Assessment.sequence)
    var assessments: [Assessment]?
    @Relationship(deleteRule: .cascade, inverse: \Grade.sequence)
    var grades: [Grade]?
    @Relationship(deleteRule: .cascade, inverse: \LibraryUse.sequence)
    var libraryUses: [LibraryUse]?

    var startDay: SchoolDay {
        get { SchoolDay(number: startDayNumber) ?? .unknown }
        set { startDayNumber = newValue.number }
    }

    init(title: String, activity: String, objective: String, startDay: SchoolDay, id: UUID = UUID()) {
        self.id = id
        self.title = title
        self.activity = activity
        self.objective = objective
        startDayNumber = startDay.number
    }
}

@Model final class ClassSession {
    var id: UUID = UUID()
    fileprivate var date: Date = Date.distantPast
    var dayNumber: Int = 0
    var isValidated: Bool = false
    /// Since midnight. Nil, as the duration, until the hours are known.
    var startMinute: Int?
    var durationMinutes: Int?
    var place: String = ""
    /// It stays in the timetable and counts in no total.
    var isCancelled: Bool = false
    var objective: String = ""
    var notes: String = ""
    // The timer and the report: see `clock` and `report` in FieldModels.swift.
    var clockPhase: Int = 0
    var clockStartedAt: Date?
    var clockPausedAt: Date?
    var clockPausedSeconds: Double = 0
    var reportOutcomeRaw: String?
    var observations: String = ""
    var followUp: String = ""
    var isTidy: Bool = false
    var sequence: TeachingSequence?
    @Relationship(deleteRule: .cascade, inverse: \Attendance.session)
    var attendances: [Attendance]?
    @Relationship(deleteRule: .cascade, inverse: \SessionPhase.session)
    var phases: [SessionPhase]?
    @Relationship(deleteRule: .cascade, inverse: \EquipmentBooking.session)
    var bookings: [EquipmentBooking]?
    @Relationship(deleteRule: .cascade, inverse: \SessionTeam.session)
    var teams: [SessionTeam]?
    @Relationship(deleteRule: .cascade, inverse: \TeamMember.session)
    var members: [TeamMember]?
    @Relationship(deleteRule: .cascade, inverse: \LibraryUse.session)
    var libraryUses: [LibraryUse]?
    /// Nil until something is written in it.
    @Relationship(deleteRule: .cascade, inverse: \NotebookPage.session)
    var notebookPage: NotebookPage?

    var day: SchoolDay {
        get { SchoolDay(number: dayNumber) ?? .unknown }
        set { dayNumber = newValue.number }
    }

    /// Nil until the hours are known.
    var time: LessonTime? {
        get {
            guard let startMinute, let durationMinutes else { return nil }
            return LessonTime(start: startMinute, duration: durationMinutes)
        }
        set {
            startMinute = newValue?.start
            durationMinutes = newValue?.duration
        }
    }

    init(day: SchoolDay, isValidated: Bool = false, id: UUID = UUID()) {
        self.id = id
        dayNumber = day.number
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
    fileprivate var startDate: Date = Date.distantPast
    fileprivate var endDate: Date = Date.distantPast
    var startDayNumber: Int = 0
    var endDayNumber: Int = 0
    var student: Student?

    var startDay: SchoolDay {
        get { SchoolDay(number: startDayNumber) ?? .unknown }
        set { startDayNumber = newValue.number }
    }

    var endDay: SchoolDay {
        get { SchoolDay(number: endDayNumber) ?? .unknown }
        set { endDayNumber = newValue.number }
    }

    init(startDay: SchoolDay, endDay: SchoolDay, id: UUID = UUID()) {
        self.id = id
        startDayNumber = startDay.number
        endDayNumber = endDay.number
    }
}

enum SenseiSchemaV3: VersionedSchema {
    static let versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchoolClass.self, StudentGroup.self, Student.self, TeachingSequence.self,
            ClassSession.self, Attendance.self, Exemption.self,
            AssessmentFramework.self, FrameworkCriterion.self, CriterionLevel.self, Assessment.self,
            CriterionResult.self, Grade.self,
            TimeSlot.self, SchoolBreak.self, WeekLetterStart.self, SessionPhase.self,
            EquipmentItem.self, EquipmentBooking.self, SessionTeam.self, TeamMember.self,
            LibraryItem.self, LibraryUse.self, NotebookPage.self,
        ]
    }
}

/// Every version since the first one. A stage only adds attributes and models: what
/// has to be computed is written by `SenseiDatabase.fillDays`, which can start again
/// after an interruption.
enum SenseiMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [SenseiSchemaV1.self, SenseiSchemaV2.self, SenseiSchemaV3.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SenseiSchemaV1.self, toVersion: SenseiSchemaV2.self),
            .lightweight(fromVersion: SenseiSchemaV2.self, toVersion: SenseiSchemaV3.self),
        ]
    }
}

enum SenseiDatabase {
    static var schema: Schema { Schema(versionedSchema: SenseiSchemaV3.self) }

    /// Opens the database stored in this file, creating it when it does not exist.
    /// `calendar` gives the days of a database of version 1.
    static func container(at url: URL, calendar: Calendar = .current) throws -> ModelContainer {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let container = try container(
            ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none))
        try fillDays(in: ModelContext(container), calendar: calendar)
        return container
    }

    static func inMemory() throws -> ModelContainer {
        try container(
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private static func container(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: schema, migrationPlan: SenseiMigrationPlan.self, configurations: [configuration])
    }

    /// Writes the days of what version 1 stored as dates, and leaves one mark for a
    /// student in a session, as version 1 could restore two of them. Saved all at once,
    /// and only where a day is missing: nothing is done the next time.
    private static func fillDays(in context: ModelContext, calendar: Calendar) throws {
        func number(_ date: Date) -> Int { SchoolDay(storedMidnight: date, calendar: calendar).number }
        for session in try context.fetch(FetchDescriptor<ClassSession>(predicate: #Predicate { $0.dayNumber == 0 })) {
            session.dayNumber = number(session.date)
        }
        for sequence in try context.fetch(
            FetchDescriptor<TeachingSequence>(predicate: #Predicate { $0.startDayNumber == 0 }))
        {
            sequence.startDayNumber = number(sequence.startDate)
        }
        for exemption in try context.fetch(
            FetchDescriptor<Exemption>(predicate: #Predicate { $0.startDayNumber == 0 || $0.endDayNumber == 0 }))
        {
            exemption.startDayNumber = number(exemption.startDate)
            exemption.endDayNumber = number(exemption.endDate)
        }
        guard context.hasChanges else { return }
        try BackupDatabase(context: context).deleteDuplicateMarks()
        try context.save()
    }
}
