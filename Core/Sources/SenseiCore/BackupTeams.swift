import Foundation

/// The teams in a backup. Missing before version 3.
extension BackupContent {
    public struct SessionTeam: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var name: String
        public var position: Int
        public var sessionID: UUID

        public init(id: UUID, name: String, position: Int, sessionID: UUID) {
            self.id = id
            self.name = name
            self.position = position
            self.sessionID = sessionID
        }
    }

    public struct TeamMember: Codable, Equatable, Sendable, Identifiable {
        public var id: UUID
        public var role: String
        public var isPlacedByHand: Bool
        public var studentID: UUID
        public var sessionID: UUID
        /// Nil for a student with a role only.
        public var teamID: UUID?

        public init(id: UUID, role: String, isPlacedByHand: Bool, studentID: UUID, sessionID: UUID, teamID: UUID?) {
            self.id = id
            self.role = role
            self.isPlacedByHand = isPlacedByHand
            self.studentID = studentID
            self.sessionID = sessionID
            self.teamID = teamID
        }
    }

    /// A team and its members are of the same session.
    var hasValidTeams: Bool {
        guard Set(teams.map(\.id)).count == teams.count, Set(members.map(\.id)).count == members.count
        else { return false }
        let sessionIDs = Set(sessions.map(\.id))
        let studentIDs = Set(students.map(\.id))
        let sessionOfTeam = Dictionary(teams.map { ($0.id, $0.sessionID) }, uniquingKeysWith: { first, _ in first })
        return teams.allSatisfy { sessionIDs.contains($0.sessionID) }
            && members.allSatisfy { member in
                sessionIDs.contains(member.sessionID) && studentIDs.contains(member.studentID)
                    && (member.teamID.map { sessionOfTeam[$0] == member.sessionID } ?? true)
            }
    }
}
