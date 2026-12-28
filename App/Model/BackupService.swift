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
        models += try all(Attendance.self)
        models += try all(Exemption.self)
        models += try all(ClassSession.self)
        models += try all(TeachingSequence.self)
        models += try all(Student.self)
        models += try all(StudentGroup.self)
        models += try all(SchoolClass.self)
        return models
    }

    /// What lost the object it belongs to is shown nowhere, and is left out: the
    /// file would be refused.
    func content() throws -> BackupContent {
        let sequences = try all(TeachingSequence.self).compactMap { sequenceItem($0) }
        let sequenceIDs = Set(sequences.map(\.id))
        let sessions = try all(ClassSession.self).compactMap { session -> BackupContent.ClassSession? in
            guard let sequenceID = session.sequence?.id, sequenceIDs.contains(sequenceID) else { return nil }
            return BackupContent.ClassSession(
                id: session.id, date: session.date, isValidated: session.isValidated, sequenceID: sequenceID)
        }
        let sessionIDs = Set(sessions.map(\.id))
        let records = try all(Attendance.self).compactMap { record -> BackupContent.Attendance? in
            guard let studentID = record.student?.id, let sessionID = record.session?.id,
                sessionIDs.contains(sessionID)
            else { return nil }
            let mark = record.mark
            return BackupContent.Attendance(
                id: record.id, status: mark.status, forgotKit: mark.forgotKit, isManual: record.isManual,
                isLateAddition: record.isLateAddition, studentID: studentID, sessionID: sessionID)
        }
        let exemptions = try all(Exemption.self).compactMap { exemption -> BackupContent.Exemption? in
            guard let studentID = exemption.student?.id, exemption.endDate >= exemption.startDate
            else { return nil }
            return BackupContent.Exemption(
                id: exemption.id, startDate: exemption.startDate, endDate: exemption.endDate,
                studentID: studentID)
        }
        return BackupContent(
            schoolClasses: try all(SchoolClass.self).map {
                BackupContent.SchoolClass(
                    id: $0.id, name: $0.name, level: $0.level, track: $0.track, schoolYear: $0.schoolYear,
                    isArchived: $0.isArchived)
            },
            groups: try all(StudentGroup.self).map {
                BackupContent.StudentGroup(
                    id: $0.id, name: $0.name, schoolYear: $0.schoolYear, isArchived: $0.isArchived,
                    studentIDs: ($0.students ?? []).map(\.id))
            },
            students: try all(Student.self).map {
                BackupContent.Student(
                    id: $0.id, fullName: $0.fullName, isArchived: $0.isArchived,
                    schoolClassID: $0.schoolClass?.id)
            },
            sequences: sequences, sessions: sessions, attendances: records, exemptions: exemptions)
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
            objective: sequence.objective, startDate: sequence.startDate, schoolClassID: classID,
            groupID: groupID)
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
            group.students = item.studentIDs.compactMap { students[$0] }
            groups[item.id] = group
        }
        var sequences: [UUID: TeachingSequence] = [:]
        for item in content.sequences {
            let sequence = TeachingSequence(
                title: item.title, activity: item.activity, objective: item.objective,
                startDate: item.startDate, id: item.id)
            context.insert(sequence)
            sequence.schoolClass = item.schoolClassID.flatMap { classes[$0] }
            sequence.group = item.groupID.flatMap { groups[$0] }
            sequences[item.id] = sequence
        }
        var sessions: [UUID: ClassSession] = [:]
        for item in content.sessions {
            let session = ClassSession(date: item.date, isValidated: item.isValidated, id: item.id)
            context.insert(session)
            session.sequence = sequences[item.sequenceID]
            sessions[item.id] = session
        }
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
            let exemption = Exemption(startDate: item.startDate, endDate: item.endDate, id: item.id)
            context.insert(exemption)
            exemption.student = students[item.studentID]
        }
    }
}
