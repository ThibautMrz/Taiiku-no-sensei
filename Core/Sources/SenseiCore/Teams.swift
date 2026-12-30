import Foundation

/// The sizes of `teamCount` teams for so many players, that differ by one at most: 28
/// in 8 teams make four of 4 and four of 3. Never an empty team.
public func teamSizes(players: Int, teamCount: Int) -> [Int] {
    let count = min(teamCount, players)
    guard count > 0 else { return [] }
    return (0..<count).map { players / count + ($0 < players % count ? 1 : 0) }
}

/// Fills the teams with players drawn at random. `kept` holds the players placed by
/// hand, one list per team: they stay where they are, and the others even out the teams.
/// Someone kept who does not play today is left out.
public func drawTeams<Player: Hashable>(
    of players: [Player], teamCount: Int, keeping kept: [[Player]] = [],
    using generator: inout some RandomNumberGenerator
) -> [[Player]] {
    let count = teamSizes(players: players.count, teamCount: teamCount).count
    guard count > 0 else { return [] }
    let playing = Set(players)
    var placed = Set<Player>()
    var teams = (0..<count).map { index in
        (index < kept.count ? kept[index] : []).filter { playing.contains($0) && placed.insert($0).inserted }
    }
    for player in players.filter({ !placed.contains($0) }).shuffled(using: &generator) {
        let smallest = teams.indices.min { (teams[$0].count, $0) < (teams[$1].count, $1) } ?? 0
        teams[smallest].append(player)
    }
    return teams
}

/// "4 équipes de 4 et 4 équipes de 3"
public func teamSizesText(_ sizes: [Int]) -> String {
    let counts = Dictionary(grouping: sizes, by: { $0 }).mapValues(\.count)
    return counts.keys.sorted(by: >).map { size in
        let count = counts[size] ?? 0
        return "\(count) \(count > 1 ? "équipes" : "équipe") de \(size)"
    }.joined(separator: " et ")
}
