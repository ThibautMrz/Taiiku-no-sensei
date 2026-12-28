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
        failed.wrappedValue = true
        return false
    }
}
