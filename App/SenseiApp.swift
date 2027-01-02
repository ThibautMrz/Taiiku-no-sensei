import SenseiCore
import SwiftData
import SwiftUI

@main
struct SenseiApp: App {
    /// Nil when the database cannot be opened. It is then left untouched.
    private let container: ModelContainer?
    private let lock: AppLock
    private let reminders: ReminderScheduler

    init() {
        do {
            container = try Self.openDatabase()
        } catch {
            logFailure("Database", error)
            container = nil
        }
        lock = Self.makeLock()
        reminders = Self.makeReminders()
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                rootView
                    .modelContainer(container)
                    .environment(lock)
                    .environment(reminders)
                    .covered(by: lock, colorScheme: forcedColorScheme)
                    .preferredColorScheme(forcedColorScheme)
                    .task {
                        // The files that no record uses any more. Only once, and only with an open database.
                        do { try await cleanLibraryAtLaunch(context: container.mainContext) } catch {
                            logFailure("Library cleaning", error)
                        }
                    }
            } else {
                DatabaseErrorView()
            }
        }
    }

    @ViewBuilder
    private var rootView: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demo-banners") {
            DemoBannersView()
        } else {
            RootView().demoWindow(for: ProcessInfo.processInfo.arguments)
        }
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

    /// Made at launch: a tap on a reminder can open the app.
    private static func makeReminders() -> ReminderScheduler {
        #if DEBUG
        if DemoData.mode(for: ProcessInfo.processInfo.arguments) != .off {
            let defaults = UserDefaults(suiteName: "demoReminders") ?? .standard
            for kind in Reminder.Kind.allCases { defaults.removeObject(forKey: "reminder-\(kind.rawValue)") }
            return ReminderScheduler(center: DemoReminderCenter(), defaults: defaults)
        }
        #endif
        let opening = ReminderOpening()
        let scheduler = ReminderScheduler(center: DeviceReminderCenter { opening.scheduler?.opened = $0 })
        opening.scheduler = scheduler
        return scheduler
    }

    /// The notifications are made before the scheduler that they tell.
    @MainActor private final class ReminderOpening {
        weak var scheduler: ReminderScheduler?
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
                "Rien n'a été effacé. Ferme complètement l'appli, puis rouvre-la. "
                    + "Si le problème continue, ne la supprime pas : tes données y sont encore."
            )
            .foregroundStyle(Theme.quietText.color))
    }
}
