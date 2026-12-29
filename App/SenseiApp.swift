import OSLog
import SwiftData
import SwiftUI

@main
struct SenseiApp: App {
    /// Nil when the database cannot be opened. It is then left untouched.
    private let container: ModelContainer?
    private let lock: AppLock

    init() {
        do {
            container = try Self.openDatabase()
        } catch {
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "Sensei", category: "database")
                .error("Cannot open the database: \(String(describing: error), privacy: .public)")
            container = nil
        }
        lock = Self.makeLock()
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                rootView
                    .modelContainer(container)
                    .environment(lock)
                    .covered(by: lock, colorScheme: forcedColorScheme)
                    .preferredColorScheme(forcedColorScheme)
            } else {
                DatabaseErrorView()
            }
        }
    }

    private var rootView: some View {
        #if DEBUG
        RootView().demoWindow(for: ProcessInfo.processInfo.arguments)
        #else
        RootView()
        #endif
    }

    /// `-dark` shows the dark appearance in screenshots, as the simulator
    /// ignores the one asked by a test. Nil follows the system.
    private var forcedColorScheme: ColorScheme? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-dark") {
            return .dark
        }
        #endif
        return nil
    }

    private static func makeLock() -> AppLock {
        #if DEBUG
        if let demo = DemoLock.appLock(for: ProcessInfo.processInfo.arguments) { return demo }
        #endif
        return AppLock(authenticator: DeviceAuthenticator())
    }

    private static func openDatabase() throws -> ModelContainer {
        let directory = URL.applicationSupportDirectory
        #if DEBUG
        let mode = DemoData.mode(for: ProcessInfo.processInfo.arguments)
        if mode != .off {
            let container = try DemoData.container(mode, in: directory)
            LastBackup.prepareDemo(for: ProcessInfo.processInfo.arguments)
            // The inspector is again as on the first day.
            if mode != .keep { UserDefaults.standard.removeObject(forKey: BoardInspectorRoom.key) }
            // Only with demo data, and once it is loaded.
            SenseiStore.failsSaves = ProcessInfo.processInfo.arguments.contains("-fail-saves")
            return container
        }
        #endif
        return try SenseiDatabase.container(at: directory.appending(path: "Sensei.store"))
    }
}

private struct DatabaseErrorView: View {
    var body: some View {
        ContentUnavailableView(
            "Impossible d'ouvrir les données",
            systemImage: "exclamationmark.triangle",
            description: Text(
                "Rien n'a été effacé. Fermez complètement l'application puis rouvrez-la. "
                    + "Si le problème continue, ne la supprimez pas : vos données y sont encore."
            )
            .foregroundStyle(Theme.quietText.color))
    }
}
