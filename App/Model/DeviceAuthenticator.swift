import Foundation
import LocalAuthentication

/// Face ID or Touch ID, else the passcode of the device. A context is used once:
/// a second attempt with it would succeed without asking anything.
struct DeviceAuthenticator: Authenticator {
    var canAuthenticate: Bool {
        var error: NSError?
        if LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) { return true }
        // Any other error says nothing of the passcode: the app stays locked.
        return (error as? LAError)?.code != .passcodeNotSet
    }

    func authenticate(reason: String) async -> AuthenticationResult {
        let context = LAContext()
        do {
            let isOwner = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return isOwner ? .success : .failure
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .systemCancel, .appCancel: return .cancelled
            default: return .failure
            }
        } catch {
            return .failure
        }
    }
}
