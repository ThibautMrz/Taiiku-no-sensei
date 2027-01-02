import Foundation
import Testing

@testable import SenseiCore

@Suite struct RemindersTests {
  private let id = UUID()

  private func lesson(
    _ day: String = "2027-01-18", at start: Int? = 480, gaps: [PreparationGap] = [.objective],
    needsValidation: Bool = true, isCancelled: Bool = false
  ) -> ReminderLesson {
    ReminderLesson(
      id: id, day: schoolDay(day), time: start.flatMap { .newLesson(at: $0) }, title: "2de 2 · Volley-ball", gaps: gaps,
      needsValidation: needsValidation, isCancelled: isCancelled)
  }

  private func moments(
    _ lessons: [ReminderLesson], _ kinds: Set<Reminder.Kind> = Set(Reminder.Kind.allCases),
    breaks: [ClosedRange<SchoolDay>] = []
  ) -> [String] {
    reminders(for: lessons, kinds: kinds, breaks: breaks).map { "\($0.kind.rawValue) \($0.day.text) \(hourText($0.minute))" }
  }

  @Test func oneComesTheEveningBeforeAndOneAtTheEnd() {
    #expect(moments([lesson()]) == ["preparation 2027-01-17 18 h", "attendance 2027-01-18 9 h 50"])
    #expect(moments([lesson(at: 555)], [.attendance]) == ["attendance 2027-01-18 11 h 05"])
    #expect(moments([lesson(at: nil)], [.attendance]) == ["attendance 2027-01-18 18 h"])
    #expect(moments([lesson()], []).isEmpty)
  }

  @Test func aSessionCompleteValidatedOrCancelledHasNone() {
    #expect(moments([lesson(gaps: [], needsValidation: false)]).isEmpty)
    #expect(moments([lesson(isCancelled: true)]).isEmpty)
  }

  /// Nothing comes during the holidays, and the first day after them has its own in the morning.
  @Test func theHolidaysAreQuiet() {
    let holidays = schoolDay("2027-01-04")...schoolDay("2027-01-17")
    #expect(moments([lesson("2027-01-04"), lesson("2027-01-17")], breaks: [holidays]).isEmpty)
    #expect(moments([lesson()], [.preparation], breaks: [holidays]) == ["preparation 2027-01-18 7 h"])
    #expect(moments([lesson(at: 420)], [.preparation], breaks: [holidays]).isEmpty)
    #expect(moments([lesson("2027-01-03")], [.attendance], breaks: [holidays]) == ["attendance 2027-01-03 9 h 50"])
  }

  /// So that the old one is taken away.
  @Test func aSessionThatMovesHasAnotherReminder() {
    let old = reminders(for: [lesson()], kinds: [.attendance], breaks: []).map(\.id)
    #expect(old != reminders(for: [lesson(at: 555)], kinds: [.attendance], breaks: []).map(\.id))
    #expect(old == reminders(for: [lesson(gaps: [])], kinds: [.attendance], breaks: []).map(\.id))
  }

  @Test func whatIsMissingIsTold() {
    #expect(preparationGaps(objective: " \n", phaseCount: 0, time: nil, place: "") == PreparationGap.allCases)
    #expect(preparationGaps(objective: "Servir", phaseCount: 2, time: .newLesson(at: 480), place: "Stade").isEmpty)
    #expect(preparationGapText([.objective, .place]) == "Il manque : objectif, lieu.")
    #expect(preparationGapText([]) == nil)
    let body = reminders(for: [lesson()], kinds: [.preparation], breaks: []).first?.body
    #expect(body == "2de 2 · Volley-ball. Il manque : objectif.")
  }

  @Test func onlyWhatIsToComeIsKept() throws {
    let reminder = try #require(reminders(for: [lesson()], kinds: [.attendance], breaks: []).first)
    #expect(reminder.isAfter(schoolDay("2027-01-18"), minute: 589))
    #expect(!reminder.isAfter(schoolDay("2027-01-18"), minute: 590))
    #expect(!reminder.isAfter(schoolDay("2027-01-19"), minute: 0))
  }
}
