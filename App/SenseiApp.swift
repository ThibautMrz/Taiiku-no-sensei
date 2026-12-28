import OSLog
import SwiftData
import SwiftUI

@main
struct SenseiApp: App {
    /// Nil when the database cannot be opened. It is then left untouched.
    private let container: ModelContainer?

    init() {
        do {
            container = try Self.openDatabase()
        } catch {
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "Sensei", category: "database")
                .error("Cannot open the database: \(String(describing: error), privacy: .public)")
            container = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                ClassTabsView()
                    .modelContainer(container)
                    .preferredColorScheme(forcedColorScheme)
            } else {
                DatabaseErrorView()
            }
        }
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

    private static func openDatabase() throws -> ModelContainer {
        let directory = URL.applicationSupportDirectory
        #if DEBUG
        let mode = DemoData.mode(for: ProcessInfo.processInfo.arguments)
        if mode != .off {
            let container = try DemoData.container(mode, in: directory)
            LastBackup.prepareDemo(for: ProcessInfo.processInfo.arguments)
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
                    + "Si le problème continue, ne la supprimez pas : vos données y sont encore."))
    }
}
