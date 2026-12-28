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
                HomeView()
                    .modelContainer(container)
            } else {
                DatabaseErrorView()
            }
        }
    }

    private static func openDatabase() throws -> ModelContainer {
        let directory = URL.applicationSupportDirectory
        #if DEBUG
        let mode = DemoData.mode(for: ProcessInfo.processInfo.arguments)
        if mode != .off {
            return try DemoData.container(mode, in: directory)
        }
        #endif
        return try SenseiDatabase.container(at: directory.appending(path: "Sensei.store"))
    }
}

/// Placeholder home screen until the roster screens exist.
private struct HomeView: View {
    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    var body: some View {
        Text(verbatim: appName)
            .font(.largeTitle.bold())
            .padding()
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
