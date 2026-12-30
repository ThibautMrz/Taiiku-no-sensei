import Foundation
import Testing

@testable import SenseiCore

private func need(_ quantity: Int, _ start: Int?, _ duration: Int = 60, day: String = "2026-12-14") -> EquipmentNeed {
  EquipmentNeed(
    sessionID: UUID(), day: schoolDay(day), time: start.flatMap { LessonTime(start: $0, duration: duration) },
    quantity: quantity)
}

@Test func onlySessionsAtTheSameTimeUseTheEquipment() {
  let lesson = need(6, 480, 120)
  let others = [
    lesson, need(4, 480), need(5, 600), need(7, 480, day: "2026-12-15"), need(8, nil), need(9, 420, 60),
  ]
  #expect(availableQuantity(for: lesson, owned: 12, others: others) == 8)
}

/// Two short lessons one after the other use the same balls.
@Test func lessonsOneAfterTheOtherShareTheEquipment() {
  let lesson = need(6, 480, 120)
  #expect(availableQuantity(for: lesson, owned: 12, others: [need(5, 480), need(5, 540)]) == 7)
  #expect(availableQuantity(for: lesson, owned: 12, others: [need(5, 480), need(5, 510)]) == 2)
  #expect(availableQuantity(for: lesson, owned: 3, others: [need(5, 480)]) == 0)
}

@Test func withoutHoursAllIsAvailable() {
  #expect(availableQuantity(for: need(6, nil), owned: 12, others: [need(5, 480)]) == 12)
}

@Test func theChecklistIsCounted() {
  #expect(checklistText(ready: 2, count: 4) == "2 sur 4")
  #expect(checklistText(ready: 0, count: 0) == nil)
}

@Test func hugeQuantitiesDoNotOverflow() throws {
  let time = try #require(LessonTime(start: 480, duration: 60))
  func need(_ quantity: Int) -> EquipmentNeed {
    EquipmentNeed(sessionID: UUID(), day: schoolDay("2026-12-14"), time: time, quantity: quantity)
  }
  #expect(availableQuantity(for: need(0), owned: 10, others: [need(.max), need(.max)]) == 0)
  #expect(equipmentQuantity(-1) == 0 && equipmentQuantity(12) == 12)
}
