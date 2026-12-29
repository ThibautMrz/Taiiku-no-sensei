#if DEBUG
import SwiftUI
import UIKit

extension View {
    /// `-narrow-window` gives the app the window it has beside another app on an
    /// iPad, 375 points wide: no test can drag the edge of a window. Only with the
    /// demo data.
    @ViewBuilder
    func demoWindow(for arguments: [String]) -> some View {
        if DemoData.mode(for: arguments) != .off && arguments.contains("-narrow-window") {
            background(NarrowWindow().accessibilityHidden(true))
        } else {
            self
        }
    }
}

private struct NarrowWindow: UIViewRepresentable {
    func makeUIView(context: Context) -> AnchorView { AnchorView() }
    func updateUIView(_ view: AnchorView, context: Context) {}

    final class AnchorView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            narrow()
        }

        /// The system gives the window its whole size again when the iPad turns.
        override func layoutSubviews() {
            super.layoutSubviews()
            narrow()
        }

        private func narrow() {
            guard let window, window.frame.width != 375 else { return }
            window.traitOverrides.horizontalSizeClass = .compact
            window.frame.size.width = 375
        }
    }
}
#endif
