#if DEBUG
import Foundation

/// Stands in for the file pickers of the system, which UI tests cannot drive:
/// one fixed file, written and read at once. Only with the demo data, and never
/// part of a release build.
enum DemoBackupFile: String, CaseIterable {
    case working = "-backup-file"
    /// Always holds something else than a backup.
    case damaged = "-backup-file-damaged"
    /// Cannot be written nor read.
    case unreachable = "-backup-file-unreachable"
    /// No space left where it is written.
    case full = "-backup-file-full"

    /// Nil when the pickers of the system are used.
    static let current: DemoBackupFile? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard DemoData.mode(for: arguments) != .off else { return nil }
        return allCases.first { arguments.contains($0.rawValue) }
    }()

    private var url: URL {
        let directory = URL.temporaryDirectory
        return switch self {
        case .working, .damaged, .full: directory.appending(path: "Demo.senseibackup")
        case .unreachable: directory.appending(path: "missing/Demo.senseibackup")
        }
    }

    /// What the exporter gives once a place is chosen.
    func write(_ data: Data) -> Result<URL, any Error> {
        Result {
            if self == .full { throw CocoaError(.fileWriteOutOfSpace) }
            try data.write(to: url)
            return url
        }
    }

    /// What the importer gives once a file is chosen.
    func pick() -> Result<URL, any Error> {
        Result {
            if self == .damaged { try Data("abc".utf8).write(to: url) }
            return url
        }
    }
}
#endif
