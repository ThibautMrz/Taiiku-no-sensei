import CryptoKit
import Foundation
import SenseiCore

enum BackupCipherError: Error {
    /// The file is made with another key, or its salt or key check is damaged.
    case wrongKey
    /// The key is right, but what it seals was changed.
    case damaged
}

/// Encrypts a backup with the recovery key. AES-GCM refuses a file changed by a
/// single bit.
struct BackupCipher {
    /// The bytes of a new file, never the same twice.
    static func seal(_ plain: Data, with key: RecoveryKey) throws -> Data {
        let salt = randomBytes(BackupEnvelope.saltSize)
        let box = try AES.GCM.seal(
            plain, using: contentKey(key, salt: salt),
            authenticating: header(version: BackupEnvelope.currentVersion, salt: salt))
        // Nil only for a nonce of another size than the usual one.
        guard let sealed = box.combined else { throw BackupCipherError.damaged }
        return try BackupEnvelope(salt: salt, keyCheck: keyCheck(key, salt: salt), sealed: sealed).encoded()
    }

    static func open(_ envelope: BackupEnvelope, with key: RecoveryKey) throws -> Data {
        guard keyCheck(key, salt: envelope.salt) == envelope.keyCheck else { throw BackupCipherError.wrongKey }
        do {
            return try AES.GCM.open(
                AES.GCM.SealedBox(combined: envelope.sealed), using: contentKey(key, salt: envelope.salt),
                authenticating: header(version: envelope.formatVersion, salt: envelope.salt))
        } catch {
            throw BackupCipherError.damaged
        }
    }

    // These two texts are part of the format: another one opens no file made before.

    private static func contentKey(_ key: RecoveryKey, salt: Data) -> SymmetricKey {
        derive(key, salt: salt, use: "senseibackup content", byteCount: 32)
    }

    private static func keyCheck(_ key: RecoveryKey, salt: Data) -> Data {
        derive(key, salt: salt, use: "senseibackup key check", byteCount: BackupEnvelope.keyCheckSize)
            .withUnsafeBytes { Data($0) }
    }

    private static func derive(_ key: RecoveryKey, salt: Data, use: String, byteCount: Int) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: key.bytes), salt: salt, info: Data(use.utf8),
            outputByteCount: byteCount)
    }

    /// Not secret, but a file where it was changed does not open.
    private static func header(version: Int, salt: Data) -> Data {
        withUnsafeBytes(of: UInt32(truncatingIfNeeded: version).bigEndian) { Data($0) } + salt
    }

    /// From the random generator made for keys.
    static func randomBytes(_ count: Int) -> Data {
        SymmetricKey(size: SymmetricKeySize(bitCount: count * 8)).withUnsafeBytes { Data($0) }
    }
}
