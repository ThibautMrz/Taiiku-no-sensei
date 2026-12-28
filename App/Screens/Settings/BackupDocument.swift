import Foundation
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// Declared in `project.yml`, with the extension "senseibackup".
    static let senseiBackup = UTType(exportedAs: "\(Bundle.main.bundleIdentifier ?? "Sensei").backup")
}

/// The file handed to the system, which writes it where the teacher chooses.
struct BackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.senseiBackup] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Reads a chosen file away from the main thread: in iCloud Drive or another
/// service, it may first have to be downloaded.
func readBackupFile(at url: URL) async throws -> Data {
    try coordinatedContents(of: url)
}

private func coordinatedContents(of url: URL) throws -> Data {
    var coordinationError: NSError?
    var contents: Result<Data, any Error> = .failure(CocoaError(.fileReadUnknown))
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
        contents = Result { try Data(contentsOf: url) }
    }
    if let coordinationError { throw coordinationError }
    return try contents.get()
}
