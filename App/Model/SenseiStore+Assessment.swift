import Foundation
import SenseiCore
import SwiftData

enum AssessmentRefusal: LocalizedError, Equatable {
    case invalidFramework, lockedFramework, lockedSequence, unavailableFramework
    case invalidResult, unrelatedStudent, invalidGrade

    var errorDescription: String? {
        switch self {
        case .invalidFramework: "Renseigne le nom, l'activité, les critères et les points (positifs ou nuls)."
        case .lockedFramework: "Ce référentiel contient des évaluations. Duplique-le pour le modifier."
        case .lockedSequence: "La séquence contient déjà des résultats : son référentiel ne peut plus changer."
        case .unavailableFramework: "Ce référentiel n'est plus disponible."
        case .invalidResult: "Ce niveau n'appartient pas au critère de cette séquence."
        case .unrelatedStudent: "Cet élève ne fait pas partie de cette séquence."
        case .invalidGrade: "Renseigne une note entre 0 et 20 et son titre."
        }
    }
}

struct AssessmentLevelDraft: Identifiable {
    let id = UUID()
    var rank: Int
    var details = ""
    var points = 0.0
}

struct AssessmentCriterionDraft: Identifiable {
    let id = UUID()
    var name = ""
    var details = ""
    var moment: AssessmentMoment = .final
    var required = true
    var levels: [AssessmentLevelDraft]

    init(levelCount: Int) {
        levels = (1...max(1, min(6, levelCount))).map { AssessmentLevelDraft(rank: $0) }
    }

    init(_ criterion: FrameworkCriterion) {
        name = criterion.name
        details = criterion.details
        moment = criterion.gradeMoment
        required = criterion.isRequired
        levels = (criterion.levels ?? []).sorted { $0.rank < $1.rank }.map {
            AssessmentLevelDraft(rank: $0.rank, details: $0.details, points: $0.points)
        }
    }

    mutating func resize(to count: Int) {
        levels = (1...max(1, min(6, count))).map { rank in
            levels.first { $0.rank == rank } ?? AssessmentLevelDraft(rank: rank)
        }
    }
}

struct AssessmentFrameworkDraft {
    var name = ""
    var activity = ""
    var level: SchoolLevel?
    var track: SchoolTrack?
    var levelCount = 4
    var criteria = [AssessmentCriterionDraft(levelCount: 4)]

    init() {}

    init(_ framework: AssessmentFramework) {
        name = framework.name
        activity = framework.activity
        level = framework.level
        track = framework.track
        levelCount = framework.levelCount
        criteria = framework.orderedAssessmentCriteria.map(AssessmentCriterionDraft.init)
        for index in criteria.indices { criteria[index].resize(to: levelCount) }
    }

    mutating func resize(to count: Int) {
        levelCount = count
        for index in criteria.indices { criteria[index].resize(to: count) }
    }

    var zeroRequiredCriteria: [String] {
        criteria.filter { $0.required && ($0.levels.map(\.points).max() ?? 0) == 0 }.map(\.name)
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !activity.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (2...6).contains(levelCount) && !criteria.isEmpty
            && criteria.allSatisfy {
                !$0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && $0.levels.map(\.rank).sorted() == Array(1...levelCount)
                    && $0.levels.allSatisfy { $0.points.isFinite && $0.points >= 0 }
            }
    }
}

extension AssessmentFramework {
    var orderedAssessmentCriteria: [FrameworkCriterion] {
        guard !isGone else { return [] }
        return (criteria ?? []).filter { !$0.isGone }.sorted {
            if $0.position != $1.position { return $0.position < $1.position }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    /// The existence of even one NE record locks the framework.
    var hasAssessmentResults: Bool {
        guard !isGone else { return false }
        return (criteria ?? []).filter { !$0.isGone }.contains { ($0.results ?? []).contains { !$0.isGone } }
            || (sequences ?? []).contains { $0.hasAssessmentResults }
    }
}

extension TeachingSequence {
    var hasAssessmentResults: Bool {
        guard !isGone else { return false }
        return (assessments ?? []).filter { !$0.isGone }.contains { ($0.results ?? []).contains { !$0.isGone } }
    }
}

extension SenseiStore {
    @discardableResult
    func createFramework(_ draft: AssessmentFrameworkDraft) throws -> AssessmentFramework {
        guard draft.isValid else { throw AssessmentRefusal.invalidFramework }
        let framework = AssessmentFramework(
            name: draft.name.trimmed, activity: draft.activity.trimmed,
            level: draft.level, track: draft.track, levelCount: draft.levelCount)
        context.insert(framework)
        let added = insertCriteria(draft.criteria, into: framework)
        try save { detachNewCriteria(added) }
        return framework
    }

    @discardableResult
    func duplicateFramework(_ framework: AssessmentFramework) throws -> AssessmentFramework {
        guard !framework.isGone else { throw AssessmentRefusal.unavailableFramework }
        var draft = AssessmentFrameworkDraft(framework)
        draft.name += " (copie)"
        return try createFramework(draft)
    }

    /// A framework can be retired without altering already assessed criteria.
    func archiveFramework(_ framework: AssessmentFramework, archived: Bool) throws {
        guard !framework.isGone else { throw AssessmentRefusal.unavailableFramework }
        let old = framework.isArchived
        framework.isArchived = archived
        try save { framework.isArchived = old }
    }

    /// Unused criteria can be replaced; dependent objects are detached/deleted
    /// individually before their parents. Used frameworks are read-only.
    func updateFramework(_ framework: AssessmentFramework, draft: AssessmentFrameworkDraft) throws {
        guard !framework.isGone else { throw AssessmentRefusal.unavailableFramework }
        guard !framework.hasAssessmentResults else { throw AssessmentRefusal.lockedFramework }
        guard draft.isValid else { throw AssessmentRefusal.invalidFramework }
        let old = (framework.name, framework.activity, framework.level, framework.track, framework.levelCount)
        let oldCriteria = framework.orderedAssessmentCriteria
        let oldLevels = oldCriteria.map { ($0, $0.levels ?? []) }

        framework.name = draft.name.trimmed
        framework.activity = draft.activity.trimmed
        framework.level = draft.level
        framework.track = draft.track
        framework.levelCount = draft.levelCount
        let added = insertCriteria(draft.criteria, into: framework)
        for (criterion, levels) in oldLevels {
            for level in levels {
                level.criterion = nil
                context.delete(level)
            }
            criterion.framework = nil
            context.delete(criterion)
        }
        try save {
            detachNewCriteria(added)
            (framework.name, framework.activity, framework.level, framework.track, framework.levelCount) = old
            for (criterion, levels) in oldLevels {
                criterion.framework = framework
                levels.forEach { $0.criterion = criterion }
            }
        }
    }

    func setFramework(_ framework: AssessmentFramework?, for sequence: TeachingSequence) throws {
        guard !sequence.isGone, framework?.isGone != true else { throw AssessmentRefusal.unavailableFramework }
        let old = sequence.framework.flatMap { $0.isGone ? nil : $0 }
        guard framework?.id != old?.id else { return }
        guard !sequence.hasAssessmentResults else { throw AssessmentRefusal.lockedSequence }
        guard framework?.isArchived != true else { throw AssessmentRefusal.unavailableFramework }
        sequence.framework = framework
        try save { sequence.framework = old }
    }

    func assessment(for sequence: TeachingSequence, moment: AssessmentMoment) -> Assessment? {
        guard !sequence.isGone else { return nil }
        return (sequence.assessments ?? []).filter { !$0.isGone && $0.moment == moment }
            .min { $0.id.uuidString < $1.id.uuidString }
    }

    /// A date can be set without fabricating a mark for any student.
    func setAssessmentDay(_ day: SchoolDay?, for sequence: TeachingSequence, moment: AssessmentMoment) throws {
        guard !sequence.isGone else { throw AssessmentRefusal.unavailableFramework }
        if let assessment = assessment(for: sequence, moment: moment) {
            let old = assessment.day
            assessment.day = day
            try save { assessment.day = old }
        } else if let day {
            guard sequence.framework?.isGone == false else { throw AssessmentRefusal.unavailableFramework }
            let added = Assessment(moment: moment, day: day)
            context.insert(added)
            added.sequence = sequence
            try save { added.sequence = nil }
        }
    }

    /// Includes historical rows for moved or archived learners with a result or
    /// correction as well as today's members/attendance rows.
    func assessmentRows(for sequence: TeachingSequence) -> [Student] {
        guard !sequence.isGone else { return [] }
        let historical = (sequence.assessments ?? []).filter { !$0.isGone }.flatMap { $0.results ?? [] }
            .filter { !$0.isGone }.compactMap(\.student)
        let graded = (sequence.grades ?? []).filter { !$0.isGone }.compactMap(\.student)
        let all = (rows(for: sequence) + historical + graded).filter { !$0.isGone }
        return Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
            .values.sortedByName()
    }

    func entry(for student: Student, criterion: FrameworkCriterion, sequence: TeachingSequence,
               moment: AssessmentMoment) -> EvaluationEntry {
        guard !student.isGone, !criterion.isGone, !sequence.isGone,
              let assessment = assessment(for: sequence, moment: moment),
              let result = result(for: student, criterion: criterion, assessment: assessment)
        else { return .missing }
        return result.rank.map(EvaluationEntry.level) ?? .notAssessed
    }

    func setEntry(_ entry: EvaluationEntry, for student: Student, criterion: FrameworkCriterion,
                  sequence: TeachingSequence, moment: AssessmentMoment) throws {
        guard !student.isGone, !criterion.isGone, !sequence.isGone,
              let framework = sequence.framework, !framework.isGone,
              framework.id == criterion.framework?.id,
              (framework.criteria ?? []).contains(where: { !$0.isGone && $0.id == criterion.id })
        else { throw AssessmentRefusal.invalidResult }
        guard assessmentRows(for: sequence).contains(where: { $0.id == student.id })
        else { throw AssessmentRefusal.unrelatedStudent }
        if case .level(let rank) = entry {
            guard (1...6).contains(rank), (2...6).contains(framework.levelCount),
                  rank <= framework.levelCount,
                  (criterion.levels ?? []).contains(where: { !$0.isGone && $0.rank == rank })
            else { throw AssessmentRefusal.invalidResult }
        }
        let existing = assessment(for: sequence, moment: moment)
        if let existing, let record = result(for: student, criterion: criterion, assessment: existing) {
            if entry == .missing {
                record.student = nil
                record.criterion = nil
                record.assessment = nil
                context.delete(record)
                try save {
                    record.student = student
                    record.criterion = criterion
                    record.assessment = existing
                }
            } else {
                let old = record.rank
                record.rank = entry.rank
                try save { record.rank = old }
            }
        } else if entry != .missing {
            let assessment = existing ?? Assessment(moment: moment)
            if existing == nil {
                context.insert(assessment)
                assessment.sequence = sequence
            }
            let added = CriterionResult(rank: entry.rank)
            context.insert(added)
            added.student = student
            added.criterion = criterion
            added.assessment = assessment
            try save {
                added.student = nil
                added.criterion = nil
                added.assessment = nil
                if existing == nil { assessment.sequence = nil }
            }
        }
    }

    func gradeProposal(for student: Student, in sequence: TeachingSequence) -> GradeProposal {
        guard !student.isGone, !sequence.isGone else { return proposeGrade(criteria: [], entries: [:]) }
        let criteria = sequence.framework?.orderedAssessmentCriteria ?? []
        let rules = criteria.map { criterion in
            EvaluationCriterion(
                id: criterion.id, moment: criterion.gradeMoment, required: criterion.isRequired,
                levels: (criterion.levels ?? []).filter { !$0.isGone }.map { EvaluationLevel(rank: $0.rank, points: $0.points) })
        }
        let entries = Dictionary(criteria.map { criterion in
            (criterion.id, [criterion.gradeMoment: entry(for: student, criterion: criterion,
                                                          sequence: sequence, moment: criterion.gradeMoment)])
        }, uniquingKeysWith: { first, _ in first })
        return proposeGrade(criteria: rules, entries: entries)
    }

    func correction(for student: Student, in sequence: TeachingSequence) -> Grade? {
        guard !student.isGone, !sequence.isGone else { return nil }
        return (sequence.grades ?? []).filter { !$0.isGone && $0.isCorrection && $0.student?.isGone == false && $0.student?.id == student.id }
            .min { $0.id.uuidString < $1.id.uuidString }
    }

    /// Replaces the one correction; the calculated value is never persisted.
    func setCorrection(_ value: Double, for student: Student, in sequence: TeachingSequence,
                       day: SchoolDay) throws {
        guard !student.isGone, !sequence.isGone else { throw AssessmentRefusal.unrelatedStudent }
        guard value.isFinite && (0...20).contains(value) else { throw AssessmentRefusal.invalidGrade }
        guard assessmentRows(for: sequence).contains(where: { $0.id == student.id })
        else { throw AssessmentRefusal.unrelatedStudent }
        if let correction = correction(for: student, in: sequence) {
            let old = (correction.value, correction.day)
            correction.value = value
            correction.day = day
            try save { (correction.value, correction.day) = old }
        } else {
            let grade = Grade(title: "Correction", day: day, value: value, isCorrection: true)
            context.insert(grade)
            grade.student = student
            grade.sequence = sequence
            try save { grade.student = nil; grade.sequence = nil }
        }
    }

    @discardableResult
    func addSimpleGrade(title: String, value: Double, for student: Student, day: SchoolDay,
                        sequence: TeachingSequence? = nil) throws -> Grade {
        guard !student.isGone, sequence?.isGone != true else { throw AssessmentRefusal.unrelatedStudent }
        guard !title.trimmed.isEmpty, value.isFinite && (0...20).contains(value)
        else { throw AssessmentRefusal.invalidGrade }
        if let sequence, !assessmentRows(for: sequence).contains(where: { $0.id == student.id }) {
            throw AssessmentRefusal.unrelatedStudent
        }
        let grade = Grade(title: title.trimmed, day: day, value: value, isCorrection: false)
        context.insert(grade)
        grade.student = student
        grade.sequence = sequence
        try save { grade.student = nil; grade.sequence = nil }
        return grade
    }

    func updateSimpleGrade(_ grade: Grade, title: String, value: Double, day: SchoolDay) throws {
        guard !grade.isGone, !grade.isCorrection, !title.trimmed.isEmpty, value.isFinite && (0...20).contains(value)
        else { throw AssessmentRefusal.invalidGrade }
        let old = (grade.title, grade.value, grade.day)
        grade.title = title.trimmed
        grade.value = value
        grade.day = day
        try save { (grade.title, grade.value, grade.day) = old }
    }

    func deleteGrade(_ grade: Grade) throws {
        guard !grade.isGone else { return }
        let student = grade.student
        let sequence = grade.sequence
        grade.student = nil
        grade.sequence = nil
        context.delete(grade)
        try save { grade.student = student; grade.sequence = sequence }
    }

    private func result(for student: Student, criterion: FrameworkCriterion,
                        assessment: Assessment) -> CriterionResult? {
        guard !student.isGone, !criterion.isGone, !assessment.isGone else { return nil }
        return (assessment.results ?? []).filter { !$0.isGone && $0.student?.isGone == false && $0.criterion?.isGone == false && $0.student?.id == student.id && $0.criterion?.id == criterion.id }
            .min { $0.id.uuidString < $1.id.uuidString }
    }

    private func insertCriteria(_ drafts: [AssessmentCriterionDraft], into framework: AssessmentFramework)
        -> [(FrameworkCriterion, [CriterionLevel])]
    {
        drafts.enumerated().map { position, draft in
            let criterion = FrameworkCriterion(name: draft.name.trimmed, details: draft.details.trimmed,
                                               position: position, gradeMoment: draft.moment, isRequired: draft.required)
            context.insert(criterion)
            criterion.framework = framework
            let levels = draft.levels.map { item in
                let level = CriterionLevel(rank: item.rank, details: item.details.trimmed, points: item.points)
                context.insert(level)
                level.criterion = criterion
                return level
            }
            return (criterion, levels)
        }
    }

    private func detachNewCriteria(_ added: [(FrameworkCriterion, [CriterionLevel])]) {
        for (criterion, levels) in added {
            levels.forEach { $0.criterion = nil }
            criterion.framework = nil
        }
    }
}
