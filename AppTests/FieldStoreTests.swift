import Foundation
import SenseiCore
import SwiftData
import Testing

@testable import Sensei

/// Ten students with badminton on 7 and 14 September. "Élève 1" is exempt on the 7th.
@MainActor
struct FieldStoreTests {
    let database: TestDatabase
    let store: SenseiStore
    let context: ModelContext
    let students: [Student]
    let session1: ClassSession
    let session2: ClassSession
    let now: Date

    init() throws {
        let database = try TestDatabase()
        self.database = database
        store = database.store
        context = database.context
        let classe = database.schoolClass("2de 4")
        students = (0..<10).map { database.student("Élève \($0)", in: classe) }
        let sequence = try database.sequence(
            "", owner: .schoolClass(classe), dates: [database.day(9, 7), database.day(9, 14)])
        session1 = sequence.sessionsByDate[0]
        session2 = sequence.sessionsByDate[1]
        now = try database.day(9, 7, hour: 14)
        try store.addExemption(
            try #require(DayRange(start: database.day(9, 7), end: database.day(9, 7))), to: students[1])
    }

    private struct SaveFailure: Error {}

    private var failingStore: SenseiStore {
        SenseiStore(context: context, calendar: database.calendar) { _ in throw SaveFailure() }
    }

    @Test func theTimerIsSavedAndNeverValidates() throws {
        try store.start(session1, at: now)
        var clock = try #require(session1.clock)
        clock.pause(at: now + 60)
        try store.setClock(clock, of: session1)

        let read = try #require(
            try ModelContext(database.container).fetch(FetchDescriptor<ClassSession>()).first { $0.clock != nil })
        #expect(read.id == session1.id)
        #expect(read.clock?.elapsed(at: now + 5000) == 60)
        #expect(!read.isValidated)

        try store.start(session1, at: now + 9000)
        #expect(session1.clock == clock)
        try store.setClock(nil, of: session1)
        #expect(session1.clock == nil && !session1.isValidated)
    }

    @Test func oneSessionIsUnderWayAtATime() throws {
        try store.start(session1, at: now)
        #expect(throws: SaveFailure.self) { try failingStore.start(session2, at: now + 10) }
        #expect(session1.clock != nil && session2.clock == nil)

        try store.start(session2, at: now + 10)
        #expect(session1.clock == nil && session2.clock != nil)
        #expect(!context.hasChanges)
    }

    @Test func aCancelledSessionIsNotUnderWay() throws {
        try store.start(session1, at: now)
        let clock = try #require(session1.clock)
        #expect(throws: SaveFailure.self) { try failingStore.setCancelled(true, for: session1) }
        #expect(session1.clock == clock && !session1.isCancelled)

        try store.setCancelled(true, for: session1)
        #expect(session1.clock == nil)
        try store.setClock(clock, of: session1)
        try store.start(session1, at: now + 60)
        #expect(session1.clock == nil)

        // Held again, it starts from the beginning.
        try store.setCancelled(false, for: session1)
        #expect(session1.clock == nil)
        try store.start(session1, at: now + 120)
        #expect(session1.clock == FieldClock(startedAt: now + 120))
        #expect(!context.hasChanges)
    }

    @Test func theTimerStaysOnItsPhase() throws {
        var phases = ["Échauffement", "Jeu", "Bilan"].map { PhaseDraft(title: $0, durationMinutes: 10) }
        try store.prepare(session1, objective: "", notes: "", phases: phases)
        try store.start(session1, at: now)
        var clock = try #require(session1.clock)
        clock.go(to: 1, at: now + 600)
        clock.pause(at: now + 660)
        try store.setClock(clock, of: session1)

        // The first one goes: "Jeu" is now the first, with its times.
        phases.removeFirst()
        #expect(throws: SaveFailure.self) {
            try failingStore.prepare(session1, objective: "", notes: "", phases: phases)
        }
        #expect(session1.clock == clock)
        try store.prepare(session1, objective: "", notes: "", phases: phases)
        #expect(session1.clock == clock.moved(to: 0))
        #expect(session1.clock?.elapsed(at: now + 9000) == 60)

        phases.swapAt(0, 1)
        try store.prepare(session1, objective: "", notes: "", phases: phases)
        #expect(session1.clock?.phase == 1)

        // "Jeu" itself stays while it is under way.
        #expect(throws: StoreError.phaseUnderWay) {
            try store.prepare(session1, objective: "A", notes: "", phases: [phases[0]])
        }
        #expect(session1.phaseDrafts.map(\.title) == ["Bilan", "Jeu"] && session1.objective.isEmpty)
        #expect(!context.hasChanges)
        try store.setClock(nil, of: session1)
        try store.prepare(session1, objective: "", notes: "", phases: [phases[0]])
        #expect(session1.phaseDrafts.map(\.title) == ["Bilan"])
    }

    @Test func absentAndExemptStudentsDoNotPlay() throws {
        try store.setMark(AttendanceMark(status: .absent), for: students[2], in: session1)
        let (playing, exempt) = store.players(of: session1)
        #expect(playing.count == 8)
        #expect(exempt.map(\.id) == [students[1].id])
        #expect(store.players(of: session2).playing.count == 10)
    }

    @Test func teamsKeepWhatWasPlacedByHand() throws {
        var generator = SystemRandomNumberGenerator()
        let ids = store.players(of: session1).playing.map(\.id)
        var teams = [TeamDraft]().drawn(of: ids, teamCount: 3, using: &generator)
        #expect(teams.map(\.name) == ["Bleue", "Verte", "Violette"])
        #expect(teams.map(\.players.count) == [3, 3, 3])

        teams = teams.placing(ids[0], in: teams[2].id)
        try store.setTeams(teams, roles: [students[1].id: " Arbitre ", students[2].id: ""], of: session1)
        let saved = session1.teamDrafts(playing: Set(ids))
        #expect(saved.map(\.name) == ["Bleue", "Verte", "Violette"])
        #expect(Set(saved.flatMap(\.players).map(\.id)) == Set(ids))
        #expect(session1.roles == [students[1].id: "Arbitre"])

        let again = saved.drawn(of: ids, teamCount: 3, using: &generator)
        #expect(again[2].players.contains(TeamDraft.Player(id: ids[0], isPlacedByHand: true)))
        #expect(again.map(\.players.count) == [3, 3, 3])

        // Marked absent since.
        #expect(session1.teamDrafts(playing: Set(ids.dropFirst())).flatMap(\.players).count == 8)
    }

    @Test func failedTeamsLeaveTheOldOnes() throws {
        let team = TeamDraft(name: "Bleue", players: [.init(id: students[0].id)])
        try store.setTeams([team], roles: [:], of: session1)
        #expect(throws: SaveFailure.self) { try failingStore.setTeams([], roles: [:], of: session1) }
        #expect(session1.teamDrafts(playing: [students[0].id]).map(\.players.count) == [1])

        try store.setTeams([], roles: [:], of: session1)
        #expect(try context.fetchCount(FetchDescriptor<SessionTeam>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TeamMember>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Student>()) == 10)
    }

    @Test func theReportProposesAndChangesNothingInTheNextSession() throws {
        try store.setReport(
            SessionReport(outcome: .progressing, observations: " Bien ", followUp: " Le service ", isTidy: true),
            of: session1)

        #expect(session1.report == SessionReport(outcome: .progressing, observations: "Bien", followUp: "Le service", isTidy: true))
        #expect(store.followUp(for: session2)?.text == "Le service")
        #expect(store.followUp(for: session2)?.day == session1.day)
        #expect(store.followUp(for: session1) == nil)
        #expect(session2.notes.isEmpty && session2.objective.isEmpty && session2.phaseDrafts.isEmpty)
        #expect(!session1.isValidated)
    }

    /// The database gives its records in no set order.
    private func inOneOrder(_ content: BackupContent) -> BackupContent {
        func byID<Item: Identifiable>(_ items: [Item]) -> [Item] where Item.ID == UUID {
            items.sorted { $0.id.uuidString < $1.id.uuidString }
        }
        var content = content
        content.students = byID(content.students)
        content.sessions = byID(content.sessions)
        content.attendances = byID(content.attendances)
        content.members = byID(content.members)
        return content
    }

    @Test func aBackupHasTheTeamsAndTheReportWithoutTheTimer() throws {
        try store.setTeams(
            [TeamDraft(name: "Bleue", players: [.init(id: students[0].id, isPlacedByHand: true)])],
            roles: [students[1].id: "Arbitre"], of: session1)
        try store.setReport(SessionReport(outcome: .reached, followUp: "Le service"), of: session1)
        try store.start(session1, at: now)
        let service = BackupService(store: store)
        let saved = try service.content()

        try service.restore(saved)

        #expect(inOneOrder(try service.content()) == inOneOrder(saved))
        let session = try #require(try context.fetch(FetchDescriptor<ClassSession>()).first { !($0.teams ?? []).isEmpty })
        #expect(session.report.outcome == .reached && session.clock == nil)
        #expect(session.teams?.first?.members?.first?.student?.fullName == "Élève 0")
        #expect(Array(session.roles.values) == ["Arbitre"])
    }

    @Test func deletingAStudentsClassErasesTheTeams() throws {
        try store.setTeams([TeamDraft(name: "Bleue", players: [.init(id: students[0].id)])], roles: [:], of: session1)
        try store.delete(try #require(session1.sequence?.schoolClass))
        #expect(try context.fetchCount(FetchDescriptor<SessionTeam>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<TeamMember>()) == 0)
    }
}
