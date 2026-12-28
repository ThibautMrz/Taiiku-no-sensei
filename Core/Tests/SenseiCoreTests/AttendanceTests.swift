import Foundation
import Testing
import SenseiCore

@Test func absentNeverKeepsForgottenKit() {
  #expect(AttendanceMark(forgotKit: true).withStatus(.absent) == AttendanceMark(status: .absent))
  #expect(AttendanceMark(status: .absent, forgotKit: true).forgotKit == false)
  #expect(AttendanceMark(status: .absent).togglingKit().forgotKit == false)
}
@Test func exemptCanForgetKit() {
  #expect(AttendanceMark(status: .exempt).togglingKit().forgotKit)
}
@Test func exemptionIncludesBothBounds() {
  let e = [DayRange(start: day("2026-12-01"), end: day("2026-12-15"))!]
  #expect(defaultMark(on: day("2026-12-01"), exemptions: e, calendar: paris).status == .exempt)
  #expect(defaultMark(on: day("2026-12-15"), exemptions: e, calendar: paris).status == .exempt)
  #expect(defaultMark(on: day("2026-12-16"), exemptions: e, calendar: paris).status == .present)
}
@Test func totalsIgnoreUnvalidatedSessions() {
  let absent = AttendanceMark(status: .absent)
  let t = AttendanceTotals([.init(mark: absent, isValidated: true), .init(mark: absent, isValidated: false),
                            .init(mark: .init(forgotKit: true), isValidated: true)])
  #expect(t.absences == 1 && t.forgottenKits == 1 && t.exemptions == 0)
}

@Test func decodingAbsentMarkDropsForgottenKit() throws {
  let json = Data(#"{"status":"absent","forgotKit":true}"#.utf8)
  let mark = try JSONDecoder().decode(AttendanceMark.self, from: json)
  #expect(mark == AttendanceMark(status: .absent))
}
@Test func markSurvivesEncodingRoundTrip() throws {
  let mark = AttendanceMark(status: .exempt, forgotKit: true)
  let data = try JSONEncoder().encode(mark)
  #expect(try JSONDecoder().decode(AttendanceMark.self, from: data) == mark)
}
@Test func dayRangeRejectsEndBeforeStart() {
  #expect(DayRange(start: day("2026-12-02"), end: day("2026-12-01")) == nil)
  #expect(DayRange(start: day("2026-12-01"), end: day("2026-12-01")) != nil)
}
@Test func decodingReversedDayRangeFails() throws {
  let start = day("2026-12-02").timeIntervalSinceReferenceDate
  let end = day("2026-12-01").timeIntervalSinceReferenceDate
  let json = Data(#"{"start":\#(start),"end":\#(end)}"#.utf8)
  #expect(throws: DecodingError.self) { try JSONDecoder().decode(DayRange.self, from: json) }
}
@Test func dayRangeSurvivesEncodingRoundTrip() throws {
  let range = DayRange(start: day("2026-12-01"), end: day("2026-12-15"))!
  let data = try JSONEncoder().encode(range)
  #expect(try JSONDecoder().decode(DayRange.self, from: data) == range)
}
@Test func dayRangeComparesDaysNotInstants() {
  // Bounds carry a time of day; the whole first and last days are still included.
  let noon: TimeInterval = 12 * 3600
  let range = DayRange(start: day("2026-12-01") + noon, end: day("2026-12-15") + noon)!
  #expect(range.contains(day("2026-12-01"), calendar: paris))
  #expect(range.contains(day("2026-12-15") + noon + 3600, calendar: paris))
  #expect(!range.contains(day("2026-11-30"), calendar: paris))
  #expect(!range.contains(day("2026-12-16"), calendar: paris))
}
@Test func totalsCountExemptionsAndForgottenKits() {
  let t = AttendanceTotals([.init(mark: .init(status: .exempt, forgotKit: true), isValidated: true),
                            .init(mark: .init(status: .exempt), isValidated: false)])
  #expect(t == AttendanceTotals([.init(mark: .init(status: .exempt, forgotKit: true), isValidated: true)]))
  #expect(t.absences == 0 && t.forgottenKits == 1 && t.exemptions == 1)
}
