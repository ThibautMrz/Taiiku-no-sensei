#if DEBUG
import Foundation

/// Stands in for the file picker of the system, which UI tests cannot drive: one
/// fixed list of fictitious students. Only with the demo data, and never part of
/// a release build.
enum DemoStudentFile: String, CaseIterable {
    /// Three students to add, two of whom have the same name, then "Élève B" of
    /// "2de 4" written the other way round, and the line of a total.
    case list = "-student-file"
    case spreadsheet = "-student-file-excel"
    /// Two letters that nothing tells to be names.
    case letters = "-student-file-letters"

    /// Nil when the picker of the system is used.
    static let current: DemoStudentFile? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard DemoData.mode(for: arguments) != .off else { return nil }
        return allCases.first { arguments.contains($0.rawValue) }
    }()

    /// What the importer gives once a file is chosen.
    func pick() -> Result<URL, any Error> {
        Result {
            let name = self == .spreadsheet ? "Liste.xlsx" : "Liste.csv"
            let url = URL.temporaryDirectory.appending(path: name)
            try contents.write(to: url)
            return url
        }
    }

    private var contents: Data {
        switch self {
        case .list:
            Data(
                """
                Classe 2de 4
                Nom;Prénom;Sexe
                Élève;Neuf;F
                Élève;Neuf;M
                Élève;Dix;F
                B;Élève;M
                Total;4;

                """.utf8)
        case .spreadsheet: Data([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00])
        case .letters: Data("M;6\nF;6\n".utf8)
        }
    }
}
#endif
