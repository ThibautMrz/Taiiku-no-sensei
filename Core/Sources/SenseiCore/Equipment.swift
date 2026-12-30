import Foundation

/// What a session needs of one item, with its hours.
public struct EquipmentNeed: Equatable, Sendable {
    public let sessionID: UUID
    public let day: SchoolDay
    /// Nil until the hours are known: such a session holds nothing back from the others.
    public let time: LessonTime?
    public let quantity: Int

    public init(sessionID: UUID, day: SchoolDay, time: LessonTime?, quantity: Int) {
        self.sessionID = sessionID
        self.day = day
        self.time = time
        self.quantity = quantity
    }
}

/// A quantity that can be kept: bounded, so that the sums stay small.
public func equipmentQuantity(_ quantity: Int) -> Int {
    min(max(quantity, 0), 100_000)
}

/// How many of the `owned` are left for `need`, at the moment of its hours when the other
/// sessions use the most of them. Never below zero. The need itself is not counted.
public func availableQuantity(for need: EquipmentNeed, owned: Int, others: [EquipmentNeed]) -> Int {
    guard let time = need.time else { return max(owned, 0) }
    let atTheSameTime = others.filter { other in
        other.sessionID != need.sessionID && other.day == need.day && (other.time?.overlaps(time) ?? false)
    }
    // The use only grows when a session starts.
    let moments = [time.start] + atTheSameTime.compactMap { $0.time?.start }.filter { $0 > time.start }
    let used = moments.map { moment in
        atTheSameTime.filter { other in
            other.time.map { $0.start <= moment && moment < $0.end } ?? false
        }.reduce(0) { $0 + equipmentQuantity($1.quantity) }
    }
    return max(owned - (used.max() ?? 0), 0)
}

/// "2 sur 4", or nil without anything to prepare.
public func checklistText(ready: Int, count: Int) -> String? {
    count > 0 ? "\(ready) sur \(count)" : nil
}
