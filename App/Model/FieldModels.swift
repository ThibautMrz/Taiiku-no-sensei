import Foundation
import SenseiCore
import SwiftData

// The teams of a session. The rules of Models.swift apply here too.

@Model final class SessionTeam {
    var id: UUID = UUID()
    var name: String = ""
    /// Place in the session, from 0.
    var position: Int = 0
    var session: ClassSession?
    @Relationship(deleteRule: .nullify, inverse: \TeamMember.team)
    var members: [TeamMember]?

    init(name: String, position: Int, id: UUID = UUID()) {
        self.id = id
        self.name = name
        self.position = position
    }
}

/// What a student does in a session, once at most: a team, or a role such as referee
/// for one who does not play.
@Model final class TeamMember {
    var id: UUID = UUID()
    var role: String = ""
    /// Another draw leaves this student where the teacher put them.
    var isPlacedByHand: Bool = false
    var student: Student?
    var session: ClassSession?
    var team: SessionTeam?

    init(role: String = "", isPlacedByHand: Bool = false, id: UUID = UUID()) {
        self.id = id
        self.role = role
        self.isPlacedByHand = isPlacedByHand
    }
}

extension ClassSession {
    /// The timer. Nil when the session is not under way. A backup leaves it out.
    var clock: FieldClock? {
        get {
            clockStartedAt.map {
                FieldClock(
                    phase: clockPhase, startedAt: $0, pausedAt: clockPausedAt, pausedSeconds: clockPausedSeconds)
            }
        }
        set {
            clockPhase = newValue?.phase ?? 0
            clockStartedAt = newValue?.startedAt
            clockPausedAt = newValue?.pausedAt
            clockPausedSeconds = newValue?.pausedSeconds ?? 0
        }
    }

    /// What was noted at the end. The next session shows `followUp`, and its own
    /// preparation is left as it is.
    var report: SessionReport {
        get {
            SessionReport(
                outcome: reportOutcomeRaw.flatMap(SessionOutcome.init), observations: observations,
                followUp: followUp, isTidy: isTidy)
        }
        set {
            reportOutcomeRaw = newValue.outcome?.rawValue
            observations = newValue.observations
            followUp = newValue.followUp
            isTidy = newValue.isTidy
        }
    }
}
