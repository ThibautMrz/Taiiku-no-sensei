import Foundation
import SenseiCore

/// Far more than a whole school.
let maximumStudentFileSize = 5_000_000

/// Why a list of students cannot be used, in words for the teacher.
enum StudentFileProblem: Error, CaseIterable {
    case spreadsheet
    case tooLarge
    case tooManyRows
    case empty
    case unreadable

    init(reading error: any Error) {
        switch error {
        case let problem as StudentFileProblem: self = problem
        case is FileTooLarge: self = .tooLarge
        case CSVError.tooManyRows: self = .tooManyRows
        case CSVError.empty: self = .empty
        default: self = .unreadable
        }
    }

    var message: String {
        switch self {
        case .spreadsheet: "Enregistre d'abord la liste au format CSV."
        case .tooLarge: "Ce fichier est trop grand. Une liste d'élèves pèse moins de 5 Mo."
        case .tooManyRows: "Ce fichier est trop grand : il a plus de 5 000 lignes."
        case .empty: "Ce fichier est vide ou ne contient aucun élève."
        case .unreadable: "L'appli n'arrive pas à lire ce fichier. Vérifie que c'est une liste au format CSV."
        }
    }
}

/// Reads a CSV file. The size and the content are checked first.
func readStudentFile(at url: URL, maximumSize: Int = maximumStudentFileSize) async throws -> CSVTable {
    do {
        let data = try await readFile(at: url, maximumSize: maximumSize)
        guard !isSpreadsheet(data) else { throw StudentFileProblem.spreadsheet }
        return try readCSV(data)
    } catch where spreadsheetExtensions.contains(url.pathExtension.lowercased()) {
        // Only once it failed: some ".xls" files are plain text.
        throw StudentFileProblem.spreadsheet
    }
}

private let spreadsheetExtensions: Set = ["xlsx", "xlsm", "xls", "numbers", "ods"]

/// The first bytes of the files of Excel, new and old. A CSV file never has them.
private func isSpreadsheet(_ data: Data) -> Bool {
    data.starts(with: [0x50, 0x4B, 0x03, 0x04]) || data.starts(with: [0xD0, 0xCF, 0x11, 0xE0])
}
