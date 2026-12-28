#if DEBUG
import Foundation

/// Stands in for Face ID and the passcode. The answers follow the arguments, in
/// their order, and the last one repeats: `-auth-ok` or `-auth-fails`.
/// `-no-passcode` is a device without any.
@MainActor final class DemoAuthenticator: Authenticator {
    let canAuthenticate: Bool
    private var answers: [AuthenticationResult]
    private let delay: Duration

    init(_ arguments: [String], delay: Duration = .milliseconds(500)) {
        canAuthenticate = !arguments.contains("-no-passcode")
        answers = arguments.compactMap {
            switch $0 {
            case "-auth-ok": .success
            case "-auth-fails": .failure
            default: nil
            }
        }
        self.delay = delay
    }

    func authenticate(reason: String) async -> AuthenticationResult {
        try? await Task.sleep(for: delay)
        return answers.count > 1 ? answers.removeFirst() : answers.first ?? .success
    }
}

/// The lock of the demo data, with a setting of its own. It is off, unless
/// `-lock-on` is given, or `-demo-keep` with one of the arguments above, which
/// finds it as it was.
enum DemoLock {
    private static let key = "demoAppLock"

    /// Nil without the demo data.
    @MainActor
    static func appLock(for arguments: [String], in defaults: UserDefaults = .standard) -> AppLock? {
        let mode = DemoData.mode(for: arguments)
        guard mode != .off else { return nil }
        let isOn = arguments.contains("-lock-on")
        let isFake = isOn || !Set(arguments).isDisjoint(with: ["-auth-ok", "-auth-fails", "-no-passcode"])
        if isOn || mode != .keep || !isFake { defaults.set(isOn, forKey: key) }
        return AppLock(
            authenticator: isFake ? DemoAuthenticator(arguments) : DeviceAuthenticator(),
            defaults: defaults, key: key)
    }
}
#endif
