import Foundation

public enum SchoolLevel: String, Codable, CaseIterable, Sendable {
    case seconde, premiere, terminale
}

/// General and technological, or vocational.
public enum SchoolTrack: String, Codable, CaseIterable, Sendable {
    case gt, pro
}

/// Everything the app stores: one flat list per model, linked by ids.
public struct BackupContent: Codable, Equatable, Sendable {
    public struct SchoolClass: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var level: SchoolLevel
        public var track: SchoolTrack
        public var schoolYear: String
        public var isArchived: Bool
        /// Missing before version 4. Nil when the teacher chose none.
        public var colorIndex: Int?

        public init(
            id: UUID, name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String, isArchived: Bool,
            colorIndex: Int? = nil
        ) {
            self.id = id
            self.name = name
            self.level = level
            self.track = track
            self.schoolYear = schoolYear
            self.isArchived = isArchived
            self.colorIndex = colorIndex
        }
    }

    public struct StudentGroup: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var schoolYear: String
        public var isArchived: Bool
        public var studentIDs: [UUID]
        /// As that of a class.
        public var colorIndex: Int?

        public init(
            id: UUID, name: String, schoolYear: String, isArchived: Bool, studentIDs: [UUID], colorIndex: Int? = nil
        ) {
            self.id = id
            self.name = name
            self.schoolYear = schoolYear
            self.isArchived = isArchived
            self.studentIDs = studentIDs
            self.colorIndex = colorIndex
        }
    }

    public struct Student: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var fullName: String
        public var isArchived: Bool
        public var schoolClassID: UUID?

        public init(id: UUID, fullName: String, isArchived: Bool, schoolClassID: UUID?) {
            self.id = id
            self.fullName = fullName
            self.isArchived = isArchived
            self.schoolClassID = schoolClassID
        }
    }

    /// Belongs to a class or to a group, never both.
    public struct TeachingSequence: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var title: String
        public var activity: String
        public var objective: String
        public var startDay: SchoolDay
        public var schoolClassID: UUID?
        public var groupID: UUID?
        /// Missing before version 3, as all that is about assessment.
        public var frameworkID: UUID?

        private enum CodingKeys: String, CodingKey {
            case id, title, activity, objective, startDay = "startDate", schoolClassID, groupID, frameworkID
        }

        public init(
            id: UUID, title: String, activity: String, objective: String, startDay: SchoolDay,
            schoolClassID: UUID?, groupID: UUID?, frameworkID: UUID? = nil
        ) {
            self.id = id
            self.title = title
            self.activity = activity
            self.objective = objective
            self.startDay = startDay
            self.schoolClassID = schoolClassID
            self.groupID = groupID
            self.frameworkID = frameworkID
        }
    }

    public struct ClassSession: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var day: SchoolDay
        public var isValidated: Bool
        public var sequenceID: UUID
        // What follows is missing before version 3.
        /// Since midnight. Nil, as the duration, until the hours are known.
        public var startMinute: Int?
        public var durationMinutes: Int?
        public var place: String
        public var isCancelled: Bool
        public var objective: String
        public var notes: String
        public var report: SessionReport

        private enum CodingKeys: String, CodingKey {
            case id, day = "date", isValidated, sequenceID, startMinute, durationMinutes, place, isCancelled
            case objective, notes, report
        }

        public init(
            id: UUID, day: SchoolDay, isValidated: Bool, sequenceID: UUID, startMinute: Int? = nil,
            durationMinutes: Int? = nil, place: String = "", isCancelled: Bool = false, objective: String = "",
            notes: String = "", report: SessionReport = SessionReport()
        ) {
            self.id = id
            self.day = day
            self.isValidated = isValidated
            self.sequenceID = sequenceID
            self.startMinute = startMinute
            self.durationMinutes = durationMinutes
            self.place = place
            self.isCancelled = isCancelled
            self.objective = objective
            self.notes = notes
            self.report = report
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                id: try container.decode(UUID.self, forKey: .id),
                day: try container.decode(SchoolDay.self, forKey: .day),
                isValidated: try container.decode(Bool.self, forKey: .isValidated),
                sequenceID: try container.decode(UUID.self, forKey: .sequenceID),
                startMinute: try container.decodeIfPresent(Int.self, forKey: .startMinute),
                durationMinutes: try container.decodeIfPresent(Int.self, forKey: .durationMinutes),
                place: try container.decodeIfPresent(String.self, forKey: .place) ?? "",
                isCancelled: try container.decodeIfPresent(Bool.self, forKey: .isCancelled) ?? false,
                objective: try container.decodeIfPresent(String.self, forKey: .objective) ?? "",
                notes: try container.decodeIfPresent(String.self, forKey: .notes) ?? "",
                report: try container.decodeIfPresent(SessionReport.self, forKey: .report) ?? SessionReport())
        }
    }

    public struct Attendance: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var status: AttendanceStatus
        public var forgotKit: Bool
        public var isManual: Bool
        /// Missing in the first files of version 1, which count as false.
        public var isLateAddition: Bool
        public var studentID: UUID
        public var sessionID: UUID

        public init(
            id: UUID, status: AttendanceStatus, forgotKit: Bool, isManual: Bool, isLateAddition: Bool = false,
            studentID: UUID, sessionID: UUID
        ) {
            self.id = id
            self.status = status
            self.forgotKit = forgotKit
            self.isManual = isManual
            self.isLateAddition = isLateAddition
            self.studentID = studentID
            self.sessionID = sessionID
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.init(
                id: try container.decode(UUID.self, forKey: .id),
                status: try container.decode(AttendanceStatus.self, forKey: .status),
                forgotKit: try container.decode(Bool.self, forKey: .forgotKit),
                isManual: try container.decode(Bool.self, forKey: .isManual),
                isLateAddition: try container.decodeIfPresent(Bool.self, forKey: .isLateAddition) ?? false,
                studentID: try container.decode(UUID.self, forKey: .studentID),
                sessionID: try container.decode(UUID.self, forKey: .sessionID))
        }
    }

    public struct Exemption: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var startDay: SchoolDay
        public var endDay: SchoolDay
        public var studentID: UUID

        private enum CodingKeys: String, CodingKey {
            case id, startDay = "startDate", endDay = "endDate", studentID
        }

        public init(id: UUID, startDay: SchoolDay, endDay: SchoolDay, studentID: UUID) {
            self.id = id
            self.startDay = startDay
            self.endDay = endDay
            self.studentID = studentID
        }
    }

    /// The criteria used to assess an activity, with their levels.
    public struct AssessmentFramework: Codable, Equatable, Sendable, Identifiable {
        public struct Criterion: Codable, Equatable, Sendable, Identifiable {
            public var id: UUID
            public var name: String
            public var details: String
            /// Place in the framework, from 0.
            public var position: Int
            /// The assessment that gives the points of the grade.
            public var gradeMoment: AssessmentMoment
            public var isRequired: Bool
            public var levels: [Level]

            public init(
                id: UUID, name: String, details: String, position: Int, gradeMoment: AssessmentMoment,
                isRequired: Bool, levels: [Level]
            ) {
                self.id = id
                self.name = name
                self.details = details
                self.position = position
                self.gradeMoment = gradeMoment
                self.isRequired = isRequired
                self.levels = levels
            }
        }

        public struct Level: Codable, Equatable, Sendable, Identifiable {
            public var id: UUID
            /// From 1, the lowest.
            public var rank: Int
            public var details: String
            public var points: Double

            public init(id: UUID, rank: Int, details: String, points: Double) {
                self.id = id
                self.rank = rank
                self.details = details
                self.points = points
            }
        }

        public var id: UUID
        public var name: String
        public var activity: String
        /// Nil for all of them.
        public var level: SchoolLevel?
        public var track: SchoolTrack?
        /// From 2 to 6.
        public var levelCount: Int
        public var isArchived: Bool
        public var criteria: [Criterion]

        public init(
            id: UUID, name: String, activity: String, level: SchoolLevel?, track: SchoolTrack?, levelCount: Int,
            isArchived: Bool, criteria: [Criterion]
        ) {
            self.id = id
            self.name = name
            self.activity = activity
            self.level = level
            self.track = track
            self.levelCount = levelCount
            self.isArchived = isArchived
            self.criteria = criteria
        }
    }

    public struct Assessment: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var moment: AssessmentMoment
        /// Nil until it is planned.
        public var day: SchoolDay?
        public var sequenceID: UUID

        public init(id: UUID, moment: AssessmentMoment, day: SchoolDay?, sequenceID: UUID) {
            self.id = id
            self.moment = moment
            self.day = day
            self.sequenceID = sequenceID
        }
    }

    public struct CriterionResult: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        /// Nil when the student was not assessed on it, which is not the lowest level.
        public var rank: Int?
        public var assessmentID: UUID
        public var criterionID: UUID
        public var studentID: UUID

        public init(id: UUID, rank: Int?, assessmentID: UUID, criterionID: UUID, studentID: UUID) {
            self.id = id
            self.rank = rank
            self.assessmentID = assessmentID
            self.criterionID = criterionID
            self.studentID = studentID
        }
    }

    public struct Grade: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var title: String
        public var day: SchoolDay
        /// Out of 20.
        public var value: Double
        /// Replaces the grade computed for the sequence, instead of standing alone.
        public var isCorrection: Bool
        public var studentID: UUID
        public var sequenceID: UUID?

        public init(
            id: UUID, title: String, day: SchoolDay, value: Double, isCorrection: Bool, studentID: UUID,
            sequenceID: UUID?
        ) {
            self.id = id
            self.title = title
            self.day = day
            self.value = value
            self.isCorrection = isCorrection
            self.studentID = studentID
            self.sequenceID = sequenceID
        }
    }

    public var schoolClasses: [SchoolClass]
    public var groups: [StudentGroup]
    public var students: [Student]
    public var sequences: [TeachingSequence]
    public var sessions: [ClassSession]
    public var attendances: [Attendance]
    public var exemptions: [Exemption]
    public var frameworks: [AssessmentFramework]
    public var assessments: [Assessment]
    public var results: [CriterionResult]
    public var grades: [Grade]
    public var timeSlots: [TimeSlot]
    public var breaks: [SchoolBreak]
    public var weekStarts: [WeekLetterStart]
    public var phases: [SessionPhase]
    public var equipment: [EquipmentItem]
    public var bookings: [EquipmentBooking]
    public var teams: [SessionTeam]
    public var members: [TeamMember]
    public var library: [LibraryItem]
    public var libraryUses: [LibraryUse]
    public var notebookPages: [NotebookPage]

    public init(
        schoolClasses: [SchoolClass] = [], groups: [StudentGroup] = [], students: [Student] = [],
        sequences: [TeachingSequence] = [], sessions: [ClassSession] = [], attendances: [Attendance] = [],
        exemptions: [Exemption] = [], frameworks: [AssessmentFramework] = [], assessments: [Assessment] = [],
        results: [CriterionResult] = [], grades: [Grade] = [], timeSlots: [TimeSlot] = [],
        breaks: [SchoolBreak] = [], weekStarts: [WeekLetterStart] = [], phases: [SessionPhase] = [],
        equipment: [EquipmentItem] = [], bookings: [EquipmentBooking] = [], teams: [SessionTeam] = [],
        members: [TeamMember] = [], library: [LibraryItem] = [], libraryUses: [LibraryUse] = [],
        notebookPages: [NotebookPage] = []
    ) {
        self.schoolClasses = schoolClasses
        self.groups = groups
        self.students = students
        self.sequences = sequences
        self.sessions = sessions
        self.attendances = attendances
        self.exemptions = exemptions
        self.frameworks = frameworks
        self.assessments = assessments
        self.results = results
        self.grades = grades
        self.timeSlots = timeSlots
        self.breaks = breaks
        self.weekStarts = weekStarts
        self.phases = phases
        self.equipment = equipment
        self.bookings = bookings
        self.teams = teams
        self.members = members
        self.library = library
        self.libraryUses = libraryUses
        self.notebookPages = notebookPages
    }

    /// A list that the first files do not have is empty.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            schoolClasses: try container.decode([SchoolClass].self, forKey: .schoolClasses),
            groups: try container.decode([StudentGroup].self, forKey: .groups),
            students: try container.decode([Student].self, forKey: .students),
            sequences: try container.decode([TeachingSequence].self, forKey: .sequences),
            sessions: try container.decode([ClassSession].self, forKey: .sessions),
            attendances: try container.decode([Attendance].self, forKey: .attendances),
            exemptions: try container.decode([Exemption].self, forKey: .exemptions),
            frameworks: try container.decodeIfPresent([AssessmentFramework].self, forKey: .frameworks) ?? [],
            assessments: try container.decodeIfPresent([Assessment].self, forKey: .assessments) ?? [],
            results: try container.decodeIfPresent([CriterionResult].self, forKey: .results) ?? [],
            grades: try container.decodeIfPresent([Grade].self, forKey: .grades) ?? [],
            timeSlots: try container.decodeIfPresent([TimeSlot].self, forKey: .timeSlots) ?? [],
            breaks: try container.decodeIfPresent([SchoolBreak].self, forKey: .breaks) ?? [],
            weekStarts: try container.decodeIfPresent([WeekLetterStart].self, forKey: .weekStarts) ?? [],
            phases: try container.decodeIfPresent([SessionPhase].self, forKey: .phases) ?? [],
            equipment: try container.decodeIfPresent([EquipmentItem].self, forKey: .equipment) ?? [],
            bookings: try container.decodeIfPresent([EquipmentBooking].self, forKey: .bookings) ?? [],
            teams: try container.decodeIfPresent([SessionTeam].self, forKey: .teams) ?? [],
            members: try container.decodeIfPresent([TeamMember].self, forKey: .members) ?? [],
            library: try container.decodeIfPresent([LibraryItem].self, forKey: .library) ?? [],
            libraryUses: try container.decodeIfPresent([LibraryUse].self, forKey: .libraryUses) ?? [],
            notebookPages: try container.decodeIfPresent([NotebookPage].self, forKey: .notebookPages) ?? [])
    }
}

public enum BackupError: Error, Equatable {
    case corrupt
    /// The file is larger than the app accepts.
    case tooLarge
    /// A drawing is over `maxDrawingBytes`: the app could not save its page again.
    case drawingTooLarge
    case newerVersion(Int)
}

/// Of the content, written in clear in the first files and sealed in the envelope
/// of those made since. Version 1 held instants instead of days. There is no
/// version 2 of the content: it is the one of the envelope. Version 4 added the notebook:
/// version 1.0 of the app would lose it in silence, and refuses the file instead.
let contentFormatVersion = 4
let contentFormatVersions: Set = [1, 3, contentFormatVersion]

/// A backup read and checked: all that a restore needs.
public struct BackupFileContent: Equatable, Sendable {
    public let createdAt: Date
    /// Without the duplicates of the file.
    public let content: BackupContent
    /// How many records were left out, as another one was about the same thing.
    public let duplicateCount: Int
    /// How many drawings a restore would lose: see `onePagePerSession`.
    public let lostDrawingCount: Int

    public init(createdAt: Date, content: BackupContent) {
        self.createdAt = createdAt
        self.content = content.withoutDuplicates()
        duplicateCount = content.recordCount - self.content.recordCount
        lostDrawingCount = content.onePagePerSession().lostDrawings
    }
}

private struct BackupFile: Codable {
    let formatVersion: Int
    let createdAt: Date
    let content: BackupContent
}

/// The same content always gives the same bytes, whatever the order of its lists.
/// The moment of the backup is written in ISO 8601, to the whole second below.
public func encodeBackup(_ content: BackupContent, createdAt: Date) throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    encoder.dateEncodingStrategy = .custom { date, encoder in
        let seconds = date.timeIntervalSinceReferenceDate.rounded(.down)
        var container = encoder.singleValueContainer()
        try container.encode(Date(timeIntervalSinceReferenceDate: seconds).ISO8601Format())
    }
    let file = BackupFile(formatVersion: contentFormatVersion, createdAt: createdAt, content: content.sortedByID())
    return try encoder.encode(file)
}

/// Returns only content that is safe to restore: known values, unique ids, no broken link,
/// one mark for a student in a session, results that fit their framework and no exemption
/// ending before it starts.
public func decodeBackup(_ data: Data, calendar: Calendar = .current) throws -> BackupContent {
    try decodeBackupFile(data, calendar: calendar).content
}

/// The same with the day and time the backup was made. An encrypted file has to be
/// opened first, and is refused here. `calendar` is only for the first files, which
/// held instants instead of days.
public func decodeBackupFile(_ data: Data, calendar: Calendar = .current) throws -> BackupFileContent {
    guard contentFormatVersions.contains(try backupFormatVersion(of: data)) else { throw BackupError.corrupt }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    decoder.userInfo[SchoolDay.calendarKey] = calendar
    guard let file = try? decoder.decode(BackupFile.self, from: data), file.content.isConsistent,
        file.content.hasValidAssessments, file.content.hasValidPlanning, file.content.hasValidTeams, file.content.hasValidLibrary,
        file.content.hasValidNotebook
    else { throw BackupError.corrupt }
    // All of them, before a second page of a session is left out.
    guard file.content.notebookPages.allSatisfy({ $0.drawing?.count ?? 0 <= maxDrawingBytes })
    else { throw BackupError.drawingTooLarge }
    return BackupFileContent(createdAt: file.createdAt, content: file.content)
}

/// True when there is data and no backup made in the last 6 calendar days.
public func backupIsDue(last: Date?, now: Date, hasData: Bool, calendar: Calendar) -> Bool {
    guard hasData else { return false }
    guard let last else { return true }
    let days = calendar.dateComponents(
        [.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)
    ).day ?? 0
    return days >= 7
}

/// The line that reminds to make a backup, or nil when none is due.
public func backupReminderText(last: Date?, now: Date, hasData: Bool, calendar: Calendar) -> String? {
    guard backupIsDue(last: last, now: now, hasData: hasData, calendar: calendar) else { return nil }
    return last == nil ? noBackupText : "Dernière sauvegarde : il y a 7 jours ou plus"
}

public let noBackupText = "Aucune sauvegarde pour le moment"

public enum LastCopy: Equatable, Sendable {
    /// Written by this device, then read again.
    case verified
    /// Written by this device, but not read again.
    case unverified
    /// The data comes from this copy, and none was written since.
    case restored
}

/// The line about the last copy, by its date.
public func backupCopyText(_ date: Date, _ copy: LastCopy, calendar: Calendar) -> String {
    let day = fullDayText(date, calendar: calendar)
    return switch copy {
    case .verified: "Copie du \(day) · Vérifiée"
    case .unverified: "Copie du \(day) · Non vérifiée"
    case .restored: "Données reprises de la copie du \(day)"
    }
}

/// How much a backup or a device holds, to compare them before a restore.
/// What is archived counts too, as it is replaced like the rest.
public struct BackupCounts: Equatable, Sendable {
    public var schoolClasses: Int
    public var groups: Int
    public var students: Int
    public var sequences: Int
    public var sessions: Int

    public init(schoolClasses: Int, groups: Int, students: Int, sequences: Int, sessions: Int) {
        self.schoolClasses = schoolClasses
        self.groups = groups
        self.students = students
        self.sequences = sequences
        self.sessions = sessions
    }

    public init(_ content: BackupContent) {
        self.init(
            schoolClasses: content.schoolClasses.count, groups: content.groups.count,
            students: content.students.count, sequences: content.sequences.count,
            sessions: content.sessions.count)
    }
}

/// The name to propose for a file, such as "Taiiku no Sensei 2026-12-28.senseibackup".
/// It never names a class or a student.
public func backupFileName(appName: String, on date: Date, calendar: Calendar) -> String {
    "\(appName) \(isoDayText(date, calendar: calendar)).senseibackup"
}

extension BackupContent {
    fileprivate func sortedByID() -> BackupContent {
        var groups = sortedByIdentifier(groups)
        for index in groups.indices {
            groups[index].studentIDs.sort { $0.uuidString < $1.uuidString }
        }
        return BackupContent(
            schoolClasses: sortedByIdentifier(schoolClasses), groups: groups,
            students: sortedByIdentifier(students), sequences: sortedByIdentifier(sequences),
            sessions: sortedByIdentifier(sessions), attendances: sortedByIdentifier(attendances),
            exemptions: sortedByIdentifier(exemptions), frameworks: sortedFrameworks,
            assessments: sortedByIdentifier(assessments), results: sortedByIdentifier(results),
            grades: sortedByIdentifier(grades), timeSlots: sortedByIdentifier(timeSlots),
            breaks: sortedByIdentifier(breaks), weekStarts: sortedByIdentifier(weekStarts),
            phases: sortedByIdentifier(phases), equipment: sortedByIdentifier(equipment),
            bookings: sortedByIdentifier(bookings), teams: sortedByIdentifier(teams),
            members: sortedByIdentifier(members), library: sortedByIdentifier(library),
            libraryUses: sortedByIdentifier(libraryUses), notebookPages: sortedByIdentifier(notebookPages))
    }

    private var sortedFrameworks: [AssessmentFramework] {
        sortedByIdentifier(frameworks).map { framework in
            var framework = framework
            framework.criteria = sortedByIdentifier(framework.criteria).map { criterion in
                var criterion = criterion
                criterion.levels = sortedByIdentifier(criterion.levels)
                return criterion
            }
            return framework
        }
    }

    fileprivate var isConsistent: Bool {
        let criteria = frameworks.flatMap(\.criteria)
        let idLists =
            [
                schoolClasses.map(\.id), groups.map(\.id), students.map(\.id), sequences.map(\.id),
                sessions.map(\.id), attendances.map(\.id), exemptions.map(\.id), frameworks.map(\.id),
                criteria.map(\.id), criteria.flatMap(\.levels).map(\.id), assessments.map(\.id),
                results.map(\.id), grades.map(\.id),
            ] + groups.map(\.studentIDs)
        guard idLists.allSatisfy({ Set($0).count == $0.count }) else { return false }

        let classIDs = Set(schoolClasses.map(\.id))
        let groupIDs = Set(groups.map(\.id))
        let studentIDs = Set(students.map(\.id))
        let sequenceIDs = Set(sequences.map(\.id))
        let sessionIDs = Set(sessions.map(\.id))
        let frameworkIDs = Set(frameworks.map(\.id))
        let criterionIDs = Set(criteria.map(\.id))
        let assessmentIDs = Set(assessments.map(\.id))

        return groups.allSatisfy { studentIDs.isSuperset(of: $0.studentIDs) }
            && students.allSatisfy { $0.schoolClassID.map(classIDs.contains) ?? true }
            && sequences.allSatisfy { sequence in
                switch (sequence.schoolClassID, sequence.groupID) {
                case (let classID?, nil): classIDs.contains(classID)
                case (nil, let groupID?): groupIDs.contains(groupID)
                default: false
                }
            }
            && sessions.allSatisfy { sequenceIDs.contains($0.sequenceID) }
            && attendances.allSatisfy { studentIDs.contains($0.studentID) && sessionIDs.contains($0.sessionID) }
            && exemptions.allSatisfy { studentIDs.contains($0.studentID) && $0.endDay >= $0.startDay }
            && sequences.allSatisfy { $0.frameworkID.map(frameworkIDs.contains) ?? true }
            && assessments.allSatisfy { sequenceIDs.contains($0.sequenceID) }
            && results.allSatisfy {
                assessmentIDs.contains($0.assessmentID) && criterionIDs.contains($0.criterionID)
                    && studentIDs.contains($0.studentID)
            }
            && grades.allSatisfy {
                studentIDs.contains($0.studentID) && ($0.sequenceID.map(sequenceIDs.contains) ?? true)
            }
    }
}

extension BackupContent {
    /// The rules of docs/parallel-development.md that no choice can repair: a file
    /// that breaks one is refused before anything is written. Duplicates are not in
    /// them, as `withoutDuplicates` keeps one. The links were checked before.
    fileprivate var hasValidAssessments: Bool {
        for framework in frameworks {
            guard (2...6).contains(framework.levelCount) else { return false }
            for criterion in framework.criteria {
                let ranks = criterion.levels.map(\.rank)
                guard Set(ranks).count == ranks.count,
                    ranks.allSatisfy({ (1...framework.levelCount).contains($0) }),
                    criterion.levels.allSatisfy({ $0.points.isFinite && $0.points >= 0 })
                else { return false }
            }
        }
        guard grades.allSatisfy({ (0...20).contains($0.value) && (!$0.isCorrection || $0.sequenceID != nil) })
        else { return false }

        // Each result is about a criterion of the framework that its sequence follows.
        let frameworkOfSequence = Dictionary(uniqueKeysWithValues: sequences.map { ($0.id, $0.frameworkID) })
        let sequenceOfAssessment = Dictionary(uniqueKeysWithValues: assessments.map { ($0.id, $0.sequenceID) })
        let criteria = Dictionary(
            uniqueKeysWithValues: frameworks.flatMap { framework in
                framework.criteria.map { ($0.id, (frameworkID: framework.id, ranks: Set($0.levels.map(\.rank)))) }
            })
        return results.allSatisfy { result in
            guard let criterion = criteria[result.criterionID],
                let sequenceID = sequenceOfAssessment[result.assessmentID],
                frameworkOfSequence[sequenceID] == criterion.frameworkID
            else { return false }
            // Without its level, a rank has no points.
            return result.rank.map(criterion.ranks.contains) ?? true
        }
    }
}

private func sortedByIdentifier<Item: Identifiable>(_ items: [Item]) -> [Item] where Item.ID == UUID {
    items.sorted { $0.id.uuidString < $1.id.uuidString }
}
