import SenseiCore
import SwiftData
import SwiftUI

/// The teams of a session. Nothing is saved before "Utiliser".
struct TeamsView: View {
    private let session: ClassSession

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var teams: [TeamDraft] = []
    @State private var roles: [UUID: String] = [:]
    @State private var count = 4
    @State private var playing: [Student] = []
    @State private var exempt: [Student] = []
    @State private var isLoaded = false
    @State private var saveFailed = false

    private static let roleChoices = ["Arbitre", "Observateur", "Chronométreur", "Aide au matériel"]

    init(session: ClassSession) { self.session = session }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Participants", value: "\(playing.count)")
                        .accessibilityIdentifier("team-players")
                    Stepper("Nombre d’équipes : \(count)", value: $count, in: 1...max(playing.count, 1))
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("team-count")
                    Button {
                        draw()
                    } label: {
                        Label(teams.isEmpty ? "Former les équipes" : "Mélanger", systemImage: "shuffle")
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .disabled(playing.isEmpty)
                    .accessibilityIdentifier("draw-teams")
                } footer: {
                    let sizes = teams.isEmpty ? teamSizes(players: playing.count, teamCount: count) : teams.map(\.players.count)
                    Text(teamSizesText(sizes))
                        .foregroundStyle(Theme.quietText.color)
                        .accessibilityIdentifier("team-sizes")
                }
                ForEach($teams) { $team in
                    Section {
                        ForEach(team.players) { player in row(player, in: team) }
                    } header: {
                        TextField("Nom de l’équipe", text: $team.name)
                            .textCase(nil)
                            .font(.headline)
                            .foregroundStyle(Color.primary)
                            .frame(minHeight: 44)
                    }
                }
                let alone = unplaced
                if !teams.isEmpty && !alone.isEmpty {
                    Section {
                        ForEach(alone, id: \.id) { row(TeamDraft.Player(id: $0.id), in: nil) }
                    } header: {
                        SectionTitle("Sans équipe")
                    }
                }
                if !exempt.isEmpty {
                    Section {
                        ForEach(exempt, id: \.id) { role($0) }
                    } header: {
                        SectionTitle("Dispensés du jour")
                    }
                }
            }
            .navigationTitle("Équipes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                SheetButtons(
                    save: "Utiliser", isDisabled: false, id: "save-teams", cancel: { dismiss() }, action: save)
            }
        }
        .onAppear(perform: load)
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private var unplaced: [Student] {
        let placed = Set(teams.flatMap(\.players).map(\.id))
        return playing.filter { !placed.contains($0.id) }
    }

    private func name(_ id: UUID) -> String { playing.first { $0.id == id }?.fullName ?? "" }

    private func row(_ player: TeamDraft.Player, in team: TeamDraft?) -> some View {
        Menu {
            ForEach(teams.filter { $0.id != team?.id }) { other in
                Button("Mettre dans \(other.name)") { teams = teams.placing(player.id, in: other.id) }
            }
        } label: {
            HStack {
                Text(name(player.id)).foregroundStyle(Color.primary)
                Spacer()
                if player.isPlacedByHand {
                    Image(systemName: "pin.fill")
                        .foregroundStyle(Theme.quietText.color)
                        .accessibilityLabel("placé à la main")
                }
                Image(systemName: "arrow.left.arrow.right").accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityHint("Changer d’équipe")
        .accessibilityIdentifier("player-\(name(player.id))")
    }

    private func role(_ student: Student) -> some View {
        Picker(student.fullName, selection: Binding(get: { roles[student.id] ?? "" }, set: { roles[student.id] = $0 })) {
            Text("Aucun rôle").tag("")
            ForEach(Self.roleChoices, id: \.self) { Text($0).tag($0) }
        }
        .frame(minHeight: 44)
        .accessibilityIdentifier("role-\(student.fullName)")
    }

    // MARK: Changes

    private func load() {
        guard !isLoaded, !session.isGone else { return }
        isLoaded = true
        (playing, exempt) = SenseiStore(context: context).players(of: session)
        teams = session.teamDrafts(playing: Set(playing.map(\.id)))
        roles = session.roles
        if !teams.isEmpty { count = teams.count }
        count = min(count, max(playing.count, 1))
    }

    private func draw() {
        var generator = SystemRandomNumberGenerator()
        teams = teams.drawn(of: playing.map(\.id), teamCount: count, using: &generator)
    }

    private func save() {
        // A role is only for those who do not play today.
        let exemptIDs = Set(exempt.map(\.id))
        let saved = attempt($saveFailed) {
            try SenseiStore(context: context).setTeams(
                teams, roles: roles.filter { exemptIDs.contains($0.key) }, of: session)
        }
        if saved { dismiss() }
    }
}
