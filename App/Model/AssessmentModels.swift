import Foundation
import SenseiCore
import SwiftData

// How students are assessed. The rules of Models.swift apply here too.

/// The criteria used to assess an activity. Once a sequence that follows it has a
/// result, it does not change any more: it is copied instead.
@Model final class AssessmentFramework {
    var id: UUID = UUID()
    var name: String = ""
    var activity: String = ""
    /// Nil for every level.
    var levelRaw: String?
    /// Nil for both.
    var trackRaw: String?
    /// How many levels each criterion has, from 2 to 6.
    var levelCount: Int = 4
    var isArchived: Bool = false
    @Relationship(deleteRule: .cascade, inverse: \FrameworkCriterion.framework)
    var criteria: [FrameworkCriterion]?
    /// Deleting a framework keeps the sequences.
    @Relationship(deleteRule: .nullify, inverse: \TeachingSequence.framework)
    var sequences: [TeachingSequence]?

    var level: SchoolLevel? {
        get { levelRaw.flatMap(SchoolLevel.init) }
        set { levelRaw = newValue?.rawValue }
    }

    var track: SchoolTrack? {
        get { trackRaw.flatMap(SchoolTrack.init) }
        set { trackRaw = newValue?.rawValue }
    }

    init(
        name: String, activity: String, level: SchoolLevel?, track: SchoolTrack?, levelCount: Int = 4,
        isArchived: Bool = false, id: UUID = UUID()
    ) {
        self.id = id
        self.name = name
        self.activity = activity
        levelRaw = level?.rawValue
        trackRaw = track?.rawValue
        self.levelCount = levelCount
        self.isArchived = isArchived
    }
}

@Model final class FrameworkCriterion {
    var id: UUID = UUID()
    var name: String = ""
    var details: String = ""
    /// Place in the framework, from 0.
    var position: Int = 0
    var gradeMomentRaw: String = "final"
    var isRequired: Bool = true
    var framework: AssessmentFramework?
    @Relationship(deleteRule: .cascade, inverse: \CriterionLevel.criterion)
    var levels: [CriterionLevel]?
    @Relationship(deleteRule: .cascade, inverse: \CriterionResult.criterion)
    var results: [CriterionResult]?

    /// The assessment that gives the points of the grade.
    var gradeMoment: AssessmentMoment {
        get { AssessmentMoment(rawValue: gradeMomentRaw) ?? .final }
        set { gradeMomentRaw = newValue.rawValue }
    }

    init(
        name: String, details: String = "", position: Int, gradeMoment: AssessmentMoment = .final,
        isRequired: Bool = true, id: UUID = UUID()
    ) {
        self.id = id
        self.name = name
        self.details = details
        self.position = position
        gradeMomentRaw = gradeMoment.rawValue
        self.isRequired = isRequired
    }
}

/// What a level of a criterion looks like, and its points.
@Model final class CriterionLevel {
    var id: UUID = UUID()
    /// From 1, the lowest.
    var rank: Int = 1
    var details: String = ""
    var points: Double = 0
    var criterion: FrameworkCriterion?

    init(rank: Int, details: String = "", points: Double, id: UUID = UUID()) {
        self.id = id
        self.rank = rank
        self.details = details
        self.points = points
    }
}

/// One of the three assessments of a sequence, one at most for each moment.
@Model final class Assessment {
    var id: UUID = UUID()
    var momentRaw: String = "final"
    /// Nil until it is planned.
    var dayNumber: Int?
    var sequence: TeachingSequence?
    @Relationship(deleteRule: .cascade, inverse: \CriterionResult.assessment)
    var results: [CriterionResult]?

    var moment: AssessmentMoment {
        get { AssessmentMoment(rawValue: momentRaw) ?? .final }
        set { momentRaw = newValue.rawValue }
    }

    var day: SchoolDay? {
        get { dayNumber.flatMap(SchoolDay.init(number:)) }
        set { dayNumber = newValue?.number }
    }

    init(moment: AssessmentMoment, day: SchoolDay? = nil, id: UUID = UUID()) {
        self.id = id
        momentRaw = moment.rawValue
        dayNumber = day?.number
    }
}

/// The level of one student for one criterion in one assessment, once at most.
/// Without a record, nothing was entered yet.
@Model final class CriterionResult {
    var id: UUID = UUID()
    /// Nil when the student was not assessed, which is not the lowest level.
    var rank: Int?
    var assessment: Assessment?
    var criterion: FrameworkCriterion?
    var student: Student?

    init(rank: Int?, id: UUID = UUID()) {
        self.id = id
        self.rank = rank
    }
}

/// A grade out of 20 typed by the teacher. The one computed from the results is
/// never stored: a correction stands next to it, one at most for a student in a
/// sequence.
@Model final class Grade {
    var id: UUID = UUID()
    var title: String = ""
    var dayNumber: Int = 0
    var value: Double = 0
    var isCorrection: Bool = false
    var student: Student?
    var sequence: TeachingSequence?

    var day: SchoolDay {
        get { SchoolDay(number: dayNumber) ?? .unknown }
        set { dayNumber = newValue.number }
    }

    init(title: String = "", day: SchoolDay, value: Double, isCorrection: Bool, id: UUID = UUID()) {
        self.id = id
        self.title = title
        dayNumber = day.number
        self.value = value
        self.isCorrection = isCorrection
    }
}
