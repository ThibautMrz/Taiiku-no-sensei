import SwiftUI

/// Turns the lock of the app on or off, in a sheet.
struct LockView: View {
    @Environment(AppLock.self) private var lock
    @Environment(\.dismiss) private var dismiss
    /// Read again when the teacher comes back from the settings of the device.
    @State private var hasPasscode = true
    /// A failure from before this screen opened is not told again.
    @State private var hasFailed = false

    var body: some View {
        @Bindable var lock = lock
        NavigationStack {
            Form {
                Section {
                    Toggle("Verrouiller l’appli", isOn: $lock.shownSetting)
                        .frame(minHeight: 44)
                        .disabled(lock.isAuthenticating || (!hasPasscode && !lock.isEnabled))
                        .accessibilityIdentifier("lock-setting")
                    if !hasPasscode && !lock.isEnabled {
                        Text("Ajoute d’abord un code à cet appareil.")
                            .accessibilityIdentifier("needs-passcode")
                    } else if hasFailed {
                        AuthenticationFailure()
                    }
                } footer: {
                    Text(
                        "L'appli se verrouille quand tu la quittes. Elle s'ouvre avec Face ID, Touch ID "
                            + "ou le code de l'appareil. Pour tes sauvegardes, garde ta clé de récupération."
                    )
                    .foregroundStyle(Theme.quietText.color)
                }
            }
            .navigationTitle("Verrouillage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .accessibilityIdentifier("close-lock")
                }
            }
            .onChange(of: lock.phase, initial: true) { hasPasscode = lock.canAuthenticate }
            .onChange(of: lock.hasFailed) { _, new in hasFailed = new }
        }
    }
}

/// A refused face, finger or passcode.
struct AuthenticationFailure: View {
    private let text = "Authentification échouée. Réessaie."

    var body: some View {
        Text(text)
            .foregroundStyle(Theme.absent.text.color)
            .accessibilityIdentifier("authentication-failed")
            .onAppear { AccessibilityNotification.Announcement(text).post() }
    }
}
