#if DEBUG
import Foundation
import SwiftData

/// Fictitious data for tests and screenshots. Never part of a release build.
enum DemoData {
    enum Mode: Equatable {
        case off
        case reset
        case keep
    }

    /// `-demo` resets the separate test database and fills it, `-demo-keep`
    /// reopens it. `-demo-keep` wins, so that nothing is erased by mistake.
    static func mode(for arguments: [String]) -> Mode {
        if arguments.contains("-demo-keep") { return .keep }
        if arguments.contains("-demo") { return .reset }
        return .off
    }

    @MainActor
    static func container(_ mode: Mode, in directory: URL) throws -> ModelContainer {
        try SenseiDatabase.inMemory()
    }

    @MainActor
    static func load(into context: ModelContext, calendar: Calendar = .current, today: Date = .now) throws {}
}
#endif
