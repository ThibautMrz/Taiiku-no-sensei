import Foundation
import Testing

@testable import SenseiCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)

/// Gives the same draws each time.
private struct FixedGenerator: RandomNumberGenerator {
  var state: UInt64 = 7
  mutating func next() -> UInt64 {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return state
  }
}

@Test func theClockLeavesThePausesOut() {
  var clock = FieldClock(startedAt: start)
  #expect(clock.remaining(ofMinutes: 25, at: start + 240) == 21 * 60)
  clock.pause(at: start + 240)
  clock.pause(at: start + 300)
  #expect(clock.isPaused && clock.elapsed(at: start + 9000) == 240)
  clock.resume(at: start + 340)
  clock.resume(at: start + 400)
  #expect(!clock.isPaused && clock.elapsed(at: start + 400) == 300)
  clock.go(to: 1, at: start + 500)
  #expect(clock == FieldClock(phase: 1, startedAt: start + 500))
}

@Test func aHugeDurationDoesNotOverflow() {
  #expect(FieldClock(startedAt: start).remaining(ofMinutes: .max, at: start) == 86_400)
}

@Test func theClockIsTheSameAfterARelaunch() throws {
  var clock = FieldClock(phase: 2, startedAt: start)
  clock.pause(at: start + 60)
  let read = try JSONDecoder().decode(FieldClock.self, from: JSONEncoder().encode(clock))
  #expect(read == clock)
  #expect(read.elapsed(at: start + 100_000) == 60)
}

@Test func aClockSetBackNeverCountsBelowZero() {
  #expect(FieldClock(startedAt: start).elapsed(at: start - 60) == 0)
}

@Test func timeIsReadAsOnAStopwatch() {
  #expect([1260, 3900, 59.2, 0, -0.5, -12].map(clockText) == ["21:00", "1:05:00", "1:00", "0:00", "0:00", "+0:12"])
}

@Test func teamsDifferByOneAtMost() {
  #expect(teamSizes(players: 28, teamCount: 8) == [4, 4, 4, 4, 3, 3, 3, 3])
  #expect(teamSizes(players: 3, teamCount: 8) == [1, 1, 1])
  #expect(teamSizes(players: 0, teamCount: 8).isEmpty)
  #expect(teamSizes(players: 5, teamCount: 0).isEmpty)
  #expect(teamSizesText([4, 4, 3]) == "2 équipes de 4 et 1 équipe de 3")
}

@Test func everyPlayerIsInOneTeam() {
  var generator = FixedGenerator()
  let teams = drawTeams(of: Array(1...28), teamCount: 8, using: &generator)
  #expect(teams.map(\.count).sorted() == [3, 3, 3, 3, 4, 4, 4, 4])
  #expect(teams.flatMap { $0 }.sorted() == Array(1...28))
}

@Test func thePlayersPlacedByHandStay() {
  var generator = FixedGenerator()
  let teams = drawTeams(of: Array(1...9), teamCount: 3, keeping: [[1, 2], [3, 99, 1]], using: &generator)
  #expect(teams[0].prefix(2) == [1, 2])
  #expect(teams[1].first == 3)
  #expect(teams.map(\.count) == [3, 3, 3])
  #expect(teams.flatMap { $0 }.sorted() == Array(1...9))
}
