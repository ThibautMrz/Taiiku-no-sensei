#if DEBUG
import Foundation
import SenseiCore

/// Forgets the key when the app closes. For tests and the demo data.
@MainActor final class InMemoryRecoveryKeyStore: RecoveryKeyStore {
    private struct AlreadyThere: Error {}

    private var key: RecoveryKey?

    init(_ key: RecoveryKey? = nil) {
        self.key = key
    }

    func read() -> RecoveryKey? { key }

    func add(_ key: RecoveryKey) throws {
        guard self.key == nil else { throw AlreadyThere() }
        self.key = key
    }
}

/// A device whose key cannot be read.
struct UnreadableRecoveryKeyStore: RecoveryKeyStore {
    private struct Unreadable: Error {}

    func read() throws -> RecoveryKey? { throw Unreadable() }
    func add(_ key: RecoveryKey) throws { throw Unreadable() }
}

/// Fictitious keys for UI tests and screenshots, away from the Keychain. The demo
/// device has one, already noted. `-no-key` starts without any, and
/// `-other-key` with that of another device. `-unreadable-key` cannot tell.
enum DemoRecoveryKey {
    static let text = "DEM0-TEST-DEM0-TEST-DEM0-TEST-DEM0-7K3P"
    static let otherText = "TEST-DEM0-TEST-DEM0-TEST-DEM0-TEST-9Z8Y"

    /// Nil without the demo data.
    @MainActor
    static func deviceKey(for arguments: [String], in defaults: UserDefaults = .standard) -> DeviceKey? {
        guard DemoData.mode(for: arguments) != .off else { return nil }
        let hasKey = !arguments.contains("-no-key")
        let key = RecoveryKey(text: arguments.contains("-other-key") ? otherText : text)
        let name = "demoRecoveryKeyConfirmed"
        defaults.set(hasKey, forKey: name)
        let store: any RecoveryKeyStore =
            arguments.contains("-unreadable-key")
            ? UnreadableRecoveryKeyStore() : InMemoryRecoveryKeyStore(hasKey ? key : nil)
        return DeviceKey(
            store: store, defaults: defaults, confirmationName: name,
            makeKey: { key })
    }
}
#endif
