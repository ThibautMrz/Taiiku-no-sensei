import Foundation

/// Something picked by hand on the board, such as a session. It holds for the
/// calendar day of the choice: the next day, the board follows the date again.
public struct DayChoice: Equatable, Sendable {
    private let chosenID: UUID?
    private let day: Date

    public init() {
        self.init(nil, on: .distantPast)
    }

    public init(_ id: UUID?, on day: Date) {
        chosenID = id
        self.day = day
    }

    /// What was chosen, or nil when `today` is another day.
    public func id(on today: Date, calendar: Calendar) -> UUID? {
        calendar.isDate(day, inSameDayAs: today) ? chosenID : nil
    }
}
