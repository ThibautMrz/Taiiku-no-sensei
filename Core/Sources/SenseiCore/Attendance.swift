import Foundation

public enum AttendanceStatus: String, Codable, CaseIterable, Sendable {
    case present, absent, exempt
}

/// The mark of one student for one session. An absent student never has a forgotten kit.
public struct AttendanceMark: Codable, Equatable, Sendable {
    public let status: AttendanceStatus
    public let forgotKit: Bool

    public init(status: AttendanceStatus = .present, forgotKit: Bool = false) {
        self.status = status
        self.forgotKit = status != .absent && forgotKit
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            status: try container.decode(AttendanceStatus.self, forKey: .status),
            forgotKit: try container.decode(Bool.self, forKey: .forgotKit)
        )
    }

    public func withStatus(_ status: AttendanceStatus) -> AttendanceMark {
        AttendanceMark(status: status, forgotKit: forgotKit)
    }

    public func togglingKit() -> AttendanceMark {
        AttendanceMark(status: status, forgotKit: !forgotKit)
    }
}

/// A span of whole days, both bounds included.
public struct DayRange: Codable, Equatable, Sendable {
    public let start: Date, end: Date

    /// Fails when `end` is before `start`.
    /// Callers must pass start-of-day dates: this compares instants while `contains` compares days.
    public init?(start: Date, end: Date) {
        guard end >= start else { return nil }
        self.start = start
        self.end = end
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let start = try container.decode(Date.self, forKey: .start)
        let end = try container.decode(Date.self, forKey: .end)
        guard let range = DayRange(start: start, end: end) else {
            throw DecodingError.dataCorruptedError(
                forKey: .end, in: container, debugDescription: "Range ends before it starts")
        }
        self = range
    }

    public func contains(_ date: Date, calendar: Calendar) -> Bool {
        calendar.compare(date, to: start, toGranularity: .day) != .orderedAscending
            && calendar.compare(date, to: end, toGranularity: .day) != .orderedDescending
    }
}

/// The mark a student starts with in a session held on `date`.
public func defaultMark(on date: Date, exemptions: [DayRange], calendar: Calendar) -> AttendanceMark {
    let isExempt = exemptions.contains { $0.contains(date, calendar: calendar) }
    return AttendanceMark(status: isExempt ? .exempt : .present)
}

public struct AttendanceEntry: Sendable {
    public let mark: AttendanceMark
    public let isValidated: Bool

    public init(mark: AttendanceMark, isValidated: Bool) {
        self.mark = mark
        self.isValidated = isValidated
    }
}

/// Counts over validated sessions only.
public struct AttendanceTotals: Equatable, Sendable {
    public let absences: Int, forgottenKits: Int, exemptions: Int

    public init(_ entries: [AttendanceEntry]) {
        let marks = entries.filter(\.isValidated).map(\.mark)
        absences = marks.count { $0.status == .absent }
        forgottenKits = marks.count { $0.forgotKit }
        exemptions = marks.count { $0.status == .exempt }
    }
}
