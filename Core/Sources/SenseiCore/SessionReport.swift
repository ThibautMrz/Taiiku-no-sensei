import Foundation

/// How far the class went with the objective of the day. The raw values are stored:
/// they never change.
public enum SessionOutcome: String, Codable, CaseIterable, Sendable {
    case toReview, progressing, reached

    public var title: String {
        switch self {
        case .toReview: "À revoir"
        case .progressing: "En progrès"
        case .reached: "Atteint"
        }
    }
}

public struct SessionReport: Codable, Equatable, Sendable {
    /// Nil until it is chosen.
    public var outcome: SessionOutcome?
    public var observations: String
    /// What to take up again in the next session.
    public var followUp: String
    /// The equipment was put away.
    public var isTidy: Bool

    public init(outcome: SessionOutcome? = nil, observations: String = "", followUp: String = "", isTidy: Bool = false) {
        self.outcome = outcome
        self.observations = observations
        self.followUp = followUp
        self.isTidy = isTidy
    }

    public var isEmpty: Bool { self == SessionReport() }
}
