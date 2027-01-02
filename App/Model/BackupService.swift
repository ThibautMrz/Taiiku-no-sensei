import Foundation
import SenseiCore
import SwiftData

/// Gives all the data to back up, and replaces it with that of a file. What makes
/// or opens the file itself is in BackupFile.swift.
@MainActor struct BackupService {
    let context: ModelContext
    private let store: SenseiStore

    init(context: ModelContext) {
        self.init(store: SenseiStore(context: context))
    }

    /// Tests give a store whose saves fail.
    init(store: SenseiStore) {
        self.store = store
        context = store.context
    }

    func content() throws -> BackupContent {
        try BackupDatabase(context: context).content()
    }

    /// Without reading every object.
    func counts() throws -> BackupCounts {
        BackupCounts(
            schoolClasses: try context.fetchCount(FetchDescriptor<SchoolClass>()),
            groups: try context.fetchCount(FetchDescriptor<StudentGroup>()),
            students: try context.fetchCount(FetchDescriptor<Student>()),
            sequences: try context.fetchCount(FetchDescriptor<TeachingSequence>()),
            sessions: try context.fetchCount(FetchDescriptor<ClassSession>()))
    }

    /// Replaces all the data with that of a file already decoded, so checked. A
    /// save that fails leaves everything as it was.
    func restore(_ new: BackupContent) throws {
        let database = BackupDatabase(context: context)
        // Everything that can fail comes before the first deletion, except the save.
        let old = try database.everything()
        for model in old { context.delete(model) }
        database.insert(new)
        try store.save()
    }
}

/// Copies between a database and the content of a backup. It belongs to no actor,
/// and is used where its context is: the main one for the real data, another for
/// the database in memory that tries a file.
struct BackupDatabase {
    let context: ModelContext

    // MARK: Reading

    private func all<Model: PersistentModel>(_ type: Model.Type) throws -> [Model] {
        try context.fetch(FetchDescriptor<Model>())
    }

    /// What depends on another object comes before it. Left to the cascade rule,
    /// a failed save crashes the app: SwiftData stops on `rollback()` (Apple
    /// report FB22325366).
    func everything() throws -> [any PersistentModel] {
        var models: [any PersistentModel] = []
        models += try all(CriterionResult.self)
        models += try all(Assessment.self)
        models += try all(Grade.self)
        models += try all(Attendance.self)
        models += try all(LibraryUse.self)
        models += try all(LibraryItem.self)
        models += try all(TeamMember.self)
        models += try all(SessionTeam.self)
        models += try all(EquipmentBooking.self)
        models += try all(EquipmentItem.self)
        models += try all(SessionPhase.self)
        models += try all(NotebookPage.self)
        models += try all(Exemption.self)
        models += try all(ClassSession.self)
        models += try all(TeachingSequence.self)
        models += try all(TimeSlot.self)
        models += try all(SchoolBreak.self)
        models += try all(WeekLetterStart.self)
        models += try all(CriterionLevel.self)
        models += try all(FrameworkCriterion.self)
        models += try all(AssessmentFramework.self)
        models += try all(Student.self)
        models += try all(StudentGroup.self)
        models += try all(SchoolClass.self)
        return models
    }

    /// What lost the object it belongs to is shown nowhere, and is left out: the
    /// file would be refused. So is a second mark of a student in a session.
    func content() throws -> BackupContent {
        let sequences = try all(TeachingSequence.self).compactMap { sequenceItem($0) }
        let sequenceIDs = Set(sequences.map(\.id))
        let sessions = try all(ClassSession.self).compactMap { session -> BackupContent.ClassSession? in
            guard let sequenceID = session.sequence?.id, sequenceIDs.contains(sequenceID) else { return nil }
            let time = session.time
            return BackupContent.ClassSession(
                id: session.id, day: session.day, isValidated: session.isValidated, sequenceID: sequenceID,
                startMinute: time?.start, durationMinutes: time?.duration, place: session.place,
                isCancelled: session.isCancelled, objective: session.objective, notes: session.notes,
                report: session.report)
        }
        let sessionIDs = Set(sessions.map(\.id))
        let records = try all(Attendance.self).compactMap { markItem($0) }
            .filter { sessionIDs.contains($0.sessionID) }
        let exemptions = try all(Exemption.self).compactMap { exemption -> BackupContent.Exemption? in
            guard let studentID = exemption.student?.id, exemption.endDay >= exemption.startDay
            else { return nil }
            return BackupContent.Exemption(
                id: exemption.id, startDay: exemption.startDay, endDay: exemption.endDay,
                studentID: studentID)
        }
        let assessments = try all(Assessment.self).compactMap { assessment -> BackupContent.Assessment? in
            guard let sequenceID = assessment.sequence?.id, sequenceIDs.contains(sequenceID) else { return nil }
            return BackupContent.Assessment(
                id: assessment.id, moment: assessment.moment, day: assessment.day, sequenceID: sequenceID)
        }
        let grades = try all(Grade.self).compactMap { grade -> BackupContent.Grade? in
            guard let studentID = grade.student?.id else { return nil }
            let sequenceID = grade.sequence?.id
            // A correction without its sequence corrects nothing.
            guard sequenceID.map(sequenceIDs.contains) ?? !grade.isCorrection else { return nil }
            return BackupContent.Grade(
                id: grade.id, title: grade.title, day: grade.day, value: grade.value,
                isCorrection: grade.isCorrection, studentID: studentID, sequenceID: sequenceID)
        }
        let library = try all(LibraryItem.self).map {
            BackupContent.LibraryItem(
                id: $0.id, title: $0.title, activity: $0.activity, kind: $0.kind, link: $0.link,
                fileHash: $0.fileHash, fileName: $0.fileName, byteCount: $0.byteCount, isArchived: $0.isArchived)
        }
        let uses = try all(LibraryUse.self).compactMap { use -> BackupContent.LibraryUse? in
            let sequenceID = use.sequence.map(\.id).flatMap { sequenceIDs.contains($0) ? $0 : nil }
            let sessionID = use.session.map(\.id).flatMap { sessionIDs.contains($0) ? $0 : nil }
            guard let itemID = use.item?.id, (sequenceID == nil) != (sessionID == nil) else { return nil }
            return BackupContent.LibraryUse(id: use.id, itemID: itemID, sequenceID: sequenceID, sessionID: sessionID)
        }
        return BackupContent(
            schoolClasses: try all(SchoolClass.self).map {
                BackupContent.SchoolClass(
                    id: $0.id, name: $0.name, level: $0.level, track: $0.track, schoolYear: $0.schoolYear,
                    isArchived: $0.isArchived, colorIndex: $0.colorIndex)
            },
            groups: try all(StudentGroup.self).map {
                BackupContent.StudentGroup(
                    id: $0.id, name: $0.name, schoolYear: $0.schoolYear, isArchived: $0.isArchived,
                    studentIDs: ($0.students ?? []).map(\.id), colorIndex: $0.colorIndex)
            },
            students: try all(Student.self).map {
                BackupContent.Student(
                    id: $0.id, fullName: $0.fullName, isArchived: $0.isArchived,
                    schoolClassID: $0.schoolClass?.id)
            },
            sequences: sequences, sessions: sessions, attendances: records, exemptions: exemptions,
            frameworks: try all(AssessmentFramework.self).map { frameworkItem($0) }, assessments: assessments,
            results: try all(CriterionResult.self).compactMap { resultItem($0, sequenceIDs: sequenceIDs) },
            grades: grades, timeSlots: try all(TimeSlot.self).compactMap { slotItem($0) },
            breaks: try all(SchoolBreak.self).compactMap { item in
                item.days.map {
                    BackupContent.SchoolBreak(
                        id: item.id, name: item.name, startDay: $0.lowerBound, endDay: $0.upperBound)
                }
            },
            weekStarts: try all(WeekLetterStart.self).map { BackupContent.WeekLetterStart(id: $0.id, day: $0.day) },
            phases: try all(SessionPhase.self).compactMap { phaseItem($0, sessionIDs: sessionIDs) },
            equipment: try all(EquipmentItem.self).map {
                BackupContent.EquipmentItem(
                    id: $0.id, name: $0.name, quantity: max($0.quantity, 0), isArchived: $0.isArchived)
            },
            bookings: try all(EquipmentBooking.self).compactMap { bookingItem($0, sessionIDs: sessionIDs) },
            teams: try all(SessionTeam.self).compactMap { team in
                guard let sessionID = team.session?.id, sessionIDs.contains(sessionID) else { return nil }
                return BackupContent.SessionTeam(
                    id: team.id, name: team.name, position: team.position, sessionID: sessionID)
            },
            members: try all(TeamMember.self).compactMap { memberItem($0, sessionIDs: sessionIDs) },
            library: library, libraryUses: uses,
            notebookPages: try all(NotebookPage.self).compactMap { page in
                guard let sessionID = page.session?.id, sessionIDs.contains(sessionID) else { return nil }
                return BackupContent.NotebookPage(
                    id: page.id, sessionID: sessionID, text: page.text, drawing: page.drawing)
            }
        ).withoutDuplicates()
    }

    private func memberItem(_ member: TeamMember, sessionIDs: Set<UUID>) -> BackupContent.TeamMember? {
        guard let sessionID = member.session?.id, sessionIDs.contains(sessionID),
            let studentID = member.student?.id
        else { return nil }
        // A team of another session is not one for this member.
        let team = member.team?.session?.id == sessionID ? member.team : nil
        return BackupContent.TeamMember(
            id: member.id, role: member.role, isPlacedByHand: member.isPlacedByHand, studentID: studentID,
            sessionID: sessionID, teamID: team?.id)
    }

    private func slotItem(_ slot: TimeSlot) -> BackupContent.TimeSlot? {
        guard (slot.schoolClass == nil) != (slot.group == nil), let values = slot.slot else { return nil }
        let item = BackupContent.TimeSlot(
            id: slot.id, weekday: values.weekday, cycle: values.cycle, startMinute: values.time.start,
            durationMinutes: values.time.duration, place: values.place, schoolClassID: slot.schoolClass?.id,
            groupID: slot.group?.id)
        return item.slot == nil ? nil : item
    }

    private func phaseItem(_ phase: SessionPhase, sessionIDs: Set<UUID>) -> BackupContent.SessionPhase? {
        guard let sessionID = phase.session?.id, sessionIDs.contains(sessionID) else { return nil }
        return BackupContent.SessionPhase(
            id: phase.id, title: phase.title, details: phase.details,
            durationMinutes: max(phase.durationMinutes, 0), position: phase.position, sessionID: sessionID)
    }

    private func bookingItem(
        _ booking: EquipmentBooking, sessionIDs: Set<UUID>
    ) -> BackupContent.EquipmentBooking? {
        guard let sessionID = booking.session?.id, sessionIDs.contains(sessionID),
            let itemID = booking.item?.id, booking.quantity >= 1
        else { return nil }
        return BackupContent.EquipmentBooking(
            id: booking.id, quantity: booking.quantity, isReady: booking.isReady, sessionID: sessionID,
            itemID: itemID)
    }

    private func frameworkItem(_ framework: AssessmentFramework) -> BackupContent.AssessmentFramework {
        BackupContent.AssessmentFramework(
            id: framework.id, name: framework.name, activity: framework.activity, level: framework.level,
            track: framework.track, levelCount: framework.levelCount, isArchived: framework.isArchived,
            criteria: (framework.criteria ?? []).map { criterion in
                BackupContent.AssessmentFramework.Criterion(
                    id: criterion.id, name: criterion.name, details: criterion.details,
                    position: criterion.position, gradeMoment: criterion.gradeMoment,
                    isRequired: criterion.isRequired,
                    levels: (criterion.levels ?? []).map {
                        BackupContent.AssessmentFramework.Level(
                            id: $0.id, rank: $0.rank, details: $0.details, points: $0.points)
                    })
            })
    }

    private func resultItem(
        _ result: CriterionResult, sequenceIDs: Set<UUID>
    ) -> BackupContent.CriterionResult? {
        guard let student = result.student, let criterion = result.criterion, criterion.framework != nil,
            let assessment = result.assessment, let sequence = assessment.sequence,
            sequenceIDs.contains(sequence.id)
        else { return nil }
        return BackupContent.CriterionResult(
            id: result.id, rank: result.rank, assessmentID: assessment.id, criterionID: criterion.id,
            studentID: student.id)
    }

    private func markItem(_ record: Attendance) -> BackupContent.Attendance? {
        guard let studentID = record.student?.id, let sessionID = record.session?.id else { return nil }
        let mark = record.mark
        return BackupContent.Attendance(
            id: record.id, status: mark.status, forgotKit: mark.forgotKit, isManual: record.isManual,
            isLateAddition: record.isLateAddition, studentID: studentID, sessionID: sessionID)
    }

    /// By the rule of the backups. The caller saves.
    func deleteDuplicateMarks() throws {
        let records = try all(Attendance.self)
        let extra = duplicateMarkIDs(in: records.compactMap { markItem($0) })
        for record in records where extra.contains(record.id) { context.delete(record) }
    }

    private func sequenceItem(_ sequence: TeachingSequence) -> BackupContent.TeachingSequence? {
        var classID: UUID?
        var groupID: UUID?
        switch sequence.owner {
        case .schoolClass(let schoolClass)?: classID = schoolClass.id
        case .group(let group)?: groupID = group.id
        case nil: return nil
        }
        return BackupContent.TeachingSequence(
            id: sequence.id, title: sequence.title, activity: sequence.activity,
            objective: sequence.objective, startDay: sequence.startDay, schoolClassID: classID,
            groupID: groupID, frameworkID: sequence.framework?.id)
    }

    // MARK: Writing

    /// Every link was checked when the file was read.
    func insert(_ content: BackupContent) {
        var classes: [UUID: SchoolClass] = [:]
        for item in content.schoolClasses {
            let schoolClass = SchoolClass(
                name: item.name, level: item.level, track: item.track, schoolYear: item.schoolYear,
                isArchived: item.isArchived, id: item.id)
            context.insert(schoolClass)
            schoolClass.colorIndex = item.colorIndex
            classes[item.id] = schoolClass
        }
        var students: [UUID: Student] = [:]
        for item in content.students {
            let student = Student(fullName: item.fullName, isArchived: item.isArchived, id: item.id)
            context.insert(student)
            student.schoolClass = item.schoolClassID.flatMap { classes[$0] }
            students[item.id] = student
        }
        var groups: [UUID: StudentGroup] = [:]
        for item in content.groups {
            let group = StudentGroup(
                name: item.name, schoolYear: item.schoolYear, isArchived: item.isArchived, id: item.id)
            context.insert(group)
            group.colorIndex = item.colorIndex
            group.students = item.studentIDs.compactMap { students[$0] }
            groups[item.id] = group
        }
        let (frameworks, criteria) = insertFrameworks(content.frameworks)
        var sequences: [UUID: TeachingSequence] = [:]
        for item in content.sequences {
            let sequence = TeachingSequence(
                title: item.title, activity: item.activity, objective: item.objective,
                startDay: item.startDay, id: item.id)
            context.insert(sequence)
            sequence.framework = item.frameworkID.flatMap { frameworks[$0] }
            sequence.schoolClass = item.schoolClassID.flatMap { classes[$0] }
            sequence.group = item.groupID.flatMap { groups[$0] }
            sequences[item.id] = sequence
        }
        var sessions: [UUID: ClassSession] = [:]
        for item in content.sessions {
            let session = ClassSession(day: item.day, isValidated: item.isValidated, id: item.id)
            context.insert(session)
            session.sequence = sequences[item.sequenceID]
            session.startMinute = item.startMinute
            session.durationMinutes = item.durationMinutes
            session.place = item.place
            session.isCancelled = item.isCancelled
            session.objective = item.objective
            session.notes = item.notes
            session.report = item.report
            sessions[item.id] = session
        }
        for item in content.notebookPages {
            let page = NotebookPage(text: item.text, drawing: item.drawing, id: item.id)
            context.insert(page)
            page.session = sessions[item.sessionID]
        }
        var teams: [UUID: SessionTeam] = [:]
        for item in content.teams {
            let team = SessionTeam(name: item.name, position: item.position, id: item.id)
            context.insert(team)
            team.session = sessions[item.sessionID]
            teams[item.id] = team
        }
        for item in content.members {
            let member = TeamMember(role: item.role, isPlacedByHand: item.isPlacedByHand, id: item.id)
            context.insert(member)
            member.student = students[item.studentID]
            member.session = sessions[item.sessionID]
            member.team = item.teamID.flatMap { teams[$0] }
        }
        var library: [UUID: LibraryItem] = [:]
        for item in content.library {
            let model = LibraryItem(
                title: item.title, activity: item.activity, kind: item.kind, link: item.link,
                fileHash: item.fileHash, fileName: item.fileName, byteCount: item.byteCount,
                isArchived: item.isArchived, id: item.id)
            context.insert(model)
            library[item.id] = model
        }
        for item in content.libraryUses {
            let use = LibraryUse(id: item.id)
            context.insert(use)
            use.item = library[item.itemID]
            use.sequence = item.sequenceID.flatMap { sequences[$0] }
            use.session = item.sessionID.flatMap { sessions[$0] }
        }
        insertPlanning(of: content, classes: classes, groups: groups, sessions: sessions)
        for item in content.attendances {
            // Through the mark, as an absent student never has a forgotten kit.
            let record = Attendance(
                mark: AttendanceMark(status: item.status, forgotKit: item.forgotKit),
                isManual: item.isManual, id: item.id)
            context.insert(record)
            record.isLateAddition = item.isLateAddition
            record.student = students[item.studentID]
            record.session = sessions[item.sessionID]
        }
        for item in content.exemptions {
            let exemption = Exemption(startDay: item.startDay, endDay: item.endDay, id: item.id)
            context.insert(exemption)
            exemption.student = students[item.studentID]
        }
        var assessments: [UUID: Assessment] = [:]
        for item in content.assessments {
            let assessment = Assessment(moment: item.moment, day: item.day, id: item.id)
            context.insert(assessment)
            assessment.sequence = sequences[item.sequenceID]
            assessments[item.id] = assessment
        }
        for item in content.results {
            let result = CriterionResult(rank: item.rank, id: item.id)
            context.insert(result)
            result.assessment = assessments[item.assessmentID]
            result.criterion = criteria[item.criterionID]
            result.student = students[item.studentID]
        }
        for item in content.grades {
            let grade = Grade(
                title: item.title, day: item.day, value: item.value, isCorrection: item.isCorrection, id: item.id)
            context.insert(grade)
            grade.student = students[item.studentID]
            grade.sequence = item.sequenceID.flatMap { sequences[$0] }
        }
    }

    private func insertPlanning(
        of content: BackupContent, classes: [UUID: SchoolClass], groups: [UUID: StudentGroup],
        sessions: [UUID: ClassSession]
    ) {
        for item in content.timeSlots {
            guard let values = item.slot else { continue }
            let slot = TimeSlot(values, id: item.id)
            context.insert(slot)
            slot.schoolClass = item.schoolClassID.flatMap { classes[$0] }
            slot.group = item.groupID.flatMap { groups[$0] }
        }
        for item in content.breaks {
            context.insert(SchoolBreak(name: item.name, days: item.startDay...item.endDay, id: item.id))
        }
        for item in content.weekStarts {
            context.insert(WeekLetterStart(day: item.day, id: item.id))
        }
        for item in content.phases {
            let phase = SessionPhase(
                title: item.title, details: item.details, durationMinutes: item.durationMinutes,
                position: item.position, id: item.id)
            context.insert(phase)
            phase.session = sessions[item.sessionID]
        }
        var equipment: [UUID: EquipmentItem] = [:]
        for item in content.equipment {
            let model = EquipmentItem(
                name: item.name, quantity: item.quantity, isArchived: item.isArchived, id: item.id)
            context.insert(model)
            equipment[item.id] = model
        }
        for item in content.bookings {
            let booking = EquipmentBooking(quantity: item.quantity, isReady: item.isReady, id: item.id)
            context.insert(booking)
            booking.session = sessions[item.sessionID]
            booking.item = equipment[item.itemID]
        }
    }

    private func insertFrameworks(
        _ items: [BackupContent.AssessmentFramework]
    ) -> ([UUID: AssessmentFramework], [UUID: FrameworkCriterion]) {
        var frameworks: [UUID: AssessmentFramework] = [:]
        var criteria: [UUID: FrameworkCriterion] = [:]
        for item in items {
            let framework = AssessmentFramework(
                name: item.name, activity: item.activity, level: item.level, track: item.track,
                levelCount: item.levelCount, isArchived: item.isArchived, id: item.id)
            context.insert(framework)
            frameworks[item.id] = framework
            for part in item.criteria {
                let criterion = FrameworkCriterion(
                    name: part.name, details: part.details, position: part.position,
                    gradeMoment: part.gradeMoment, isRequired: part.isRequired, id: part.id)
                context.insert(criterion)
                criterion.framework = framework
                criteria[part.id] = criterion
                for levelItem in part.levels {
                    let level = CriterionLevel(
                        rank: levelItem.rank, details: levelItem.details, points: levelItem.points,
                        id: levelItem.id)
                    context.insert(level)
                    level.criterion = criterion
                }
            }
        }
        return (frameworks, criteria)
    }
}
