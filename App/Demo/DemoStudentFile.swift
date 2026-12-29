#if DEBUG
import Foundation

/// Stands in for the file picker of the system, which UI tests cannot drive: one
/// fixed list of fictitious students. Only with the demo data, and never part of
/// a release build.
enum DemoStudentFile: String, CaseIterable {
    /// Three students to add, two of whom have the same name, and one already in "2de 4".
    case list = "-student-file"
    case spreadsheet = "-student-file-excel"
    /// Neither a title nor a name.
    case numbers = "-student-file-numbers"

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
                Élève;B;M

                """.utf8)
        case .spreadsheet: Data([0x50, 0x4B, 0x03, 0x04, 0x14, 0x00])
        case .numbers: Data("1;6\n2;6\n".utf8)
        }
    }
}
#endif
