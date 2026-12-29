import Foundation
import Testing

@testable import SenseiCore

@Test func weeklyDatesSurviveClockChange() {
  // Heure d'été le 28 mars 2027
  #expect(weeklyDates(from: day("2027-03-22"), count: 3, calendar: paris)
          == [day("2027-03-22"), day("2027-03-29"), day("2027-04-05")])
}

@Test func weeklyDatesWithoutCountAreEmpty() {
  #expect(weeklyDates(from: day("2027-03-22"), count: 0, calendar: paris) == [])
  #expect(weeklyDates(from: day("2027-03-22"), count: -2, calendar: paris) == [])
}

@Test func picksTodayThenLatestPastThenFirst() {
  let d = [day("2026-12-01"), day("2026-12-08"), day("2026-12-15")]
  #expect(defaultSessionIndex(dates: d, today: day("2026-12-08"), calendar: paris) == 1)
  #expect(defaultSessionIndex(dates: d, today: day("2026-12-10"), calendar: paris) == 1)
  #expect(defaultSessionIndex(dates: d, today: day("2026-11-01"), calendar: paris) == 0)
  #expect(defaultSessionIndex(dates: [], today: day("2026-12-08"), calendar: paris) == nil)
}

@Test func defaultSessionIgnoresOrder() {
  let d = [day("2026-12-15"), day("2026-12-01"), day("2026-12-08")]
  #expect(defaultSessionIndex(dates: d, today: day("2026-12-10"), calendar: paris) == 2)
  #expect(defaultSessionIndex(dates: d, today: day("2026-11-01"), calendar: paris) == 1)
}

@Test func currentSequenceUsesSameOrder() {
  // Deliberately unsorted
  let ranges = [
    DayRange(start: day("2027-03-01"), end: day("2027-03-31"))!,
    DayRange(start: day("2026-11-01"), end: day("2026-11-30"))!,
    DayRange(start: day("2027-01-05"), end: day("2027-02-05"))!,
    DayRange(start: day("2026-09-01"), end: day("2026-10-15"))!,
  ]
  // Contains today, bounds included
  #expect(currentSequenceIndex(ranges, today: day("2027-01-05"), calendar: paris) == 2)
  #expect(currentSequenceIndex(ranges, today: paris.date(byAdding: .hour, value: 18, to: day("2027-02-05"))!,
                               calendar: paris) == 2)
  // Otherwise the last finished
  #expect(currentSequenceIndex(ranges, today: day("2026-12-10"), calendar: paris) == 1)
  // Otherwise the first upcoming
  #expect(currentSequenceIndex(ranges, today: day("2026-08-01"), calendar: paris) == 3)
  #expect(currentSequenceIndex([], today: day("2026-12-10"), calendar: paris) == nil)
}

@Test func overlapCountsSharedDay() {
  let a = DayRange(start: day("2026-12-01"), end: day("2026-12-15"))!
  #expect(firstOverlap(of: .init(start: day("2026-12-15"), end: day("2027-01-20"))!, in: [a], calendar: paris) == 0)
  #expect(firstOverlap(of: .init(start: day("2026-12-16"), end: day("2027-01-20"))!, in: [a], calendar: paris) == nil)
}

@Test func schoolYearChangesOnTheFirstOfAugust() {
  #expect(defaultSchoolYear(on: day("2026-07-31"), calendar: paris) == "2025-2026")
  #expect(defaultSchoolYear(on: day("2026-08-01"), calendar: paris) == "2026-2027")
  #expect(defaultSchoolYear(on: day("2026-12-28"), calendar: paris) == "2026-2027")
  #expect(defaultSchoolYear(on: day("2027-01-01"), calendar: paris) == "2026-2027")
}

@Test func schoolYearOfADayIsTheSameWithAnyCalendar() {
  var buddhist = Calendar(identifier: .buddhist)
  buddhist.timeZone = paris.timeZone
  for calendar in [paris, buddhist] {
    #expect(schoolYear(of: day("2026-07-31"), calendar: calendar) == "2025-2026")
    #expect(schoolYear(of: day("2026-08-01"), calendar: calendar) == "2026-2027")
  }
}

struct DayRangeCoveringTests {
    @Test func rangeGoesFromTheFirstToTheLastDay() {
        let dates = [day("2026-09-14").addingTimeInterval(16 * 3600), day("2026-09-07").addingTimeInterval(9 * 3600), day("2026-09-21")]
        #expect(
            dayRange(covering: dates, calendar: paris)
                == DayRange(start: day("2026-09-07"), end: day("2026-09-21")))
    }

    @Test func noDateMakesNoRange() {
        #expect(dayRange(covering: [], calendar: paris) == nil)
    }
}

struct WholeDaysTests {
    @Test func hoursDoNotMatter() {
        let morning = day("2026-12-28").addingTimeInterval(8 * 3600)
        let evening = day("2026-12-28").addingTimeInterval(20 * 3600)
        let oneDay = DayRange(start: day("2026-12-28"), end: day("2026-12-28"))
        #expect(oneDay != nil)
        // The same day, even with the end earlier in the day.
        #expect(wholeDays(from: evening, to: morning, calendar: paris) == oneDay)
    }

    @Test func anEndBeforeTheStartIsRefused() {
        #expect(wholeDays(from: day("2026-12-28"), to: day("2026-12-27"), calendar: paris) == nil)
    }

    @Test func twoWeeksAreProposedAcrossTheClockChange() {
        // The clocks change on 28 March 2027.
        let range = proposedExemption(
            from: day("2027-03-20").addingTimeInterval(10 * 3600), calendar: paris)
        #expect(range == DayRange(start: day("2027-03-20"), end: day("2027-04-03")))
        #expect(range != nil)
    }
}
