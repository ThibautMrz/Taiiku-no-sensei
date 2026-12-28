import SenseiCore

extension SchoolLevel {
    var label: String {
        switch self {
        case .seconde: "Seconde"
        case .premiere: "Première"
        case .terminale: "Terminale"
        }
    }
}

extension SchoolTrack {
    var label: String {
        switch self {
        case .gt: "Générale et technologique"
        case .pro: "Professionnelle"
        }
    }
}

/// "0 élève", "1 élève", "2 élèves".
func studentCount(_ count: Int) -> String {
    "\(count) \(count > 1 ? "élèves" : "élève")"
}
