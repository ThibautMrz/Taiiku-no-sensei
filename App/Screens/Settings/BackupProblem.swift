import Foundation
import SenseiCore

/// What went wrong, in words for the teacher.
enum BackupProblem: CaseIterable {
    case damaged
    case newerVersion
    /// The file to restore.
    case fileTooLarge
    /// In the file to restore.
    case drawingTooLarge
    case unreadable
    case notWritten
    case noSpace
    /// The backup to write.
    case backupTooLarge
    case notRestored
    case keyUnavailable

    /// For a file that could not be read or was refused.
    init(reading error: any Error) {
        switch error {
        case BackupError.newerVersion: self = .newerVersion
        case BackupError.tooLarge: self = .fileTooLarge
        case BackupError.drawingTooLarge: self = .drawingTooLarge
        case is BackupError, is BackupCipherError: self = .damaged
        default: self = .unreadable
        }
    }

    /// For a file that could not be written.
    init(writing error: any Error) {
        if case BackupError.tooLarge = error {
            self = .backupTooLarge
        } else {
            self = Self.isOutOfSpace(error as NSError) ? .noSpace : .notWritten
        }
    }

    /// The cause may be inside another error.
    private static func isOutOfSpace(_ error: NSError) -> Bool {
        switch (error.domain, error.code) {
        case (NSCocoaErrorDomain, NSFileWriteOutOfSpaceError), (NSPOSIXErrorDomain, Int(ENOSPC)): true
        default: (error.userInfo[NSUnderlyingErrorKey] as? NSError).map(isOutOfSpace) ?? false
        }
    }

    private static var limit: String { "\(maximumBackupSize / 1_000_000) Mo" }

    var title: String {
        switch self {
        case .notWritten, .noSpace, .backupTooLarge: "Sauvegarde impossible"
        case .keyUnavailable: "Clé de récupération indisponible"
        case .damaged, .newerVersion, .fileTooLarge, .drawingTooLarge, .unreadable, .notRestored:
            "Restauration impossible"
        }
    }

    var message: String {
        let cause =
            switch self {
            case .damaged: "Ce fichier est abîmé ou n'est pas une sauvegarde de l'appli."
            case .newerVersion:
                "Ce fichier vient d'une version plus récente de l'appli. Mets l'appli à jour, puis réessaie."
            case .fileTooLarge: "Ce fichier dépasse \(Self.limit). L'appli ne peut pas l'ouvrir."
            case .backupTooLarge:
                "La sauvegarde dépasse la limite de \(Self.limit). Aucune nouvelle sauvegarde n'a été créée. "
                    + "Garde ta dernière copie."
            case .drawingTooLarge:
                "Un dessin du carnet dépasse \(maxDrawingBytes / 1_000_000) Mo dans ce fichier. "
                    + "L'appli ne peut pas le restaurer."
            case .unreadable: "Le fichier n'a pas pu être lu. Réessaie."
            case .notWritten: "Le fichier n'a pas pu être enregistré. Réessaie."
            case .noSpace:
                "Il n'y a plus assez de place pour ce fichier. Libère de l'espace ou choisis un autre lieu, "
                    + "puis réessaie."
            case .keyUnavailable:
                "La clé de cet appareil n'a pas pu être lue ou gardée. Une clé déjà présente n'est "
                    + "jamais remplacée. Déverrouille l'appareil, puis réessaie."
            case .notRestored: "L'enregistrement a échoué. Réessaie."
            }
        return "\(cause) Tes données actuelles sont conservées."
    }
}

/// Why a typed key opened nothing.
enum TypedKeyProblem {
    case incomplete
    case wrong

    var message: String {
        switch self {
        case .incomplete: "Cette clé n'est pas complète : elle a 8 groupes de 4 caractères."
        // A damaged file can look the same as a wrong key.
        case .wrong: "Cette clé n'ouvre pas ce fichier. Vérifie-la. Si elle est juste, le fichier est abîmé."
        }
    }
}
