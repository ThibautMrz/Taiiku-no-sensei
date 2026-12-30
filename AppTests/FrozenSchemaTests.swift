import Foundation
import SwiftData
import Testing

@testable import Sensei

/// Version 2 is on the device of the teacher: SwiftData recognises her database by it.
///
/// When this test fails, do not change the list. Copy the models of version 2 to a file
/// of their own, as SenseiSchemaV1 is, then add a version 3 and a stage of migration.
struct FrozenSchemaTests {
    private static let version2 = """
        Assessment: dayNumber: Int?, id: UUID, momentRaw: String, results -> CriterionResult, \
        sequence -> TeachingSequence
        AssessmentFramework: activity: String, criteria -> FrameworkCriterion, id: UUID, \
        isArchived: Bool, levelCount: Int, levelRaw: String?, name: String, \
        sequences -> TeachingSequence, trackRaw: String?
        Attendance: forgotKit: Bool, id: UUID, isLateAddition: Bool, isManual: Bool, \
        session -> ClassSession, statusRaw: String, student -> Student
        ClassSession: attendances -> Attendance, bookings -> EquipmentBooking, clockPausedAt: Date?, \
        clockPausedSeconds: Double, clockPhase: Int, clockStartedAt: Date?, date: Date, \
        dayNumber: Int, durationMinutes: Int?, followUp: String, id: UUID, isCancelled: Bool, \
        isTidy: Bool, isValidated: Bool, libraryUses -> LibraryUse, members -> TeamMember, \
        notes: String, objective: String, observations: String, phases -> SessionPhase, \
        place: String, reportOutcomeRaw: String?, sequence -> TeachingSequence, startMinute: Int?, \
        teams -> SessionTeam
        CriterionLevel: criterion -> FrameworkCriterion, details: String, id: UUID, points: Double, \
        rank: Int
        CriterionResult: assessment -> Assessment, criterion -> FrameworkCriterion, id: UUID, \
        rank: Int?, student -> Student
        EquipmentBooking: id: UUID, isReady: Bool, item -> EquipmentItem, quantity: Int, \
        session -> ClassSession
        EquipmentItem: bookings -> EquipmentBooking, id: UUID, isArchived: Bool, name: String, \
        quantity: Int
        Exemption: endDate: Date, endDayNumber: Int, id: UUID, startDate: Date, startDayNumber: Int, \
        student -> Student
        FrameworkCriterion: details: String, framework -> AssessmentFramework, gradeMomentRaw: String, \
        id: UUID, isRequired: Bool, levels -> CriterionLevel, name: String, position: Int, \
        results -> CriterionResult
        Grade: dayNumber: Int, id: UUID, isCorrection: Bool, sequence -> TeachingSequence, \
        student -> Student, title: String, value: Double
        LibraryItem: activity: String, byteCount: Int, fileHash: String, fileName: String, id: UUID, \
        isArchived: Bool, kindRaw: String, link: String, title: String, uses -> LibraryUse
        LibraryUse: id: UUID, item -> LibraryItem, sequence -> TeachingSequence, session -> ClassSession
        SchoolBreak: endDayNumber: Int, id: UUID, name: String, startDayNumber: Int
        SchoolClass: id: UUID, isArchived: Bool, levelRaw: String, name: String, schoolYear: String, \
        sequences -> TeachingSequence, students -> Student, timeSlots -> TimeSlot, trackRaw: String
        SessionPhase: details: String, durationMinutes: Int, id: UUID, position: Int, \
        session -> ClassSession, title: String
        SessionTeam: id: UUID, members -> TeamMember, name: String, position: Int, \
        session -> ClassSession
        Student: attendances -> Attendance, exemptions -> Exemption, fullName: String, grades -> Grade, \
        groups -> StudentGroup, id: UUID, isArchived: Bool, results -> CriterionResult, \
        schoolClass -> SchoolClass, teamMembers -> TeamMember
        StudentGroup: id: UUID, isArchived: Bool, name: String, schoolYear: String, \
        sequences -> TeachingSequence, students -> Student, timeSlots -> TimeSlot
        TeachingSequence: activity: String, assessments -> Assessment, framework -> AssessmentFramework, \
        grades -> Grade, group -> StudentGroup, id: UUID, libraryUses -> LibraryUse, \
        objective: String, schoolClass -> SchoolClass, sessions -> ClassSession, startDate: Date, \
        startDayNumber: Int, title: String
        TeamMember: id: UUID, isPlacedByHand: Bool, role: String, session -> ClassSession, \
        student -> Student, team -> SessionTeam
        TimeSlot: cycleRaw: String, durationMinutes: Int, group -> StudentGroup, id: UUID, \
        place: String, schoolClass -> SchoolClass, startMinute: Int, weekday: Int
        WeekLetterStart: dayNumber: Int, id: UUID
        """

    @Test func version2NeverChanges() {
        let now = Schema(versionedSchema: SenseiSchemaV2.self).entities.map { entity in
            let attributes = entity.attributes.map { attribute in
                let type = String(describing: attribute.valueType)
                    .replacingOccurrences(of: "Optional<", with: "").replacingOccurrences(of: ">", with: "")
                return "\(attribute.name): \(type)\(attribute.isOptional ? "?" : "")"
            }
            let relationships = entity.relationships.map { "\($0.name) -> \($0.destination)" }
            return "\(entity.name): " + (attributes + relationships).sorted().joined(separator: ", ")
        }
        let frozen = Self.version2.split(separator: "\n").map(String.init)
        for (expected, found) in zip(frozen, now.sorted()) { #expect(found == expected) }
        #expect(now.count == frozen.count)
    }
}
