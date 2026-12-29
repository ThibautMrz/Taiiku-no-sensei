import Foundation
import Observation

enum AuthenticationResult: Sendable {
    case success
    case failure
    /// By the teacher, or by the system when the app leaves the screen.
    case cancelled
}

/// Checks that the person holding the device is its owner.
@MainActor protocol Authenticator {
    /// False only when it is certain that the device has no passcode.
    var canAuthenticate: Bool { get }
    func authenticate(reason: String) async -> AuthenticationResult
}

/// Decides when the app is locked and what hides it. It protects the screen, not
/// the data: the recovery key keeps its own role.
@MainActor @Observable final class AppLock {
    enum Phase { case active, inactive, background }

    /// What is above the whole app.
    enum Cover {
        case none
        /// Hides the app, without anything to tap.
        case plain
        /// Hides the app, with a button to unlock it.
        case locked
        /// Tells that the lock is now off.
        case passcodeRemoved
    }

    /// The setting belongs to this device, so it is not in the data.
    static let key = "appLock"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false
    /// The last attempt was refused. A cancelled one is not a failure.
    private(set) var hasFailed = false
    private(set) var phase = Phase.inactive
    private var isPasscodeRemoved = false
    /// The value asked for, while the system checks who asks.
    private var requestedSetting: Bool?

    /// The attempt under way or the last one, for tests.
    @ObservationIgnored private(set) var attempt: Task<Void, Never>?
    /// Asked once each time the app is locked, then only by the button.
    @ObservationIgnored private var mustAsk: Bool
    /// An answer given to an attempt from before the last one opens nothing.
    @ObservationIgnored private var backgroundCount = 0
    @ObservationIgnored private let authenticator: any Authenticator
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let settingKey: String

    init(authenticator: any Authenticator, defaults: UserDefaults = .standard, key: String = AppLock.key) {
        let isOn = defaults.bool(forKey: key)
        self.authenticator = authenticator
        self.defaults = defaults
        settingKey = key
        isEnabled = isOn
        isLocked = isOn
        mustAsk = isOn
    }

    var cover: Cover {
        if isPasscodeRemoved { return .passcodeRemoved }
        if isLocked { return phase == .active && !isAuthenticating ? .locked : .plain }
        // The app switcher can open at any time while the app is inactive.
        return isEnabled && phase != .active ? .plain : .none
    }

    /// What the switch shows: it moves at once, and back after a refusal.
    var shownSetting: Bool {
        get { requestedSetting ?? isEnabled }
        set { setEnabled(newValue) }
    }

    /// Not observed: the passcode is set and removed outside the app.
    var canAuthenticate: Bool { authenticator.canAuthenticate }

    func phaseChanged(to new: Phase) {
        phase = new
        switch new {
        case .active:
            askIfNeeded()
        case .inactive:
            break
        case .background:
            backgroundCount += 1
            guard isEnabled else { return }
            isLocked = true
            mustAsk = true
            hasFailed = false
        }
    }

    /// Turning the lock on or off needs an authentication.
    func setEnabled(_ new: Bool) {
        guard new != isEnabled, !isLocked, !isAuthenticating else { return }
        guard canAuthenticate else {
            if !new { giveUpLock() }
            return
        }
        requestedSetting = new
        authenticate(reason: new ? "Activer le verrouillage de l'appli" : "Désactiver le verrouillage de l'appli") {
            if $0 == .success { self.save(new) }
        }
    }

    func unlock() {
        guard isLocked, !isAuthenticating else { return }
        guard canAuthenticate else {
            giveUpLock()
            return
        }
        authenticate(reason: "Ouvrir l'appli") { if $0 == .success { self.isLocked = false } }
    }

    /// Asks who holds the device before something more private than the app. It asks
    /// nothing while the lock is off, and answers nothing once the app is locked.
    func checkOwner(reason: String, then answer: @escaping @MainActor (AuthenticationResult) -> Void) {
        guard !isLocked, !isAuthenticating else { return }
        guard isEnabled else {
            answer(.success)
            return
        }
        guard canAuthenticate else {
            giveUpLock()
            return
        }
        authenticate(reason: reason, then: answer)
    }

    func acknowledgeRemovedPasscode() {
        isPasscodeRemoved = false
    }

    private func askIfNeeded() {
        guard mustAsk, phase == .active, !isAuthenticating else { return }
        mustAsk = false
        unlock()
    }

    private func authenticate(
        reason: String, then answer: @escaping @MainActor (AuthenticationResult) -> Void
    ) {
        isAuthenticating = true
        hasFailed = false
        let count = backgroundCount
        attempt = Task {
            let result = await authenticator.authenticate(reason: reason)
            isAuthenticating = false
            requestedSetting = nil
            if count == backgroundCount {
                hasFailed = result == .failure
                answer(result)
            }
            askIfNeeded()
        }
    }

    /// Without a passcode nobody could ever unlock the app again.
    private func giveUpLock() {
        save(false)
        isLocked = false
        mustAsk = false
        isPasscodeRemoved = true
    }

    private func save(_ isOn: Bool) {
        isEnabled = isOn
        defaults.set(isOn, forKey: settingKey)
    }
}
