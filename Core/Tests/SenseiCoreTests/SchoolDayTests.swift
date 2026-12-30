import Foundation
import Testing

@testable import SenseiCore

private func calendar(_ zone: String) throws -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = try #require(TimeZone(identifier: zone))
  return calendar
}

@Test func aDayIsReadFromItsNumberAndItsText() {
  #expect(SchoolDay(number: 20_261_215)?.text == "2026-12-15")
  #expect(SchoolDay(text: "2028-02-29")?.number == 20_280_229)
  for number in [0, 20_260_230, 20_261_301, 20_260_100, 20_270_229, -20_261_215] {
    #expect(SchoolDay(number: number) == nil, "\(number)")
  }
  for text in ["", "20261215", "2026-12-5", "2026-02-30", "15/12/2026", "2026-12-15T00:00:00Z"] {
    #expect(SchoolDay(text: text) == nil, "\(text)")
  }
}

@Test func daysAreInOrder() {
  #expect(schoolDay("2026-12-31") < schoolDay("2027-01-01"))
  #expect(schoolDay("2026-09-30") < schoolDay("2026-10-01"))
}

/// The day stays the same wherever the device is: that is why it is stored so.
@Test(arguments: ["Europe/Paris", "America/New_York", "Pacific/Auckland", "Pacific/Kiritimati", "Indian/Reunion"])
func theDayIsTheSameInEveryTimeZone(_ zone: String) throws {
  let there = try calendar(zone)
  for text in ["2026-12-15", "2027-03-28", "2026-10-25", "2026-01-01"] {
    let start = schoolDay(text).start(in: there)
    #expect(there.startOfDay(for: start) == start)
    #expect(SchoolDay(start, calendar: there) == schoolDay(text))
    #expect(SchoolDay(start + 86_000 - 3600, calendar: there) == schoolDay(text))
  }
}

/// In Beirut the clocks go forward at midnight: the day starts at one.
@Test func aDayWithoutMidnightHasAStart() throws {
  let beirut = try calendar("Asia/Beirut")
  let start = schoolDay("2026-03-29").start(in: beirut)
  #expect(SchoolDay(start, calendar: beirut) == schoolDay("2026-03-29"))
}

@Test func theCalendarOfTheDeviceDoesNotChangeTheDay() {
  var buddhist = Calendar(identifier: .buddhist)
  buddhist.timeZone = paris.timeZone
  #expect(SchoolDay(day("2026-12-15"), calendar: buddhist) == schoolDay("2026-12-15"))
  #expect(schoolDay("2026-12-15").start(in: buddhist) == day("2026-12-15"))
}

@Test func aStoredMidnightGivesItsDay() throws {
  let stored = day("2026-12-15")
  for zone in ["Europe/Paris", "America/New_York", "Asia/Tokyo"] {
    #expect(SchoolDay(storedMidnight: stored, calendar: try calendar(zone)) == schoolDay("2026-12-15"))
  }
  // A teacher of La Réunion, on a device that stayed there.
  let reunion = try calendar("Indian/Reunion")
  #expect(
    SchoolDay(storedMidnight: schoolDay("2026-12-15").start(in: reunion), calendar: reunion)
      == schoolDay("2026-12-15"))
  // No midnight at all: the day it is here.
  #expect(SchoolDay(storedMidnight: stored + 60, calendar: paris) == schoolDay("2026-12-15"))
}
