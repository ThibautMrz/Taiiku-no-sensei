/// The parts of the app: the tabs of a narrow window, or the first lines of the
/// sidebar of a wide one.
enum AppSection: CaseIterable {
    case home
    case planning
    case classes
    case activities
    case more

    var title: String {
        switch self {
        case .home: "Accueil"
        case .planning: "Planning"
        case .classes: "Classes"
        case .activities: "Activités"
        case .more: "Plus"
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house"
        case .planning: "calendar"
        case .classes: "person.2"
        case .activities: "figure.run"
        case .more: "ellipsis.circle"
        }
    }

    var identifier: String {
        switch self {
        case .home: "section-home"
        case .planning: "section-planning"
        case .classes: "section-classes"
        case .activities: "section-activities"
        case .more: "section-more"
        }
    }

    /// The section shown at launch. `-open-classes` is only for tests.
    static func first(for arguments: [String]) -> AppSection {
        #if DEBUG
        if arguments.contains("-open-classes") { return .classes }
        #endif
        return .home
    }
}
