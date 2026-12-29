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

        public init(id: UUID, name: String, level: SchoolLevel, track: SchoolTrack, schoolYear: String, isArchived: Bool) {
            self.id = id
            self.name = name
            self.level = level
            self.track = track
            self.schoolYear = schoolYear
            self.isArchived = isArchived
        }
    }

    public struct StudentGroup: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var schoolYear: String
        public var isArchived: Bool
        public var studentIDs: [UUID]

        public init(id: UUID, name: String, schoolYear: String, isArchived: Bool, studentIDs: [UUID]) {
            self.id = id
            self.name = name
            self.schoolYear = schoolYear
            self.isArchived = isArchived
            self.studentIDs = studentIDs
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
        public var startDate: Date
        public var schoolClassID: UUID?
        public var groupID: UUID?

        public init(
            id: UUID, title: String, activity: String, objective: String, startDate: Date,
            schoolClassID: UUID?, groupID: UUID?
        ) {
            self.id = id
            self.title = title
            self.activity = activity
            self.objective = objective
            self.startDate = startDate
            self.schoolClassID = schoolClassID
            self.groupID = groupID
        }
    }

    public struct ClassSession: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var date: Date
        public var isValidated: Bool
        public var sequenceID: UUID

        public init(id: UUID, date: Date, isValidated: Bool, sequenceID: UUID) {
            self.id = id
            self.date = date
            self.isValidated = isValidated
            self.sequenceID = sequenceID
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
        public var startDate: Date
        public var endDate: Date
        public var studentID: UUID

        public init(id: UUID, startDate: Date, endDate: Date, studentID: UUID) {
            self.id = id
            self.startDate = startDate
            self.endDate = endDate
            self.studentID = studentID
        }
    }

    public var schoolClasses: [SchoolClass]
    public var groups: [StudentGroup]
    public var students: [Student]
    public var sequences: [TeachingSequence]
    public var sessions: [ClassSession]
    public var attendances: [Attendance]
    public var exemptions: [Exemption]

    public init(
        schoolClasses: [SchoolClass] = [], groups: [StudentGroup] = [], students: [Student] = [],
        sequences: [TeachingSequence] = [], sessions: [ClassSession] = [], attendances: [Attendance] = [],
        exemptions: [Exemption] = []
    ) {
        self.schoolClasses = schoolClasses
        self.groups = groups
        self.students = students
        self.sequences = sequences
        self.sessions = sessions
        self.attendances = attendances
        self.exemptions = exemptions
    }
}

public enum BackupError: Error, Equatable {
    case corrupt
    case newerVersion(Int)
}

/// Of the content, written in clear in the first files and sealed in the envelope
/// of those made since.
private let contentFormatVersion = 1

/// A backup read and checked: all that a restore needs.
public struct BackupFileContent: Equatable, Sendable {
    public let createdAt: Date
    public let content: BackupContent

    public init(createdAt: Date, content: BackupContent) {
        self.createdAt = createdAt
        self.content = content
    }
}

private struct BackupFile: Codable {
    let formatVersion: Int
    let createdAt: Date
    let content: BackupContent
}

/// The same content always gives the same bytes, whatever the order of its lists.
/// Dates are written in ISO 8601 to the whole second: fractions are rounded down,
/// so a date never moves to another day.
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

/// Returns only content that is safe to restore: known values, unique ids, no broken link
/// and no exemption ending before it starts.
public func decodeBackup(_ data: Data) throws -> BackupContent {
    try decodeBackupFile(data).content
}

/// The same with the day and time the backup was made. An encrypted file has to be
/// opened first, and is refused here.
public func decodeBackupFile(_ data: Data) throws -> BackupFileContent {
    let version = try backupFormatVersion(of: data)
    guard version == contentFormatVersion else {
        // Not opened yet, or content newer than this app inside an envelope it knows.
        if (try? JSONDecoder().decode(BackupEnvelope.self, from: data)) != nil { throw BackupError.corrupt }
        throw BackupError.newerVersion(version)
    }
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    guard let file = try? decoder.decode(BackupFile.self, from: data), file.content.isConsistent
    else { throw BackupError.corrupt }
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
            exemptions: sortedByIdentifier(exemptions))
    }

    fileprivate var isConsistent: Bool {
        let idLists =
            [
                schoolClasses.map(\.id), groups.map(\.id), students.map(\.id), sequences.map(\.id),
                sessions.map(\.id), attendances.map(\.id), exemptions.map(\.id),
            ] + groups.map(\.studentIDs)
        guard idLists.allSatisfy({ Set($0).count == $0.count }) else { return false }

        let classIDs = Set(schoolClasses.map(\.id))
        let groupIDs = Set(groups.map(\.id))
        let studentIDs = Set(students.map(\.id))
        let sequenceIDs = Set(sequences.map(\.id))
        let sessionIDs = Set(sessions.map(\.id))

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
            && exemptions.allSatisfy { studentIDs.contains($0.studentID) && $0.endDate >= $0.startDate }
    }
}

private func sortedByIdentifier<Item: Identifiable>(_ items: [Item]) -> [Item] where Item.ID == UUID {
    items.sorted { $0.id.uuidString < $1.id.uuidString }
}
