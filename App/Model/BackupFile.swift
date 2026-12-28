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

/// Far more than years of data: a larger file is not a backup of this app.
let maximumBackupSize = 50_000_000

/// Encrypts the data, then opens the result: a file that could not be restored is
/// worse than an error.
func prepareBackup(_ content: BackupContent, createdAt: Date, key: RecoveryKey) async throws -> PreparedBackup {
    let plain = try encodeBackup(content, createdAt: createdAt)
    _ = try decodeBackupFile(plain)
    let backup = PreparedBackup(
        createdAt: createdAt, key: key, plain: plain, file: try BackupCipher.seal(plain, with: key))
    guard backup.file.count <= maximumBackupSize, try holds(backup, in: backup.file) else { throw BackupError.corrupt }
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

/// A file that is too large is refused without being read.
func readBackup(at url: URL, maximumSize: Int = maximumBackupSize) async throws -> ReadBackup {
    let data = try await readBackupFile(at: url, maximumSize: maximumSize)
    switch try backupFileKind(data) {
    case .plain: return .plain(try decodeBackupFile(data))
    case .encrypted(let envelope): return .encrypted(envelope)
    }
}

/// Throws `BackupCipherError.wrongKey` when another key made the file.
func openBackup(_ envelope: BackupEnvelope, with key: RecoveryKey) async throws -> BackupFileContent {
    try decodeBackupFile(BackupCipher.open(envelope, with: key))
}

/// Why the key of a file has to be typed.
enum KeyRequest: Equatable, Sendable {
    /// This device has no key: it keeps the one that opens the file.
    case noDeviceKey
    case otherKey
    /// Nothing tells whether this device has a key: the typed one is not kept.
    case unreadableDeviceKey
}

enum OpenedBackup: Sendable {
    case opened(BackupFileContent)
    case needsKey(KeyRequest)
}

/// Tries the key of the device first. One that cannot be read does not prevent a
/// restore, as the key of the file can be typed.
@MainActor func openBackup(_ envelope: BackupEnvelope, on device: DeviceKey) async throws -> OpenedBackup {
    let key: RecoveryKey?
    do {
        key = try device.read()
    } catch {
        logFailure("Recovery key", error)
        return .needsKey(.unreadableDeviceKey)
    }
    guard let key else { return .needsKey(.noDeviceKey) }
    do {
        return .opened(try await openBackup(envelope, with: key))
    } catch BackupCipherError.wrongKey {
        return .needsKey(.otherKey)
    }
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
func readBackupFile(at url: URL, maximumSize: Int = maximumBackupSize) async throws -> Data {
    try coordinatedContents(of: url, maximumSize: maximumSize)
}

private func coordinatedContents(of url: URL, maximumSize: Int) throws -> Data {
    // Before the coordination, which may download it.
    try refuse(url, over: maximumSize)
    var coordinationError: NSError?
    var contents: Result<Data, any Error> = .failure(CocoaError(.fileReadUnknown))
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { url in
        contents = Result {
            try refuse(url, over: maximumSize)
            return try Data(contentsOf: url)
        }
    }
    if let coordinationError { throw coordinationError }
    return try contents.get()
}

/// A size that cannot be told is not a reason to refuse: reading will tell.
private func refuse(_ url: URL, over maximumSize: Int) throws {
    var url = url
    url.removeAllCachedResourceValues()
    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > maximumSize {
        throw BackupError.corrupt
    }
}
