import Foundation
import SenseiCore
import SwiftData
import Testing
@testable import Sensei

@MainActor
struct AssessmentStoreTests {
    let database: TestDatabase
    let store: SenseiStore
    let sequence: TeachingSequence
    let student: Student

    init() throws {
        database = try TestDatabase()
        store = database.store
        let classe = database.schoolClass("2de 4")
        student = database.student("Élève A", in: classe)
        sequence = try database.sequence("Badminton", owner: .schoolClass(classe), dates: [database.day(9, 7)])
    }

    private func frameworkDraft() -> AssessmentFrameworkDraft {
        var draft = AssessmentFrameworkDraft()
        draft.name = "Badminton"
        draft.activity = "Badminton"
        draft.resize(to: 3)
        draft.criteria[0].name = "Placement"
        draft.criteria[0].levels[1].points = 10
        draft.criteria[0].levels[2].points = 12
        var other = AssessmentCriterionDraft(levelCount: 3)
        other.name = "Service"
        other.moment = .formative
        other.levels[1].points = 6
        other.levels[2].points = 8
        draft.criteria.append(other)
        return draft
    }

    @Test func resultsAreUniqueAndMissingDiffersFromNE() throws {
        let framework = try store.createFramework(frameworkDraft())
        try store.setFramework(framework, for: sequence)
        let criterion = try #require(framework.orderedAssessmentCriteria.first)
        #expect(store.entry(for: student, criterion: criterion, sequence: sequence, moment: .final) == .missing)
        try store.setEntry(.notAssessed, for: student, criterion: criterion, sequence: sequence, moment: .final)
        #expect(store.entry(for: student, criterion: criterion, sequence: sequence, moment: .final) == .notAssessed)
        try store.setEntry(.level(1), for: student, criterion: criterion, sequence: sequence, moment: .final)
        #expect(store.entry(for: student, criterion: criterion, sequence: sequence, moment: .final) == .level(1))
        #expect(try database.context.fetchCount(FetchDescriptor<Assessment>()) == 1)
        #expect(try database.context.fetchCount(FetchDescriptor<CriterionResult>()) == 1)
        try store.setEntry(.missing, for: student, criterion: criterion, sequence: sequence, moment: .final)
        #expect(try database.context.fetchCount(FetchDescriptor<CriterionResult>()) == 0)
    }

    @Test func lockAndCopyUseNewIDs() throws {
        let framework = try store.createFramework(frameworkDraft())
        try store.setFramework(framework, for: sequence)
        let criterion = try #require(framework.orderedAssessmentCriteria.first)
        try store.setEntry(.notAssessed, for: student, criterion: criterion, sequence: sequence, moment: .diagnostic)
        #expect(framework.hasAssessmentResults && sequence.hasAssessmentResults)
        #expect(throws: AssessmentRefusal.lockedFramework) { try store.updateFramework(framework, draft: frameworkDraft()) }
        #expect(throws: AssessmentRefusal.lockedSequence) { try store.setFramework(nil, for: sequence) }
        let copy = try store.duplicateFramework(framework)
        #expect(copy.id != framework.id)
        #expect(Set(copy.orderedAssessmentCriteria.map(\.id)).isDisjoint(with: framework.orderedAssessmentCriteria.map(\.id)))
        #expect(Set(copy.orderedAssessmentCriteria.flatMap { $0.levels ?? [] }.map(\.id)).isDisjoint(
            with: framework.orderedAssessmentCriteria.flatMap { $0.levels ?? [] }.map(\.id)))
        #expect(!copy.hasAssessmentResults)
    }

    @Test func invalidRanksForeignCriteriaAndBadPointsAreRefused() throws {
        let framework = try store.createFramework(frameworkDraft())
        let other = try store.createFramework(frameworkDraft())
        try store.setFramework(framework, for: sequence)
        let criterion = try #require(framework.orderedAssessmentCriteria.first)
        let foreign = try #require(other.orderedAssessmentCriteria.first)
        #expect(throws: AssessmentRefusal.invalidResult) {
            try store.setEntry(.level(4), for: student, criterion: criterion, sequence: sequence, moment: .final)
        }
        #expect(throws: AssessmentRefusal.invalidResult) {
            try store.setEntry(.level(1), for: student, criterion: foreign, sequence: sequence, moment: .final)
        }
        var invalid = frameworkDraft()
        invalid.criteria[0].levels[0].points = .infinity
        #expect(throws: AssessmentRefusal.invalidFramework) { try store.createFramework(invalid) }
        #expect(try database.context.fetchCount(FetchDescriptor<CriterionResult>()) == 0)
    }

    @Test func calculatedGradeIsNotStoredAndCorrectionIsUnique() throws {
        let framework = try store.createFramework(frameworkDraft())
        try store.setFramework(framework, for: sequence)
        let criteria = framework.orderedAssessmentCriteria
        try store.setEntry(.level(2), for: student, criterion: criteria[0], sequence: sequence, moment: .final)
        try store.setEntry(.level(2), for: student, criterion: criteria[1], sequence: sequence, moment: .formative)
        #expect(store.gradeProposal(for: student, in: sequence).value == 16)
        #expect(try database.context.fetchCount(FetchDescriptor<Grade>()) == 0)
        let day = store.day(try database.day(9, 7))
        try store.setCorrection(17, for: student, in: sequence, day: day)
        try store.setCorrection(18, for: student, in: sequence, day: day)
        #expect(store.correction(for: student, in: sequence)?.value == 18)
        #expect(store.gradeProposal(for: student, in: sequence).value == 16)
        #expect(try database.context.fetchCount(FetchDescriptor<Grade>()) == 1)
        #expect(throws: AssessmentRefusal.invalidGrade) { try store.setCorrection(.nan, for: student, in: sequence, day: day) }
        try store.addSimpleGrade(title: "Exposé", value: 0, for: student, day: day)
        #expect(try database.context.fetchCount(FetchDescriptor<Grade>()) == 2)
    }

    @Test func requiredZeroScaleIsFlaggedBeforeSaving() {
        var draft = frameworkDraft()
        #expect(draft.zeroRequiredCriteria.isEmpty)
        for index in draft.criteria[0].levels.indices { draft.criteria[0].levels[index].points = 0 }
        #expect(draft.isValid)
        #expect(draft.zeroRequiredCriteria == ["Placement"])
        draft.criteria[0].required = false
        #expect(draft.zeroRequiredCriteria.isEmpty)
    }

    @Test func deletedGradeCanBeIgnoredByAClosingDetail() throws {
        let day = store.day(try database.day(9, 7))
        let grade = try store.addSimpleGrade(title: "Exposé", value: 12, for: student, day: day)
        try store.deleteGrade(grade)
        #expect(grade.isGone)
        try store.deleteGrade(grade)
        #expect(try database.context.fetchCount(FetchDescriptor<Grade>()) == 0)
    }

    @Test func failedSaveRestoresExistingValueAndDoesNotLeaveNewAssessment() throws {
        let framework = try store.createFramework(frameworkDraft())
        try store.setFramework(framework, for: sequence)
        let criterion = try #require(framework.orderedAssessmentCriteria.first)
        try store.setEntry(.level(2), for: student, criterion: criterion, sequence: sequence, moment: .final)
        let failing = SenseiStore(context: database.context, commit: { _ in throw CocoaError(.fileWriteUnknown) })
        #expect(throws: CocoaError.self) {
            try failing.setEntry(.level(3), for: student, criterion: criterion, sequence: sequence, moment: .final)
        }
        #expect(store.entry(for: student, criterion: criterion, sequence: sequence, moment: .final) == .level(2))
        #expect(throws: CocoaError.self) {
            try failing.setEntry(.level(1), for: student, criterion: criterion, sequence: sequence, moment: .formative)
        }
        #expect(store.assessment(for: sequence, moment: .formative) == nil)
        #expect(try database.context.fetchCount(FetchDescriptor<CriterionResult>()) == 1)
    }
}
