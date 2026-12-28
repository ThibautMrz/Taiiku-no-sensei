#if DEBUG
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

    /// Fills a freshly reset test database. Empty until the database exists.
    static func load() {}
}
#endif
