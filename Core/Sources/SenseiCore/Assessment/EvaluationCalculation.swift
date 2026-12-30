import Foundation

/// A missing entry is not the same as a recorded non-assessment.
public enum EvaluationEntry: Equatable, Sendable {
    case missing
    case notAssessed
    case level(Int)

    public var rank: Int? {
        if case .level(let rank) = self { return rank }
        return nil
    }
}

public struct EvaluationLevel: Equatable, Sendable {
    public let rank: Int
    public let points: Double

    public init(rank: Int, points: Double) {
        self.rank = rank
        self.points = points
    }
}

public struct EvaluationCriterion: Equatable, Sendable {
    public let id: UUID
    public let moment: AssessmentMoment
    public let required: Bool
    public let levels: [EvaluationLevel]

    public init(id: UUID, moment: AssessmentMoment, required: Bool, levels: [EvaluationLevel]) {
        self.id = id
        self.moment = moment
        self.required = required
        self.levels = levels
    }
}

/// One row of the explanation for a proposed grade. Optional unrecorded criteria
/// are explicitly omitted from both numerator and denominator.
public struct GradeComponent: Equatable, Sendable {
    public let criterionID: UUID
    public let moment: AssessmentMoment
    public let entry: EvaluationEntry
    public let earned: Double?
    public let maximum: Double?
    public let included: Bool
}

public struct GradeProposal: Equatable, Sendable {
    /// Nil until all required criteria are recorded and the rule is usable.
    public let value: Double?
    public let components: [GradeComponent]
}

/// Uses only the entry at each criterion's designated grading moment. An invalid
/// rank, duplicate level, non-finite/negative points or zero maximum never yields
/// a grade. Normalize by the largest included maximum before summing, so finite
/// but exceptionally large imported points cannot overflow the grade calculation.
public func proposeGrade(
    criteria: [EvaluationCriterion],
    entries: [UUID: [AssessmentMoment: EvaluationEntry]]
) -> GradeProposal {
    var complete = Set(criteria.map(\.id)).count == criteria.count
    let components = criteria.map { criterion -> GradeComponent in
        let entry = entries[criterion.id]?[criterion.moment] ?? .missing
        let valid = !criterion.levels.isEmpty
            && Set(criterion.levels.map(\.rank)).count == criterion.levels.count
            && criterion.levels.allSatisfy { (1...6).contains($0.rank) && $0.points.isFinite && $0.points >= 0 }
        let maximum = valid ? criterion.levels.map(\.points).max() : nil
        let points = valid ? criterion.levels.first(where: { $0.rank == entry.rank })?.points : nil
        let included = criterion.required || entry.rank != nil
        if !valid || (included && (maximum == nil || maximum == 0 || points == nil)) {
            complete = false
        }
        return GradeComponent(
            criterionID: criterion.id, moment: criterion.moment, entry: entry,
            earned: points, maximum: maximum, included: included)
    }
    let scored = components.filter(\.included)
    guard complete, let scale = scored.compactMap(\.maximum).max(), scale > 0 else {
        return GradeProposal(value: nil, components: components)
    }
    let obtained = scored.compactMap(\.earned).reduce(0.0) { $0 + $1 / scale }
    let possible = scored.compactMap(\.maximum).reduce(0.0) { $0 + $1 / scale }
    guard obtained.isFinite, possible.isFinite, possible > 0 else {
        return GradeProposal(value: nil, components: components)
    }
    let value = (min(20, max(0, obtained / possible * 20)) * 2).rounded() / 2
    return GradeProposal(value: value, components: components)
}

/// Nil for a moment without any assessed levels, never zero for NE or missing.
public func averageLevel(_ entries: [EvaluationEntry]) -> Double? {
    let ranks = entries.compactMap(\.rank).filter { (1...6).contains($0) }
    guard !ranks.isEmpty else { return nil }
    return ranks.reduce(0.0) { $0 + Double($1) } / Double(ranks.count)
}

public struct LevelDistribution: Equatable, Sendable {
    public let counts: [Int: Int]
    public let notAssessed: Int
    public let missing: Int

    public init(_ entries: [EvaluationEntry]) {
        var counts: [Int: Int] = [:]
        var notAssessed = 0
        var missing = 0
        for entry in entries {
            switch entry {
            case .level(let rank): counts[rank, default: 0] += 1
            case .notAssessed: notAssessed += 1
            case .missing: missing += 1
            }
        }
        self.counts = counts
        self.notAssessed = notAssessed
        self.missing = missing
    }
}
