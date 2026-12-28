import Foundation
import SenseiCore
import SwiftData

// Everything slow that a backup needs. These functions are async and belong to
// no actor, so they run away from the main thread.

/// A file ready to be written, with what is needed to check it afterwards.
struct PreparedBackup: Sendable {
    let createdAt: Date
    let key: RecoveryKey
    /// What the file seals.
    let plain: Data
    let file: Data
}

/// Encrypts the data, then opens the result: a file that could not be restored is
/// worse than an error.
func prepareBackup(_ content: BackupContent, createdAt: Date, key: RecoveryKey) async throws -> PreparedBackup {
    let plain = try encodeBackup(content, createdAt: createdAt)
    _ = try decodeBackupFile(plain)
    let backup = PreparedBackup(
        createdAt: createdAt, key: key, plain: plain, file: try BackupCipher.seal(plain, with: key))
    guard try holds(backup, in: backup.file) else { throw BackupError.corrupt }
    return backup
}

/// Whether the file really written at this place opens with the key and holds the
/// same data. False too when it cannot be read again.
func isVerified(_ backup: PreparedBackup, writtenAt url: URL) async -> Bool {
    do {
        return try holds(backup, in: await readBackupFile(at: url))
    } catch {
        logFailure("Backup check", error)
        return false
    }
}

private func holds(_ backup: PreparedBackup, in file: Data) throws -> Bool {
    guard case .encrypted(let envelope) = try backupFileKind(file) else { return false }
    return try BackupCipher.open(envelope, with: backup.key) == backup.plain
}

enum ReadBackup: Sendable {
    /// Made before the backups were encrypted: it needs no key.
    case plain(BackupFileContent)
    case encrypted(BackupEnvelope)
}

func readBackup(at url: URL) async throws -> ReadBackup {
    let data = try await readBackupFile(at: url)
    switch try backupFileKind(data) {
    case .plain: return .plain(try decodeBackupFile(data))
    case .encrypted(let envelope): return .encrypted(envelope)
    }
}

/// Throws `BackupCipherError.wrongKey` when another key made the file.
func openBackup(_ envelope: BackupEnvelope, with key: RecoveryKey) async throws -> BackupFileContent {
    try decodeBackupFile(BackupCipher.open(envelope, with: key))
}

/// Restores the file in a database in memory, never in the real one, and compares
/// what comes back with the file.
func rehearseRestore(_ file: BackupFileContent) async throws {
    let container = try SenseiDatabase.inMemory()
    let context = ModelContext(container)
    BackupDatabase(context: context).insert(file.content)
    try context.save()
    // Read by another context: what was saved, not the objects still in memory.
    let restored = try BackupDatabase(context: ModelContext(container)).content()

    var expected = file.content
    for index in expected.attendances.indices {
        // An absent student never has a forgotten kit, whatever a file says.
        let record = expected.attendances[index]
        expected.attendances[index].forgotKit =
            AttendanceMark(status: record.status, forgotKit: record.forgotKit).forgotKit
    }
    // Encoded, as the lists come back in any order.
    guard
        try encodeBackup(restored, createdAt: file.createdAt)
            == encodeBackup(expected, createdAt: file.createdAt)
    else { throw BackupError.corrupt }
}

/// In iCloud Drive or another service, the file may first have to be downloaded.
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
