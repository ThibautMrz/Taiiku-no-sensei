import Foundation
import Security
import SenseiCore

/// Where a device keeps its recovery key.
@MainActor protocol RecoveryKeyStore {
    /// Nil only when it is certain that there is no key. Throws when it cannot tell.
    func read() throws -> RecoveryKey?
    /// Throws when there is already a key: it is never replaced.
    func add(_ key: RecoveryKey) throws
}

/// In the Keychain, on this device only: never in iCloud nor in a backup of the
/// device. It can be read while the device is unlocked.
struct KeychainRecoveryKeyStore: RecoveryKeyStore {
    private let service: String

    init(service: String = "\(Bundle.main.bundleIdentifier ?? "Sensei").recovery-key") {
        self.service = service
    }

    private var item: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: "backup",
            kSecAttrSynchronizable: false,
        ]
    }

    func read() throws -> RecoveryKey? {
        var query = item
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw Self.error(status) }
        guard let bytes = result as? Data, let key = RecoveryKey(bytes: bytes) else {
            throw Self.error(errSecDecode)
        }
        return key
    }

    func add(_ key: RecoveryKey) throws {
        var new = item
        new[kSecAttrAccessible] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        new[kSecValueData] = key.bytes
        let status = SecItemAdd(new as CFDictionary, nil)
        guard status == errSecSuccess else { throw Self.error(status) }
    }

    private static func error(_ status: OSStatus) -> any Error {
        NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
}

/// The recovery key of this device, and whether the teacher showed they noted it.
@MainActor struct DeviceKey {
    let store: any RecoveryKeyStore
    var defaults: UserDefaults = .standard
    /// Tests and the demo data have names and keys of their own.
    var confirmationName = "recoveryKeyConfirmed"
    var makeKey: () -> RecoveryKey? = { RecoveryKey(bytes: BackupCipher.randomBytes(20)) }

    static let current: DeviceKey = {
        #if DEBUG
        if let demo = DemoRecoveryKey.deviceKey(for: ProcessInfo.processInfo.arguments) { return demo }
        #endif
        return DeviceKey(store: KeychainRecoveryKeyStore())
    }()

    /// Until then, each new backup shows the key first.
    var isConfirmed: Bool { defaults.bool(forKey: confirmationName) }

    func confirm() {
        defaults.set(true, forKey: confirmationName)
    }

    func read() throws -> RecoveryKey? {
        try store.read()
    }

    /// Makes the key the first time. A key that cannot be read is an error, never
    /// a reason to make another one.
    func readOrCreate() throws -> RecoveryKey {
        if let key = try store.read() { return key }
        guard let key = makeKey() else { throw CocoaError(.coderInvalidValue) }
        // The settings follow the teacher to a new device, the key does not.
        defaults.removeObject(forKey: confirmationName)
        try store.add(key)
        return key
    }

    /// Keeps the key that opened a file, on a device without any. The teacher just
    /// typed it: they have it.
    func adopt(_ key: RecoveryKey) throws {
        guard try store.read() == nil else { return }
        try store.add(key)
        confirm()
    }
}
