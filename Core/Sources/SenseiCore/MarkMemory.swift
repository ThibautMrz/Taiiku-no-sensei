import Foundation

/// A mark as it is recorded, with what tells how it came there.
public struct RecordedMark: Equatable, Sendable {
    public let mark: AttendanceMark
    /// Set by hand, so that a later change of exemption leaves it as it is.
    public let isManual: Bool
    /// Added in a session already validated.
    public let isLateAddition: Bool

    public init(mark: AttendanceMark, isManual: Bool, isLateAddition: Bool) {
        self.mark = mark
        self.isManual = isManual
        self.isLateAddition = isLateAddition
    }
}

/// The marks that taps on "Absent" replaced, so that a second tap gives them
/// back. Held by the home screen, so it outlives the board of one class or
/// sequence. Nothing of it is saved: it is empty after a relaunch.
public struct MarkMemory: Equatable, Sendable {
    private struct Key: Hashable, Sendable {
        let studentID: UUID
        let sessionID: UUID
    }

    private var marks: [Key: RecordedMark] = [:]

    public init() {}

    /// Nil when there is nothing to give back.
    public func mark(of studentID: UUID, in sessionID: UUID) -> RecordedMark? {
        marks[Key(studentID: studentID, sessionID: sessionID)]
    }

    /// `mark` is nil for a student who had no record: nothing is remembered then.
    public mutating func remember(_ mark: RecordedMark?, of studentID: UUID, in sessionID: UUID) {
        marks[Key(studentID: studentID, sessionID: sessionID)] = mark
    }

    public mutating func forget(_ studentID: UUID, in sessionID: UUID) {
        remember(nil, of: studentID, in: sessionID)
    }
}
