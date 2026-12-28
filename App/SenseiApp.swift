import SwiftUI

@main
struct SenseiApp: App {
    init() {
        #if DEBUG
        if DemoData.mode(for: ProcessInfo.processInfo.arguments) == .reset {
            DemoData.load()
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
        }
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
