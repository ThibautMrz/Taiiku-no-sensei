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
    /// Whether the banner and the notices above the students scroll away with them: on
    /// a phone on its side, or with very large text, they would leave them no room.
    var scrollsBoardTop: Bool {
        verticalSizeClass == .compact
            || (horizontalSizeClass == .compact && dynamicTypeSize.isAccessibilitySize)
    }

    var windowRoom: WindowRoom {
        get { self[WindowRoomKey.self] }
        set { self[WindowRoomKey.self] = newValue }
    }
}
