import Foundation
import Testing

@testable import SenseiCore

@Test func theWeekEndsOnFridayUnlessTheWeekendIsUsed() {
  let day = schoolDay("2027-01-27")
  #expect(planningWeek(of: day, used: []).map(\.shortWeekdayTitle) == ["Lun 25", "Mar 26", "Mer 27", "Jeu 28", "Ven 29"])
  #expect(planningWeek(of: day, used: [schoolDay("2027-01-30")]).last?.weekdayTitle == "Samedi 30")
  #expect(planningWeek(of: day, used: [schoolDay("2027-02-06")]).count == 5)
}

@Test func periodsAreShort() {
  func title(_ start: String, _ end: String) -> String { periodTitle(from: schoolDay(start), to: schoolDay(end)) }
  #expect(title("2027-01-25", "2027-01-29") == "25 – 29 janvier 2027")
  #expect(title("2026-11-30", "2026-12-04") == "30 novembre – 4 décembre 2026")
  #expect(title("2026-12-28", "2027-01-01") == "28 décembre 2026 – 1er janvier 2027")
}

@Test func aMonthHasWholeWeeks() {
  let weeks = planningMonth(of: schoolDay("2027-01-15"))
  #expect(weeks.count == 5)
  #expect(weeks.allSatisfy { $0.count == 7 })
  #expect(weeks.first?.first == schoolDay("2026-12-28"))
  #expect(weeks.last?.last == schoolDay("2027-01-31"))
  // February 2027 starts on a Monday and has four weeks.
  #expect(planningMonth(of: schoolDay("2027-02-28")).count == 4)
}

@Test func monthsGoPastTheYear() {
  #expect(schoolDay("2026-12-31").adding(months: 1) == schoolDay("2027-01-01"))
  #expect(schoolDay("2027-01-31").adding(months: -1) == schoolDay("2026-12-01"))
  #expect(schoolDay("2027-01-31").adding(months: 1) == schoolDay("2027-02-01"))
  #expect(schoolDay("2026-08-31").monthTitle == "Août 2026")
}

@Test func aSlotIsReadInOneLine() throws {
  let time = try #require(LessonTime(start: 840, duration: 115))
  #expect(slotText(WeeklySlot(weekday: 1, cycle: .a, time: time)) == "Lundi, 14 h – 15 h 55, semaine A")
  #expect(slotText(WeeklySlot(weekday: 5, time: time)) == "Vendredi, 14 h – 15 h 55")
}
