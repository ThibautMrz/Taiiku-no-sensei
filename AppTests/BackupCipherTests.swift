import Foundation
import SenseiCore
import Testing

@testable import Sensei

struct BackupCipherTests {
    private let plain = Data("Élève A, Élève B".utf8)
    private let key: RecoveryKey
    private let otherKey: RecoveryKey

    init() throws {
        key = try #require(RecoveryKey(text: "TEST-TEST-TEST-TEST-TEST-TEST-TEST-1234"))
        otherKey = try #require(RecoveryKey(text: "TEST-TEST-TEST-TEST-TEST-TEST-TEST-1235"))
    }

    private func sealed(_ data: Data? = nil) throws -> BackupEnvelope {
        guard case .encrypted(let envelope) = try backupFileKind(BackupCipher.seal(data ?? plain, with: key))
        else { throw BackupError.corrupt }
        return envelope
    }

    private func flipped(_ data: Data, at index: Int) -> Data {
        var data = data
        data[index] ^= 1
        return data
    }

    @Test func whatIsSealedOpensWithItsKey() throws {
        #expect(try BackupCipher.open(sealed(), with: key) == plain)
        let large = Data((0..<300_000).map { UInt8(truncatingIfNeeded: $0) })
        #expect(try BackupCipher.open(sealed(large), with: key) == large)
    }

    @Test func aKeyThatDiffersByOneBitIsWrong() throws {
        let envelope = try sealed()
        #expect(throws: BackupCipherError.wrongKey) { try BackupCipher.open(envelope, with: otherKey) }
    }

    @Test func aChangedByteIsDamage() throws {
        let envelope = try sealed()
        // In the nonce, in the content and in the tag.
        for index in [0, 14, envelope.sealed.count / 2, envelope.sealed.count - 1] {
            let changed = BackupEnvelope(
                salt: envelope.salt, keyCheck: envelope.keyCheck, sealed: flipped(envelope.sealed, at: index))
            #expect(throws: BackupCipherError.damaged) { try BackupCipher.open(changed, with: key) }
        }
        let cut = BackupEnvelope(
            salt: envelope.salt, keyCheck: envelope.keyCheck, sealed: Data(envelope.sealed.dropLast()))
        #expect(throws: BackupCipherError.damaged) { try BackupCipher.open(cut, with: key) }
    }

    /// Without them nothing tells that the key is right: the file does not open.
    @Test func aChangedSaltOrKeyCheckOpensNothing() throws {
        let envelope = try sealed()
        let salt = BackupEnvelope(
            salt: flipped(envelope.salt, at: 0), keyCheck: envelope.keyCheck, sealed: envelope.sealed)
        let check = BackupEnvelope(
            salt: envelope.salt, keyCheck: flipped(envelope.keyCheck, at: 15), sealed: envelope.sealed)
        #expect(throws: BackupCipherError.wrongKey) { try BackupCipher.open(salt, with: key) }
        #expect(throws: BackupCipherError.wrongKey) { try BackupCipher.open(check, with: key) }
    }

    @Test func theVersionIsAuthenticated() throws {
        var fields = try #require(
            JSONSerialization.jsonObject(with: sealed().encoded()) as? [String: Any])
        fields["formatVersion"] = 1
        let changed = try JSONDecoder().decode(
            BackupEnvelope.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(throws: BackupCipherError.damaged) { try BackupCipher.open(changed, with: key) }
    }

    @Test func nothingIsTheSameTwice() throws {
        let files = try (0..<20).map { _ in try sealed() }
        #expect(Set(files.map(\.salt)).count == 20)
        #expect(Set(files.map(\.keyCheck)).count == 20)
        #expect(Set(files.map { $0.sealed.prefix(12) }).count == 20)
    }

    /// Made once, by another program following the same format, and never to be
    /// changed: a file kept for years has to open.
    @Test func aFileMadeByTheFirstVersionStillOpens() throws {
        let file = Data(
            (#"{"formatVersion":2,"keyCheck":"Ad6pcEd2P5lG3YVotkR+LQ==","#
                + #""salt":"AAECAwQFBgcICQoLDA0ODw==","#
                + #""sealed":"ZGVmZ2hpamtsbW5vZNGr5oI82vohb8ckXAGOlTYl9UFE2kFZ/gx+rKSoAECI+Lsa"}"#).utf8)
        guard case .encrypted(let envelope) = try backupFileKind(file) else {
            Issue.record("The file is not encrypted")
            return
        }
        #expect(try BackupCipher.open(envelope, with: key) == plain)
    }
}
