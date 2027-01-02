import Foundation
import SwiftData

/// The database of version 1.0 of the app, the first one installed. Never change this
/// file: SwiftData recognises an installed database by it.
enum SenseiSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            SchoolClass.self, StudentGroup.self, Student.self, TeachingSequence.self,
            ClassSession.self, Attendance.self, Exemption.self,
            AssessmentFramework.self, FrameworkCriterion.self, CriterionLevel.self, Assessment.self,
            CriterionResult.self, Grade.self,
            TimeSlot.self, SchoolBreak.self, WeekLetterStart.self, SessionPhase.self,
            EquipmentItem.self, EquipmentBooking.self, SessionTeam.self, TeamMember.self,
            LibraryItem.self, LibraryUse.self,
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
        @Relationship(deleteRule: .cascade, inverse: \TimeSlot.schoolClass)
        var timeSlots: [TimeSlot]?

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
        @Relationship(deleteRule: .cascade, inverse: \TimeSlot.group)
        var timeSlots: [TimeSlot]?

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
        @Relationship(deleteRule: .cascade, inverse: \CriterionResult.student)
        var results: [CriterionResult]?
        @Relationship(deleteRule: .cascade, inverse: \Grade.student)
        var grades: [Grade]?
        @Relationship(deleteRule: .cascade, inverse: \TeamMember.student)
        var teamMembers: [TeamMember]?

        init() {}
    }

    @Model final class TeachingSequence {
        var id: UUID = UUID()
        var title: String = ""
        var activity: String = ""
        var objective: String = ""
        var startDate: Date = Date.distantPast
        var startDayNumber: Int = 0
        var schoolClass: SchoolClass?
        var group: StudentGroup?
        var framework: AssessmentFramework?
        @Relationship(deleteRule: .cascade, inverse: \ClassSession.sequence)
        var sessions: [ClassSession]?
        @Relationship(deleteRule: .cascade, inverse: \Assessment.sequence)
        var assessments: [Assessment]?
        @Relationship(deleteRule: .cascade, inverse: \Grade.sequence)
        var grades: [Grade]?
        @Relationship(deleteRule: .cascade, inverse: \LibraryUse.sequence)
        var libraryUses: [LibraryUse]?

        init() {}
    }

    @Model final class ClassSession {
        var id: UUID = UUID()
        var date: Date = Date.distantPast
        var dayNumber: Int = 0
        var isValidated: Bool = false
        var startMinute: Int?
        var durationMinutes: Int?
        var place: String = ""
        var isCancelled: Bool = false
        var objective: String = ""
        var notes: String = ""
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
        var startDayNumber: Int = 0
        var endDayNumber: Int = 0
        var student: Student?

        init() {}
    }

    @Model final class AssessmentFramework {
        var id: UUID = UUID()
        var name: String = ""
        var activity: String = ""
        var levelRaw: String?
        var trackRaw: String?
        var levelCount: Int = 4
        var isArchived: Bool = false
        @Relationship(deleteRule: .cascade, inverse: \FrameworkCriterion.framework)
        var criteria: [FrameworkCriterion]?
        @Relationship(deleteRule: .nullify, inverse: \TeachingSequence.framework)
        var sequences: [TeachingSequence]?

        init() {}
    }

    @Model final class FrameworkCriterion {
        var id: UUID = UUID()
        var name: String = ""
        var details: String = ""
        var position: Int = 0
        var gradeMomentRaw: String = "final"
        var isRequired: Bool = true
        var framework: AssessmentFramework?
        @Relationship(deleteRule: .cascade, inverse: \CriterionLevel.criterion)
        var levels: [CriterionLevel]?
        @Relationship(deleteRule: .cascade, inverse: \CriterionResult.criterion)
        var results: [CriterionResult]?

        init() {}
    }

    @Model final class CriterionLevel {
        var id: UUID = UUID()
        var rank: Int = 1
        var details: String = ""
        var points: Double = 0
        var criterion: FrameworkCriterion?

        init() {}
    }

    @Model final class Assessment {
        var id: UUID = UUID()
        var momentRaw: String = "final"
        var dayNumber: Int?
        var sequence: TeachingSequence?
        @Relationship(deleteRule: .cascade, inverse: \CriterionResult.assessment)
        var results: [CriterionResult]?

        init() {}
    }

    @Model final class CriterionResult {
        var id: UUID = UUID()
        var rank: Int?
        var assessment: Assessment?
        var criterion: FrameworkCriterion?
        var student: Student?

        init() {}
    }

    @Model final class Grade {
        var id: UUID = UUID()
        var title: String = ""
        var dayNumber: Int = 0
        var value: Double = 0
        var isCorrection: Bool = false
        var student: Student?
        var sequence: TeachingSequence?

        init() {}
    }

    @Model final class TimeSlot {
        var id: UUID = UUID()
        var weekday: Int = 1
        var cycleRaw: String = "every"
        var startMinute: Int = 480
        var durationMinutes: Int = 55
        var place: String = ""
        var schoolClass: SchoolClass?
        var group: StudentGroup?

        init() {}
    }

    @Model final class SchoolBreak {
        var id: UUID = UUID()
        var name: String = ""
        var startDayNumber: Int = 0
        var endDayNumber: Int = 0

        init() {}
    }

    @Model final class WeekLetterStart {
        var id: UUID = UUID()
        var dayNumber: Int = 0

        init() {}
    }

    @Model final class SessionPhase {
        var id: UUID = UUID()
        var title: String = ""
        var details: String = ""
        var durationMinutes: Int = 0
        var position: Int = 0
        var session: ClassSession?

        init() {}
    }

    @Model final class EquipmentItem {
        var id: UUID = UUID()
        var name: String = ""
        var quantity: Int = 1
        var isArchived: Bool = false
        @Relationship(deleteRule: .cascade, inverse: \EquipmentBooking.item)
        var bookings: [EquipmentBooking]?

        init() {}
    }

    @Model final class EquipmentBooking {
        var id: UUID = UUID()
        var quantity: Int = 1
        var isReady: Bool = false
        var session: ClassSession?
        var item: EquipmentItem?

        init() {}
    }

    @Model final class SessionTeam {
        var id: UUID = UUID()
        var name: String = ""
        var position: Int = 0
        var session: ClassSession?
        @Relationship(deleteRule: .nullify, inverse: \TeamMember.team)
        var members: [TeamMember]?

        init() {}
    }

    @Model final class TeamMember {
        var id: UUID = UUID()
        var role: String = ""
        var isPlacedByHand: Bool = false
        var student: Student?
        var session: ClassSession?
        var team: SessionTeam?

        init() {}
    }

    @Model final class LibraryItem {
        var id: UUID = UUID()
        var title: String = ""
        var activity: String = ""
        var kindRaw: String = "link"
        var link: String = ""
        var fileHash: String = ""
        var fileName: String = ""
        var byteCount: Int = 0
        var isArchived: Bool = false
        @Relationship(deleteRule: .cascade, inverse: \LibraryUse.item)
        var uses: [LibraryUse]?

        init() {}
    }

    @Model final class LibraryUse {
        var id: UUID = UUID()
        var item: LibraryItem?
        var sequence: TeachingSequence?
        var session: ClassSession?

        init() {}
    }
}
