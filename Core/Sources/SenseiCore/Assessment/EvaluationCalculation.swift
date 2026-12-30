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

/// A grade may have more than one explicit reason for being incomplete.
public enum GradeIssue: Equatable, Sendable {
    case invalidScale, zeroMaximum, missingRequired, notAssessedRequired, unknownLevel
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
    public let issues: [GradeIssue]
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
        var issues: [GradeIssue] = []
        if !valid { issues.append(.invalidScale) }
        if included && maximum == 0 { issues.append(.zeroMaximum) }
        switch entry {
        case .missing where criterion.required: issues.append(.missingRequired)
        case .notAssessed where criterion.required: issues.append(.notAssessedRequired)
        case .level where valid && points == nil: issues.append(.unknownLevel)
        default: break
        }
        if !issues.isEmpty { complete = false }
        return GradeComponent(
            criterionID: criterion.id, moment: criterion.moment, entry: entry,
            earned: points, maximum: maximum, included: included, issues: issues)
    }
    let scored = components.filter(\.included)
    guard complete, let scale = scored.compactMap(\.maximum).max(), scale > 0 else {
        return GradeProposal(value: nil, components: components)
    }
    // Prefer a direct sum for ordinary barèmes, especially integer points.
    // Scale only when a raw sum overflows (very large finite imported points).
    let earned = scored.compactMap(\.earned)
    let maxima = scored.compactMap(\.maximum)
    let rawObtained = earned.reduce(0, +)
    let rawPossible = maxima.reduce(0, +)
    let obtained = rawPossible.isFinite && rawObtained.isFinite
        ? rawObtained : earned.reduce(0.0) { $0 + $1 / scale }
    let possible = rawPossible.isFinite && rawObtained.isFinite
        ? rawPossible : maxima.reduce(0.0) { $0 + $1 / scale }
    guard obtained.isFinite, possible.isFinite, possible > 0 else {
        return GradeProposal(value: nil, components: components)
    }
    let doubled = min(40, max(0, obtained / possible * 40))
    // Rescue a half-boundary crossed by floating-point noise, not genuinely
    // lower values. Use a handful of ULPs rather than a fixed grading margin.
    let boundary = doubled.rounded(.down) + 0.5
    let stabilized = doubled < boundary && boundary - doubled <= 8 * boundary.ulp ? boundary : doubled
    let value = stabilized.rounded() / 2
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
