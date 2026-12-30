import Foundation

/// The timer of a session on the field. It holds dates, never a count: the time left is
/// right after the screen was locked or the app was closed.
public struct FieldClock: Codable, Equatable, Sendable {
    /// Place of the phase under way, from 0.
    public private(set) var phase: Int
    /// When this phase started.
    public private(set) var startedAt: Date
    /// Since when it is stopped. Nil while it runs.
    public private(set) var pausedAt: Date?
    /// The pauses already over, in this phase.
    public private(set) var pausedSeconds: TimeInterval

    public init(phase: Int = 0, startedAt: Date, pausedAt: Date? = nil, pausedSeconds: TimeInterval = 0) {
        self.phase = max(phase, 0)
        self.startedAt = startedAt
        self.pausedAt = pausedAt
        self.pausedSeconds = max(pausedSeconds, 0)
    }

    public var isPaused: Bool { pausedAt != nil }

    /// The seconds of the phase, without the pauses. Never negative, even when the
    /// clock of the device was set back.
    public func elapsed(at now: Date) -> TimeInterval {
        max((pausedAt ?? now).timeIntervalSince(startedAt) - pausedSeconds, 0)
    }

    /// The seconds left of a phase that lasts so many minutes. Negative once it is late.
    public func remaining(ofMinutes minutes: Int, at now: Date) -> TimeInterval {
        TimeInterval(phaseMinutes(minutes)) * 60 - elapsed(at: now)
    }

    public mutating func pause(at now: Date) {
        if pausedAt == nil { pausedAt = now }
    }

    public mutating func resume(at now: Date) {
        guard let pausedAt else { return }
        pausedSeconds += max(now.timeIntervalSince(pausedAt), 0)
        self.pausedAt = nil
    }

    /// Another phase starts at once, from its beginning.
    public mutating func go(to phase: Int, at now: Date) {
        self = FieldClock(phase: phase, startedAt: now)
    }

    /// The same phase with its times, at another place among the others.
    public func moved(to place: Int) -> FieldClock {
        FieldClock(phase: place, startedAt: startedAt, pausedAt: pausedAt, pausedSeconds: pausedSeconds)
    }
}

/// "21:00", "1:05:00", and "+0:12" once the time is over.
public func clockText(_ seconds: TimeInterval) -> String {
    // Rounded up, so that "0:00" is shown only at the end.
    let whole = Int(seconds.rounded(.up))
    let value = abs(whole)
    let (hours, minutes, rest) = (value / 3600, value / 60 % 60, value % 60)
    func two(_ number: Int) -> String { number < 10 ? "0\(number)" : "\(number)" }
    let text = hours > 0 ? "\(hours):\(two(minutes)):\(two(rest))" : "\(minutes):\(two(rest))"
    return whole < 0 ? "+\(text)" : text
}
