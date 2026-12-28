import Foundation
import Security
import SenseiCore
import Testing

@testable import Sensei

@MainActor
struct RecoveryKeyStoreTests {
    private struct Locked: Error {}

    /// A Keychain that does not answer. It counts what it is asked to write.
    private final class LockedStore: RecoveryKeyStore {
        var addCount = 0

        func read() throws -> RecoveryKey? { throw Locked() }
        func add(_ key: RecoveryKey) throws { addCount += 1 }
    }

    private let name = "confirmed"
    private let defaults: UserDefaults
    private let key: RecoveryKey

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "RecoveryKeyStoreTests-\(UUID().uuidString)"))
        key = try #require(RecoveryKey(text: "TEST-TEST-TEST-TEST-TEST-TEST-TEST-1234"))
    }

    private func device(_ store: any RecoveryKeyStore) -> DeviceKey {
        DeviceKey(store: store, defaults: defaults, confirmationName: name)
    }

    @Test func theKeyIsMadeOnceAndAtRandom() throws {
        let device = device(InMemoryRecoveryKeyStore())
        #expect(try device.read() == nil)
        let made = try device.readOrCreate()
        #expect(try device.readOrCreate() == made)
        #expect(try device.read() == made)
        #expect(!device.isConfirmed)
        device.confirm()
        #expect(device.isConfirmed)
        #expect(try device.readOrCreate() == made)
        #expect(device.isConfirmed)

        let other = try self.device(InMemoryRecoveryKeyStore()).readOrCreate()
        #expect(other != made)
    }

    /// The settings are copied to a new iPad, the key is not.
    @Test func aNewKeyHasToBeNotedAgain() throws {
        defaults.set(true, forKey: name)
        let device = device(InMemoryRecoveryKeyStore())
        _ = try device.readOrCreate()
        #expect(!device.isConfirmed)
    }

    @Test func aKeyThatCannotBeReadIsNeverReplaced() {
        let store = LockedStore()
        let device = device(store)
        #expect(throws: Locked.self) { try device.read() }
        #expect(throws: Locked.self) { try device.readOrCreate() }
        #expect(throws: Locked.self) { try device.adopt(key) }
        #expect(store.addCount == 0)
        #expect(BackupProblem.keyUnavailable.message.contains("jamais remplacée"))
    }

    @Test func onlyADeviceWithoutKeyKeepsTheOneOfAFile() throws {
        let empty = device(InMemoryRecoveryKeyStore())
        try empty.adopt(key)
        #expect(try empty.read() == key)
        #expect(empty.isConfirmed)

        let own = try #require(RecoveryKey(text: DemoRecoveryKey.text))
        let device = device(InMemoryRecoveryKeyStore(own))
        try device.adopt(key)
        #expect(try device.read() == own)
    }

    @Test func demoKeysStayOutOfTheKeychain() throws {
        func device(_ arguments: String...) throws -> DeviceKey? {
            DemoRecoveryKey.deviceKey(for: ["Sensei"] + arguments, in: defaults)
        }

        #expect(try device() == nil)
        #expect(try device("-no-key", "-other-key") == nil)
        let demo = try #require(try device("-demo"))
        #expect(demo.store is InMemoryRecoveryKeyStore)
        #expect(try demo.read()?.text == DemoRecoveryKey.text)
        #expect(demo.isConfirmed)
        #expect(try device("-demo-keep", "-other-key")?.read()?.text == DemoRecoveryKey.otherText)
        #expect(try device("-demo", "-unreadable-key")?.store is UnreadableRecoveryKeyStore)
        let new = try #require(try device("-demo", "-no-key"))
        #expect(try new.read() == nil)
        #expect(!new.isConfirmed)
        #expect(try new.readOrCreate().text == DemoRecoveryKey.text)
    }

    /// The real Keychain, under a name of its own. A simulator build without a
    /// signature may have no access to it: reading then has to be an error, and
    /// never "no key".
    @Test func theKeychainKeepsOneKeyOrTellsItCannot() throws {
        let service = "RecoveryKeyStoreTests-\(UUID().uuidString)"
        let store = KeychainRecoveryKeyStore(service: service)
        let query = [kSecClass: kSecClassGenericPassword, kSecAttrService: service] as [CFString: Any]
        defer { SecItemDelete(query as CFDictionary) }

        do {
            #expect(try store.read() == nil)
        } catch let error as NSError {
            #expect(error.domain == NSOSStatusErrorDomain && error.code == Int(errSecMissingEntitlement))
            print("KEYCHAIN: no access, \(error.code)")
            return
        }
        try store.add(key)
        #expect(try store.read() == key)
        let other = try #require(RecoveryKey(text: DemoRecoveryKey.otherText))
        #expect(throws: (any Error).self) { try store.add(other) }
        #expect(try store.read() == key)

        var attributes: CFTypeRef?
        var details = query
        details[kSecReturnAttributes] = true
        #expect(SecItemCopyMatching(details as CFDictionary, &attributes) == errSecSuccess)
        let found = try #require(attributes as? [String: Any])
        #expect(
            found[kSecAttrAccessible as String] as? String
                == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
        #expect(found[kSecAttrSynchronizable as String] as? Bool != true)
        print("KEYCHAIN: tested")
    }
}
