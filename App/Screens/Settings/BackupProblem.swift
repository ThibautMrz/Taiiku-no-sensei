import SenseiCore

/// What went wrong, in words for the teacher.
enum BackupProblem: CaseIterable {
    case damaged
    case newerVersion
    case unreadable
    case notWritten
    case notRestored

    /// For a file that could not be read or was refused.
    init(reading error: any Error) {
        switch error as? BackupError {
        case .corrupt?: self = .damaged
        case .newerVersion?: self = .newerVersion
        case nil: self = .unreadable
        }
    }

    var title: String {
        switch self {
        case .notWritten: "Sauvegarde impossible"
        case .damaged, .newerVersion, .unreadable, .notRestored: "Restauration impossible"
        }
    }

    var message: String {
        let cause =
            switch self {
            case .damaged: "Ce fichier est abîmé ou n'est pas une sauvegarde de l'appli."
            case .newerVersion:
                "Ce fichier vient d'une version plus récente de l'appli. Mets l'appli à jour, puis réessaie."
            case .unreadable: "Le fichier n'a pas pu être lu. Réessaie."
            case .notWritten: "Le fichier n'a pas pu être enregistré. Réessaie."
            case .notRestored: "L'enregistrement a échoué. Réessaie."
            }
        return "\(cause) Tes données actuelles sont conservées."
    }
}
