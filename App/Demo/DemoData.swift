#if DEBUG
/// Fictitious data for tests and screenshots. Never part of a release build.
enum DemoData {
    enum Mode: Equatable {
        case off
        case reset
        case keep
    }

    static func mode(for arguments: [String]) -> Mode {
        .off
    }
}
#endif
