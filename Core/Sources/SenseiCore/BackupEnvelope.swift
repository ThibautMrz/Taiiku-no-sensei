import Foundation

/// An encrypted backup file, in JSON. It tells nothing of what it holds, not even
/// its date. The app does the encryption: this is only the shape of the file.
public struct BackupEnvelope: Codable, Equatable, Sendable {
    public static let currentVersion = 2
    public static let saltSize = 16
    public static let keyCheckSize = 16
    /// Added by AES-GCM to what it seals: 12 bytes before and 16 after.
    private static let sealOverhead = 28

    public let formatVersion: Int
    /// Random, new for each file.
    public let salt: Data
    /// Tells a wrong key from a damaged file.
    public let keyCheck: Data
    public let sealed: Data

    public init(salt: Data, keyCheck: Data, sealed: Data) {
        formatVersion = Self.currentVersion
        self.salt = salt
        self.keyCheck = keyCheck
        self.sealed = sealed
    }

    /// The bytes of the file.
    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }

    fileprivate var hasRightSizes: Bool {
        salt.count == Self.saltSize && keyCheck.count == Self.keyCheckSize
            && sealed.count > Self.sealOverhead
    }
}

public enum BackupFileKind: Equatable, Sendable {
    /// Made before the backups were encrypted. `decodeBackupFile` reads it.
    case plain
    case encrypted(BackupEnvelope)
}

/// Tells how to read a file. The content is not checked yet.
public func backupFileKind(_ data: Data) throws -> BackupFileKind {
    guard try !contentFormatVersions.contains(backupFormatVersion(of: data)) else { return .plain }
    guard let envelope = try? JSONDecoder().decode(BackupEnvelope.self, from: data), envelope.hasRightSizes
    else { throw BackupError.corrupt }
    return .encrypted(envelope)
}

private struct BackupHeader: Decodable {
    let formatVersion: Int
}

/// The version is read alone first: a newer file may have another shape.
func backupFormatVersion(of data: Data) throws -> Int {
    guard let header = try? JSONDecoder().decode(BackupHeader.self, from: data), header.formatVersion >= 1
    else { throw BackupError.corrupt }
    guard header.formatVersion <= max(BackupEnvelope.currentVersion, contentFormatVersion) else {
        throw BackupError.newerVersion(header.formatVersion)
    }
    return header.formatVersion
}
