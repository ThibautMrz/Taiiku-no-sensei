import SwiftUI

/// What the board has to know of a wide window, to make room for its inspector.
struct WindowRoom: Sendable {
    /// Zero in a narrow window.
    var size = CGSize.zero
    var closeSidebar: @MainActor () -> Void = {}
}

private struct WindowRoomKey: EnvironmentKey {
    static let defaultValue = WindowRoom()
}

extension EnvironmentValues {
    var windowRoom: WindowRoom {
        get { self[WindowRoomKey.self] }
        set { self[WindowRoomKey.self] = newValue }
    }
}
