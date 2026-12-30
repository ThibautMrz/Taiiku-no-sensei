import Foundation
import SenseiCore
import SwiftData

/// A team while it is made. Nothing is written before the teacher keeps the teams.
struct TeamDraft: Equatable, Identifiable {
    struct Player: Equatable, Identifiable {
        /// Of the student.
        let id: UUID
        var isPlacedByHand = false
    }

    var id = UUID()
    var name: String
    var players: [Player] = []

    /// The name of the team at this place, from 0.
    static func name(at index: Int) -> String {
        let names = ["Bleue", "Verte", "Violette", "Orange", "Rouge", "Jaune", "Blanche", "Noire"]
        return index < names.count ? names[index] : "Équipe \(index + 1)"
    }
}

/// The session on the field: its timer, its teams and its report. As everywhere in the
/// store, a change is saved before the method returns. None of them validates the
/// attendance.
extension SenseiStore {
    // MARK: Timer

    /// Starts at the first phase. A session is under way alone: the timer of another one
    /// stops. One already under way goes on.
    func start(_ session: ClassSession, at now: Date) throws {
        guard session.clock == nil, !session.isCancelled else { return }
        let others = try running().filter { $0.id != session.id }.map { ($0, $0.clock) }
        for (other, _) in others { other.clock = nil }
        session.clock = FieldClock(startedAt: now)
        try save {
            session.clock = nil
            for (other, clock) in others { other.clock = clock }
        }
    }

    /// Nil ends the session. A cancelled one is never under way.
    func setClock(_ clock: FieldClock?, of session: ClassSession) throws {
        guard clock == nil || !session.isCancelled else { return }
        let old = session.clock
        session.clock = clock
        try save { session.clock = old }
    }

    private func running() throws -> [ClassSession] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<ClassSession> { $0.clockStartedAt != nil }))
    }

    // MARK: Teams

    /// The students expected or marked by hand, by what they do on the day. The absent
    /// ones are in neither list.
    func players(of session: ClassSession) -> (playing: [Student], exempt: [Student]) {
        guard let sequence = session.sequence else { return ([], []) }
        var (playing, exempt): ([Student], [Student]) = ([], [])
        for student in rows(for: sequence) {
            switch mark(for: student, in: session)?.status {
            case .present: playing.append(student)
            case .exempt: exempt.append(student)
            case .absent, nil: break
            }
        }
        return (playing, exempt)
    }

    /// Replaces the teams of the session. `roles` gives that of students who do not
    /// play, by id.
    func setTeams(_ drafts: [TeamDraft], roles: [UUID: String], of session: ClassSession) throws {
        let (oldTeams, oldMembers) = (session.teams ?? [], session.members ?? [])
        let links = oldMembers.map { (member: $0, student: $0.student, team: $0.team) }
        let students = Dictionary(
            try context.fetch(FetchDescriptor<Student>()).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for member in oldMembers {
            member.team = nil
            member.student = nil
            member.session = nil
            context.delete(member)
        }
        for team in oldTeams {
            team.session = nil
            context.delete(team)
        }
        var (teams, members): ([SessionTeam], [TeamMember]) = ([], [])
        var placed = Set<UUID>()
        func add(_ id: UUID, role: String, isPlacedByHand: Bool, team: SessionTeam?) {
            guard let student = students[id], placed.insert(id).inserted else { return }
            let member = TeamMember(role: role, isPlacedByHand: isPlacedByHand)
            context.insert(member)
            member.student = student
            member.session = session
            member.team = team
            members.append(member)
        }
        for (position, draft) in drafts.enumerated() {
            let team = SessionTeam(name: draft.name.trimmed, position: position)
            context.insert(team)
            team.session = session
            teams.append(team)
            for player in draft.players {
                add(player.id, role: "", isPlacedByHand: player.isPlacedByHand, team: team)
            }
        }
        for (id, role) in roles where !role.trimmed.isEmpty {
            add(id, role: role.trimmed, isPlacedByHand: true, team: nil)
        }
        try save {
            for member in members {
                member.team = nil
                member.student = nil
                member.session = nil
            }
            teams.forEach { $0.session = nil }
            oldTeams.forEach { $0.session = session }
            for link in links {
                link.member.session = session
                link.member.student = link.student
                link.member.team = link.team
            }
        }
    }

    // MARK: Report

    func setReport(_ report: SessionReport, of session: ClassSession) throws {
        let old = session.report
        var new = report
        new.observations = report.observations.trimmed
        new.followUp = report.followUp.trimmed
        session.report = new
        try save { session.report = old }
    }

    /// What the session before asked to take up again. It is only a proposal: the
    /// preparation of this one stays as it is.
    func followUp(for session: ClassSession) -> (text: String, day: SchoolDay)? {
        let held = (session.sequence?.sessions ?? []).filter { !$0.isCancelled || $0.id == session.id }.inOrder()
        guard let index = held.firstIndex(where: { $0.id == session.id }), index > 0 else { return nil }
        let before = held[index - 1]
        return before.followUp.isEmpty ? nil : (before.followUp, before.day)
    }
}

extension ClassSession {
    /// The teams, without a student who no longer plays.
    func teamDrafts(playing ids: Set<UUID>) -> [TeamDraft] {
        (teams ?? []).filter { !$0.isGone }.sorted { ($0.position, $0.id.uuidString) < ($1.position, $1.id.uuidString) }
            .map { team in
                let members = (team.members ?? []).filter { !$0.isGone }.compactMap { member -> (Student, Bool)? in
                    guard let student = member.student, ids.contains(student.id) else { return nil }
                    return (student, member.isPlacedByHand)
                }
                return TeamDraft(
                    id: team.id, name: team.name,
                    players: members.sorted { nameOrder($0.0.fullName, $0.0.id, $1.0.fullName, $1.0.id) }
                        .map { TeamDraft.Player(id: $0.0.id, isPlacedByHand: $0.1) })
            }
    }

    /// By student.
    var roles: [UUID: String] {
        let pairs = (members ?? []).filter { !$0.isGone && !$0.role.isEmpty }.compactMap { member in
            member.student.map { ($0.id, member.role) }
        }
        return Dictionary(pairs, uniquingKeysWith: { first, _ in first })
    }
}

extension [TeamDraft] {
    /// New teams of these players. Those placed by hand stay in their team.
    func drawn(
        of players: [UUID], teamCount: Int, using generator: inout some RandomNumberGenerator
    ) -> [TeamDraft] {
        let kept = map { $0.players.filter(\.isPlacedByHand).map(\.id) }
        let placed = Set(kept.joined())
        return drawTeams(of: players, teamCount: teamCount, keeping: kept, using: &generator).enumerated()
            .map { index, ids in
                TeamDraft(
                    id: index < count ? self[index].id : UUID(),
                    name: index < count ? self[index].name : TeamDraft.name(at: index),
                    players: ids.map { id in
                        TeamDraft.Player(
                            id: id, isPlacedByHand: index < count && placed.contains(id) && kept[index].contains(id))
                    })
            }
    }

    /// Puts a student by hand in the team `id`, out of any other.
    func placing(_ student: UUID, in id: UUID) -> [TeamDraft] {
        map { team in
            var team = team
            team.players.removeAll { $0.id == student }
            if team.id == id { team.players.append(TeamDraft.Player(id: student, isPlacedByHand: true)) }
            return team
        }
    }
}
