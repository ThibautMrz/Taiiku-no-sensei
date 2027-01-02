import Foundation
import Testing

@testable import SenseiCore

private func time(_ start: Int, _ duration: Int) -> LessonTime { LessonTime(start: start, duration: duration)! }
private let morning = time(8 * 60 + 30, 115)
private let afternoon = time(14 * 60, 115)

@Test func daysAreCountedWithoutHours() {
  let day = schoolDay("2026-12-31")
  #expect(day.adding(days: 1) == schoolDay("2027-01-01"))
  #expect(schoolDay("2027-03-28").adding(days: 1) == schoolDay("2027-03-29"))
  #expect(day.adding(days: -365) == schoolDay("2025-12-31"))
  #expect(schoolDay("2026-10-19").days(to: schoolDay("2026-11-02")) == 14)
  #expect(day.days(to: schoolDay("2026-12-30")) == -1)
}

@Test func theWeekStartsOnMonday() {
  #expect(schoolDay("2026-12-14").weekday == 1)
  #expect(schoolDay("2026-12-20").weekday == 7)
  #expect(schoolDay("2026-12-20").monday == schoolDay("2026-12-14"))
  #expect(schoolDay("2026-12-14").monday == schoolDay("2026-12-14"))
}

@Test func hoursStayInOneDay() {
  #expect(LessonTime(start: 0, duration: 1440) != nil)
  for (start, duration) in [(-1, 60), (1440, 1), (1400, 60), (600, 0), (600, -5), (480, .max), (.max, 1), (.min, .max)] {
    #expect(LessonTime(start: start, duration: duration) == nil)
  }
  #expect(time(480, 60).overlaps(time(510, 60)))
  #expect(!time(480, 60).overlaps(time(540, 60)))
}

@Test func slotsMeetOnlyInTheSameWeeks() {
  let slot = WeeklySlot(weekday: 1, time: time(480, 60))
  func meets(_ weekday: Int, _ cycle: WeekCycle, _ start: Int, of other: WeeklySlot = slot) -> Bool {
    let new = WeeklySlot(weekday: weekday, cycle: cycle, time: time(start, 60))
    return new.overlaps(other) && other.overlaps(new)
  }
  #expect(meets(1, .every, 480) && meets(1, .every, 510) && meets(1, .a, 480))
  #expect(!meets(1, .every, 540) && !meets(2, .every, 480))
  let weekA = WeeklySlot(weekday: 1, cycle: .a, time: time(480, 60))
  #expect(meets(1, .a, 480, of: weekA) && !meets(1, .b, 480, of: weekA))
}

@Test func hugeDurationsDoNotOverflow() {
  #expect(phaseMinutes(.max) == 1440 && phaseMinutes(-5) == 0 && phaseMinutes(90) == 90)
  #expect(durationGapText(phases: [.max, .max], lesson: time(480, 60)) != nil)
}

@Test func weeksAlternateFromTheLastFirstWeek() {
  // Given on a Thursday, and started again after the holidays.
  let letters = WeekLetters(firstWeeks: [schoolDay("2027-01-04"), schoolDay("2026-09-03")])
  #expect(letters.letter(of: schoolDay("2026-08-30")) == nil)
  #expect(letters.letter(of: schoolDay("2026-08-31")) == .a)
  #expect(letters.letter(of: schoolDay("2026-09-06")) == .a)
  #expect(letters.letter(of: schoolDay("2026-09-07")) == .b)
  #expect(letters.letter(of: schoolDay("2026-09-14")) == .a)
  #expect(letters.letter(of: schoolDay("2027-01-03")) == .b)
  #expect(letters.letter(of: schoolDay("2027-01-04")) == .a)
  #expect(WeekLetters(firstWeeks: []).letter(of: schoolDay("2026-09-07")) == nil)
}

@Test func lessonsSkipTheHolidaysAndFollowTheWeeks() {
  let slots = [
    WeeklySlot(weekday: 4, cycle: .b, time: morning, place: "Stade"),
    WeeklySlot(weekday: 1, time: afternoon, place: "Gymnase A"),
  ]
  let plan = lessonPlan(
    from: schoolDay("2026-10-05"), count: 5, slots: slots,
    letters: WeekLetters(firstWeeks: [schoolDay("2026-08-31")]),
    breaks: [schoolDay("2026-10-17")...schoolDay("2026-11-01")])
  let lessons = plan.lessons
  #expect(plan.skipped.map(\.text) == ["2026-10-19", "2026-10-22", "2026-10-26"])
  #expect(
    lessons.map(\.day.text) == ["2026-10-05", "2026-10-08", "2026-10-12", "2026-11-02", "2026-11-05"])
  #expect(lessons[1].place == "Stade" && lessons[1].time == morning)
}

@Test func twoLessonsOfOneDayAreInOrder() {
  let slots = [WeeklySlot(weekday: 1, time: afternoon), WeeklySlot(weekday: 1, time: morning)]
  let lessons = lessonPlan(
    from: schoolDay("2026-10-05"), count: 3, slots: slots, letters: WeekLetters(firstWeeks: []), breaks: []).lessons
  #expect(lessons.map(\.time) == [morning, afternoon, morning])
}

@Test func slotsThatNeverComeGiveNothing() {
  let letters = WeekLetters(firstWeeks: [])
  let slots = [WeeklySlot(weekday: 1, cycle: .b, time: morning)]
  #expect(lessonPlan(from: schoolDay("2026-10-05"), count: 3, slots: slots, letters: letters, breaks: []).lessons.isEmpty)
  #expect(lessonPlan(from: schoolDay("2026-10-05"), count: 3, slots: [], letters: letters, breaks: []).lessons.isEmpty)
  let weekly = [WeeklySlot(weekday: 1, time: morning)]
  #expect(lessonPlan(from: schoolDay("2026-10-05"), count: -1, slots: weekly, letters: letters, breaks: []).lessons.isEmpty)
}

/// Both ends of a break are without lessons, and a day after the last one is not told.
@Test func aBreakTakesItsFirstAndLastDays() {
  func plan(_ first: String, _ last: String, count: Int = 2) -> LessonPlan {
    lessonPlan(
      from: schoolDay("2027-01-04"), count: count, slots: [WeeklySlot(weekday: 1, time: morning)],
      letters: WeekLetters(firstWeeks: []), breaks: [schoolDay(first)...schoolDay(last)])
  }
  #expect(plan("2027-01-11", "2027-01-15").lessons.map(\.day.text) == ["2027-01-04", "2027-01-18"])
  #expect(plan("2027-01-05", "2027-01-11").skipped.map(\.text) == ["2027-01-11"])
  #expect(plan("2027-01-05", "2027-01-10").skipped.isEmpty)
  #expect(plan("2027-01-18", "2027-01-18").skipped.isEmpty)
}

@Test func aNewLessonLasts110MinutesToTheMinute() {
  #expect(lessonTimeText(.newLesson(at: 9 * 60 + 15)) == "9 h 15 – 11 h 05")
  #expect(lessonTimeText(.newLesson(at: 8 * 60)) == "8 h – 9 h 50")
  #expect(LessonTime.newLesson(at: 1330)?.end == 1440 && LessonTime.newLesson(at: 1331) == nil)
  let short = WeeklySlot(weekday: 2, cycle: .b, time: time(480, 55), place: "Stade")
  #expect(short.forNewLessons == WeeklySlot(weekday: 2, cycle: .b, time: time(480, 110), place: "Stade"))
  // 22 h 10 ends at midnight, and 22 h 30 would go past it.
  #expect(WeeklySlot(weekday: 2, time: time(1330, 55)).forNewLessons?.time == time(1330, 110))
  #expect(WeeklySlot(weekday: 2, time: time(1350, 55)).forNewLessons == nil)
}

private let owner = UUID(), pupil = UUID()

private func entry(
  _ day: String = "2026-12-14", _ time: LessonTime? = morning, place: String = "", owner: UUID = UUID(),
  students: Set<UUID> = [], cancelled: Bool = false
) -> TimetableEntry {
  TimetableEntry(
    id: UUID(), day: schoolDay(day), time: time, place: place, ownerID: owner, studentIDs: students,
    isCancelled: cancelled)
}

@Test func theMostPreciseConflictIsTold() {
  let lesson = entry(place: "Gymnase A", owner: owner, students: [pupil])
  let sameClass = entry(owner: owner)
  let sharedStudent = entry(place: "Gymnase A", students: [pupil])
  let samePlace = entry(place: "gymnase a")
  let elsewhere = entry(place: "Stade")
  #expect(
    conflicts(of: lesson, with: [lesson, sameClass, sharedStudent, samePlace, elsewhere]) == [
      .students(with: sameClass.id), .students(with: sharedStudent.id), .place(with: samePlace.id),
      .teacher(with: elsewhere.id),
    ])
}

@Test func whatIsNotAtTheSameTimeIsNoConflict() {
  let lesson = entry(owner: owner)
  let others = [
    entry("2026-12-15", owner: owner), entry("2026-12-14", afternoon, owner: owner), entry("2026-12-14", nil, owner: owner),
    entry(owner: owner, cancelled: true),
  ]
  #expect(conflicts(of: lesson, with: others).isEmpty)
  #expect(conflicts(of: entry("2026-12-14", nil, owner: owner), with: [lesson]).isEmpty)
  #expect(conflicts(of: entry(owner: owner, cancelled: true), with: [lesson]).isEmpty)
  // Neither place is known.
  let unknown = entry()
  #expect(conflicts(of: entry(), with: [unknown]) == [.teacher(with: unknown.id)])
}

@Test func hoursAreWrittenInFrench() {
  #expect(lessonTimeText(afternoon) == "14 h – 15 h 55")
  #expect(lessonTimeText(time(485, 60)) == "8 h 05 – 9 h 05")
  #expect(lessonTimeText(nil) == "Horaire à préciser")
  #expect(durationText(45) == "45 min")
  #expect(durationText(115) == "1 h 55")
}

@Test func theGapWithTheLessonIsTold() {
  #expect(durationGapText(phases: [15, 20, 25, 40, 15], lesson: afternoon) == nil)
  #expect(durationGapText(phases: [60, 60], lesson: afternoon) == "5 min de trop")
  #expect(durationGapText(phases: [15, 20], lesson: afternoon) == "1 h 20 libres")
  #expect(durationGapText(phases: [], lesson: afternoon) == nil)
  #expect(durationGapText(phases: [15], lesson: nil) == nil)
}
