import OSLog
import SwiftUI

extension View {
    /// The one message shown when the store could not save. Inside a sheet, it
    /// has to be attached to the content of the sheet.
    func storeErrorAlert(isPresented: Binding<Bool>) -> some View {
        alert("L'enregistrement a échoué. Réessaie.", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        }
    }
}

/// Runs a change of the store. On failure, raises `failed` and returns false.
@MainActor
@discardableResult
func attempt(_ failed: Binding<Bool>, _ change: @MainActor () throws -> Void) -> Bool {
    do {
        try change()
        return true
    } catch {
        logFailure("Save", error)
        failed.wrappedValue = true
        return false
    }
}

/// Runs at once a change asked from a button of an alert. The error waits for
/// that alert to close, or it would not show.
@MainActor
func attemptFromAlert(_ failed: Binding<Bool>, _ change: @MainActor () throws -> Void) {
    if attempt(.constant(false), change) { return }
    afterDismissal { failed.wrappedValue = true }
}

/// Runs `work` once the alert or the file picker on screen is closed. What it
/// presents would not show before.
@MainActor
func afterDismissal(_ work: @escaping @MainActor () -> Void) {
    Task {
        try? await Task.sleep(for: .milliseconds(600))
        work()
    }
}

/// Domain and code only: the description of an error can quote the data, and so
/// the names of students, or the name of a file.
func logFailure(_ action: String, _ error: any Error) {
    let details = error as NSError
    Logger(subsystem: Bundle.main.bundleIdentifier ?? "Sensei", category: "store")
        .error("\(action, privacy: .public) failed: \(details.domain, privacy: .public) \(details.code)")
}
