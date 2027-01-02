import Foundation
import SwiftData
import Testing

@testable import Sensei

/// Version 2 is that of the first app installed, and version 3 is the one agreed for 1.1:
/// SwiftData recognises a database by them.
///
/// When this test fails, do not change the lists. Copy the models of the last version to
/// a file of their own, as SenseiSchemaV2 is, then add a version and a stage of migration.
struct FrozenSchemaTests {
    /// An attribute has its type. A relationship has its destination, between brackets when
    /// there are several, then its rule of deletion and its inverse.
    private static let version2 = """
        Assessment: dayNumber: Int?, id: UUID, momentRaw: String, \
        results -> [CriterionResult] cascade assessment, \
        sequence -> TeachingSequence nullify assessments
        AssessmentFramework: activity: String, criteria -> [FrameworkCriterion] cascade framework, \
        id: UUID, isArchived: Bool, levelCount: Int, levelRaw: String?, name: String, \
        sequences -> [TeachingSequence] nullify framework, trackRaw: String?
        Attendance: forgotKit: Bool, id: UUID, isLateAddition: Bool, isManual: Bool, \
        session -> ClassSession nullify attendances, statusRaw: String, \
        student -> Student nullify attendances
        ClassSession: attendances -> [Attendance] cascade session, \
        bookings -> [EquipmentBooking] cascade session, clockPausedAt: Date?, \
        clockPausedSeconds: Double, clockPhase: Int, clockStartedAt: Date?, date: Date, dayNumber: Int, \
        durationMinutes: Int?, followUp: String, id: UUID, isCancelled: Bool, isTidy: Bool, \
        isValidated: Bool, libraryUses -> [LibraryUse] cascade session, \
        members -> [TeamMember] cascade session, notes: String, objective: String, observations: String, \
        phases -> [SessionPhase] cascade session, place: String, reportOutcomeRaw: String?, \
        sequence -> TeachingSequence nullify sessions, startMinute: Int?, \
        teams -> [SessionTeam] cascade session
        CriterionLevel: criterion -> FrameworkCriterion nullify levels, details: String, id: UUID, \
        points: Double, rank: Int
        CriterionResult: assessment -> Assessment nullify results, \
        criterion -> FrameworkCriterion nullify results, id: UUID, rank: Int?, \
        student -> Student nullify results
        EquipmentBooking: id: UUID, isReady: Bool, item -> EquipmentItem nullify bookings, \
        quantity: Int, session -> ClassSession nullify bookings
        EquipmentItem: bookings -> [EquipmentBooking] cascade item, id: UUID, isArchived: Bool, \
        name: String, quantity: Int
        Exemption: endDate: Date, endDayNumber: Int, id: UUID, startDate: Date, startDayNumber: Int, \
        student -> Student nullify exemptions
        FrameworkCriterion: details: String, framework -> AssessmentFramework nullify criteria, \
        gradeMomentRaw: String, id: UUID, isRequired: Bool, \
        levels -> [CriterionLevel] cascade criterion, name: String, position: Int, \
        results -> [CriterionResult] cascade criterion
        Grade: dayNumber: Int, id: UUID, isCorrection: Bool, \
        sequence -> TeachingSequence nullify grades, student -> Student nullify grades, title: String, \
        value: Double
        LibraryItem: activity: String, byteCount: Int, fileHash: String, fileName: String, id: UUID, \
        isArchived: Bool, kindRaw: String, link: String, title: String, \
        uses -> [LibraryUse] cascade item
        LibraryUse: id: UUID, item -> LibraryItem nullify uses, \
        sequence -> TeachingSequence nullify libraryUses, session -> ClassSession nullify libraryUses
        SchoolBreak: endDayNumber: Int, id: UUID, name: String, startDayNumber: Int
        SchoolClass: id: UUID, isArchived: Bool, levelRaw: String, name: String, schoolYear: String, \
        sequences -> [TeachingSequence] cascade schoolClass, students -> [Student] cascade schoolClass, \
        timeSlots -> [TimeSlot] cascade schoolClass, trackRaw: String
        SessionPhase: details: String, durationMinutes: Int, id: UUID, position: Int, \
        session -> ClassSession nullify phases, title: String
        SessionTeam: id: UUID, members -> [TeamMember] nullify team, name: String, position: Int, \
        session -> ClassSession nullify teams
        Student: attendances -> [Attendance] cascade student, exemptions -> [Exemption] cascade student, \
        fullName: String, grades -> [Grade] cascade student, groups -> [StudentGroup] nullify students, \
        id: UUID, isArchived: Bool, results -> [CriterionResult] cascade student, \
        schoolClass -> SchoolClass nullify students, teamMembers -> [TeamMember] cascade student
        StudentGroup: id: UUID, isArchived: Bool, name: String, schoolYear: String, \
        sequences -> [TeachingSequence] cascade group, students -> [Student] nullify groups, \
        timeSlots -> [TimeSlot] cascade group
        TeachingSequence: activity: String, assessments -> [Assessment] cascade sequence, \
        framework -> AssessmentFramework nullify sequences, grades -> [Grade] cascade sequence, \
        group -> StudentGroup nullify sequences, id: UUID, libraryUses -> [LibraryUse] cascade sequence, \
        objective: String, schoolClass -> SchoolClass nullify sequences, \
        sessions -> [ClassSession] cascade sequence, startDate: Date, startDayNumber: Int, title: String
        TeamMember: id: UUID, isPlacedByHand: Bool, role: String, \
        session -> ClassSession nullify members, student -> Student nullify teamMembers, \
        team -> SessionTeam nullify members
        TimeSlot: cycleRaw: String, durationMinutes: Int, group -> StudentGroup nullify timeSlots, \
        id: UUID, place: String, schoolClass -> SchoolClass nullify timeSlots, startMinute: Int, \
        weekday: Int
        WeekLetterStart: dayNumber: Int, id: UUID
        """

    /// Added the notebook and the colours of the classes.
    private static let version3 = """
        Assessment: dayNumber: Int?, id: UUID, momentRaw: String, \
        results -> [CriterionResult] cascade assessment, \
        sequence -> TeachingSequence nullify assessments
        AssessmentFramework: activity: String, criteria -> [FrameworkCriterion] cascade framework, \
        id: UUID, isArchived: Bool, levelCount: Int, levelRaw: String?, name: String, \
        sequences -> [TeachingSequence] nullify framework, trackRaw: String?
        Attendance: forgotKit: Bool, id: UUID, isLateAddition: Bool, isManual: Bool, \
        session -> ClassSession nullify attendances, statusRaw: String, \
        student -> Student nullify attendances
        ClassSession: attendances -> [Attendance] cascade session, \
        bookings -> [EquipmentBooking] cascade session, clockPausedAt: Date?, \
        clockPausedSeconds: Double, clockPhase: Int, clockStartedAt: Date?, date: Date, dayNumber: Int, \
        durationMinutes: Int?, followUp: String, id: UUID, isCancelled: Bool, isTidy: Bool, \
        isValidated: Bool, libraryUses -> [LibraryUse] cascade session, \
        members -> [TeamMember] cascade session, notebookPage -> NotebookPage cascade session, notes: String, objective: String, observations: String, \
        phases -> [SessionPhase] cascade session, place: String, reportOutcomeRaw: String?, \
        sequence -> TeachingSequence nullify sessions, startMinute: Int?, \
        teams -> [SessionTeam] cascade session
        CriterionLevel: criterion -> FrameworkCriterion nullify levels, details: String, id: UUID, \
        points: Double, rank: Int
        CriterionResult: assessment -> Assessment nullify results, \
        criterion -> FrameworkCriterion nullify results, id: UUID, rank: Int?, \
        student -> Student nullify results
        EquipmentBooking: id: UUID, isReady: Bool, item -> EquipmentItem nullify bookings, \
        quantity: Int, session -> ClassSession nullify bookings
        EquipmentItem: bookings -> [EquipmentBooking] cascade item, id: UUID, isArchived: Bool, \
        name: String, quantity: Int
        Exemption: endDate: Date, endDayNumber: Int, id: UUID, startDate: Date, startDayNumber: Int, \
        student -> Student nullify exemptions
        FrameworkCriterion: details: String, framework -> AssessmentFramework nullify criteria, \
        gradeMomentRaw: String, id: UUID, isRequired: Bool, \
        levels -> [CriterionLevel] cascade criterion, name: String, position: Int, \
        results -> [CriterionResult] cascade criterion
        Grade: dayNumber: Int, id: UUID, isCorrection: Bool, \
        sequence -> TeachingSequence nullify grades, student -> Student nullify grades, title: String, \
        value: Double
        LibraryItem: activity: String, byteCount: Int, fileHash: String, fileName: String, id: UUID, \
        isArchived: Bool, kindRaw: String, link: String, title: String, \
        uses -> [LibraryUse] cascade item
        LibraryUse: id: UUID, item -> LibraryItem nullify uses, \
        sequence -> TeachingSequence nullify libraryUses, session -> ClassSession nullify libraryUses
        NotebookPage: drawing: Data?, id: UUID, session -> ClassSession nullify notebookPage, text: String
        SchoolBreak: endDayNumber: Int, id: UUID, name: String, startDayNumber: Int
        SchoolClass: colorIndex: Int?, id: UUID, isArchived: Bool, levelRaw: String, name: String, schoolYear: String, \
        sequences -> [TeachingSequence] cascade schoolClass, students -> [Student] cascade schoolClass, \
        timeSlots -> [TimeSlot] cascade schoolClass, trackRaw: String
        SessionPhase: details: String, durationMinutes: Int, id: UUID, position: Int, \
        session -> ClassSession nullify phases, title: String
        SessionTeam: id: UUID, members -> [TeamMember] nullify team, name: String, position: Int, \
        session -> ClassSession nullify teams
        Student: attendances -> [Attendance] cascade student, exemptions -> [Exemption] cascade student, \
        fullName: String, grades -> [Grade] cascade student, groups -> [StudentGroup] nullify students, \
        id: UUID, isArchived: Bool, results -> [CriterionResult] cascade student, \
        schoolClass -> SchoolClass nullify students, teamMembers -> [TeamMember] cascade student
        StudentGroup: colorIndex: Int?, id: UUID, isArchived: Bool, name: String, schoolYear: String, \
        sequences -> [TeachingSequence] cascade group, students -> [Student] nullify groups, \
        timeSlots -> [TimeSlot] cascade group
        TeachingSequence: activity: String, assessments -> [Assessment] cascade sequence, \
        framework -> AssessmentFramework nullify sequences, grades -> [Grade] cascade sequence, \
        group -> StudentGroup nullify sequences, id: UUID, libraryUses -> [LibraryUse] cascade sequence, \
        objective: String, schoolClass -> SchoolClass nullify sequences, \
        sessions -> [ClassSession] cascade sequence, startDate: Date, startDayNumber: Int, title: String
        TeamMember: id: UUID, isPlacedByHand: Bool, role: String, \
        session -> ClassSession nullify members, student -> Student nullify teamMembers, \
        team -> SessionTeam nullify members
        TimeSlot: cycleRaw: String, durationMinutes: Int, group -> StudentGroup nullify timeSlots, \
        id: UUID, place: String, schoolClass -> SchoolClass nullify timeSlots, startMinute: Int, \
        weekday: Int
        WeekLetterStart: dayNumber: Int, id: UUID
        """

    private static func signature(of schema: Schema) -> [String] {
        schema.entities.map { entity in
            let attributes = entity.attributes.map { attribute in
                let type = String(describing: attribute.valueType)
                    .replacingOccurrences(of: "Optional<", with: "").replacingOccurrences(of: ">", with: "")
                return "\(attribute.name): \(type)\(attribute.isOptional ? "?" : "")"
            }
            let relationships = entity.relationships.map { relationship in
                let destination =
                    relationship.isToOneRelationship ? relationship.destination : "[\(relationship.destination)]"
                return "\(relationship.name) -> \(destination) \(name(of: relationship.deleteRule))"
                    + " \(relationship.inverseName ?? "none")"
            }
            return "\(entity.name): " + (attributes + relationships).sorted().joined(separator: ", ")
        }
        .sorted()
    }

    private static func name(of rule: Schema.Relationship.DeleteRule) -> String {
        switch rule {
        case .cascade: "cascade"
        case .nullify: "nullify"
        case .deny: "deny"
        case .noAction: "noAction"
        @unknown default: "unknown"
        }
    }

    @Test func version2NeverChanges() {
        expect(Schema(versionedSchema: SenseiSchemaV2.self), is: Self.version2)
    }

    @Test func version3NeverChanges() {
        expect(Schema(versionedSchema: SenseiSchemaV3.self), is: Self.version3)
    }

    private func expect(_ schema: Schema, is version: String) {
        let now = Self.signature(of: schema)
        let frozen = version.split(separator: "\n").map(String.init)
        for (expected, found) in zip(frozen, now) { #expect(found == expected) }
        #expect(now.count == frozen.count)
    }

    /// Otherwise a change of the rule alone would go unseen.
    @Test func theRuleOfDeletionIsInTheSignature() {
        let cascade = Self.signature(of: Schema([Cascading.Parent.self, Cascading.Child.self]))
        let nullify = Self.signature(of: Schema([Nullifying.Parent.self, Nullifying.Child.self]))
        #expect(cascade != nullify)
        #expect(cascade.map { $0.replacingOccurrences(of: "cascade", with: "nullify") } == nullify)
    }
}

private enum Cascading {
    @Model final class Parent {
        @Relationship(deleteRule: .cascade, inverse: \Child.parent) var children: [Child]?
        init() {}
    }

    @Model final class Child {
        var parent: Parent?
        init() {}
    }
}

private enum Nullifying {
    @Model final class Parent {
        @Relationship(deleteRule: .nullify, inverse: \Child.parent) var children: [Child]?
        init() {}
    }

    @Model final class Child {
        var parent: Parent?
        init() {}
    }
}
