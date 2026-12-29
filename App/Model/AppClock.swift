import Foundation

/// The moment it is for the app: always that of the device in a release build.
enum AppClock {
    static var now: Date {
        #if DEBUG
        if demoDays != 0 {
            return Calendar.current.date(byAdding: .day, value: demoDays, to: .now) ?? .now
        }
        #endif
        return .now
    }

    #if DEBUG
    /// From the real day to that of `-demo-today`. The clock keeps going.
    private static let demoDays = DemoData.daysToDemoDay(for: ProcessInfo.processInfo.arguments)
    #endif
}
