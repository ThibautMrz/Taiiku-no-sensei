import Foundation
import Testing
@testable import SenseiCore

struct AssessmentCalculationTests {
    private let a = UUID()
    private let b = UUID()

    private func rule(_ id: UUID, _ moment: AssessmentMoment = .final, _ required: Bool = true,
                      _ points: [Double] = [0, 10, 12]) -> EvaluationCriterion {
        EvaluationCriterion(id: id, moment: moment, required: required,
                            levels: points.enumerated().map { EvaluationLevel(rank: $0.offset + 1, points: $0.element) })
    }

    @Test func weightedGradeUsesDesignatedMoments() {
        let proposal = proposeGrade(criteria: [rule(a), rule(b, .formative, true, [0, 6, 8])], entries: [
            a: [.final: .level(2), .diagnostic: .level(1)],
            b: [.formative: .level(2), .final: .level(3)],
        ])
        #expect(proposal.value == 16)
        #expect(proposal.components.map(\.earned) == [10, 6])
        #expect(proposal.components.map(\.maximum) == [12, 8])
    }

    @Test func requiredMissingAndNEAreBothIncompleteButDistinct() {
        let missing = proposeGrade(criteria: [rule(a)], entries: [:])
        let ne = proposeGrade(criteria: [rule(a)], entries: [a: [.final: .notAssessed]])
        #expect(missing.value == nil && ne.value == nil)
        #expect(missing.components[0].entry == .missing)
        #expect(ne.components[0].entry == .notAssessed)
        #expect(proposeGrade(criteria: [rule(a)], entries: [a: [.final: .level(1)]]).value == 0)
    }

    @Test func optionalUnassessedCriteriaDoNotPenalize() {
        let proposal = proposeGrade(criteria: [rule(a), rule(b, .final, false)],
                                    entries: [a: [.final: .level(3)], b: [.final: .notAssessed]])
        #expect(proposal.value == 20)
        #expect(!proposal.components[1].included)
    }

    @Test func invalidRankAndZeroMaximumCannotProduceGrade() {
        #expect(proposeGrade(criteria: [rule(a)], entries: [a: [.final: .level(6)]]).value == nil)
        #expect(proposeGrade(criteria: [rule(a, .final, true, [0, 0])],
                             entries: [a: [.final: .level(1)]]).value == nil)
        #expect(proposeGrade(criteria: [rule(a, .final, true, [0, .infinity])],
                             entries: [a: [.final: .level(1)]]).value == nil)
    }

    @Test func extremeFinitePointsAreSafeAndHalfPointRounded() {
        let large = Double.greatestFiniteMagnitude
        let criteria = [rule(a, .final, true, [large / 2, large]), rule(b, .final, true, [large, large])]
        #expect(proposeGrade(criteria: criteria, entries: [a: [.final: .level(1)], b: [.final: .level(2)]]).value == 15)
        #expect(proposeGrade(criteria: [rule(a, .final, true, [1, 3])],
                             entries: [a: [.final: .level(1)]]).value == 6.5)
    }

    @Test func progressHasGapsRatherThanInventedZeroes() {
        #expect(averageLevel([.missing, .notAssessed]) == nil)
        #expect(averageLevel([.level(1), .level(3), .missing, .notAssessed]) == 2)
        let distribution = LevelDistribution([.level(1), .level(1), .level(3), .missing, .notAssessed])
        #expect(distribution.counts == [1: 2, 3: 1])
        #expect(distribution.missing == 1 && distribution.notAssessed == 1)
    }
}
