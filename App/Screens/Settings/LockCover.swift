import SwiftUI
import UIKit

extension View {
    /// Hides the whole app while `lock` asks for it.
    func covered(by lock: AppLock, colorScheme: ColorScheme?) -> some View {
        background(LockCoverInstaller(lock: lock, colorScheme: colorScheme).accessibilityHidden(true))
    }
}

/// Finds the window of the app, to put the cover above it before it is first drawn.
private struct LockCoverInstaller: UIViewRepresentable {
    let lock: AppLock
    let colorScheme: ColorScheme?

    func makeUIView(context: Context) -> AnchorView {
        AnchorView(lock: lock, colorScheme: colorScheme)
    }

    func updateUIView(_ view: AnchorView, context: Context) {}

    final class AnchorView: UIView {
        private let lock: AppLock
        private let colorScheme: ColorScheme?
        private var cover: LockCover?

        init(lock: AppLock, colorScheme: ColorScheme?) {
            self.lock = lock
            self.colorScheme = colorScheme
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("Not made from a storyboard")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard cover == nil, let window, let scene = window.windowScene else { return }
            cover = LockCover(lock: lock, over: window, in: scene, colorScheme: colorScheme)
        }
    }
}

/// A window above that of the app. A view of the app would stay under its sheets,
/// its alerts and the pickers of the system, which are all in the app's window.
/// What is below is not touched: the open screens and the typed text stay.
@MainActor final class LockCover: NSObject {
    let window: UIWindow
    private let lock: AppLock
    private weak var appWindow: UIWindow?
    private weak var scene: UIWindowScene?
    /// Hidden from VoiceOver while the cover shows.
    private var silencedWindows: [UIWindow] = []
    private weak var field: (UIView & UITextInput)?
    private var selection: UITextRange?

    init(lock: AppLock, over appWindow: UIWindow, in scene: UIWindowScene, colorScheme: ColorScheme? = nil) {
        self.lock = lock
        self.appWindow = appWindow
        self.scene = scene
        window = UIWindow(windowScene: scene)
        super.init()
        window.windowLevel = .alert + 1
        // Hides the app even before the first drawing of the view.
        window.backgroundColor = .systemBackground
        window.accessibilityViewIsModal = true
        if let colorScheme { window.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light }
        window.rootViewController = UIHostingController(rootView: LockCoverView(lock: lock))

        // These come before the picture made for the app switcher. A change of
        // `scenePhase` reaches the views later, at a time that is not documented.
        let center = NotificationCenter.default
        center.addObserver(
            self, selector: #selector(appBecameActive), name: UIApplication.didBecomeActiveNotification,
            object: nil)
        center.addObserver(
            self, selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(
            self, selector: #selector(appEnteredBackground),
            name: UIApplication.didEnterBackgroundNotification, object: nil)
        switch UIApplication.shared.applicationState {
        case .active: appBecameActive()
        case .background: appEnteredBackground()
        default: appWillResignActive()
        }
        followLock()
    }

    @objc private func appBecameActive() { change(to: .active) }
    @objc private func appWillResignActive() { change(to: .inactive) }
    @objc private func appEnteredBackground() { change(to: .background) }

    func change(to phase: AppLock.Phase) {
        lock.phaseChanged(to: phase)
        update()
    }

    /// For the changes that come from an answer or from a tap.
    private func followLock() {
        withObservationTracking {
            _ = lock.cover
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.update()
                self?.followLock()
            }
        }
    }

    private func update() {
        if lock.cover == .none {
            if !window.isHidden { uncover() }
        } else if window.isHidden {
            cover()
        } else if !window.isKeyWindow {
            // When the app opens, its own window takes this role after the cover.
            window.makeKey()
        }
    }

    private func cover() {
        let others = scene?.windows.filter { $0 !== window } ?? []
        silencedWindows = others.filter { !$0.accessibilityElementsHidden }
        silencedWindows.forEach { $0.accessibilityElementsHidden = true }
        // No window can be above the keyboard, and it suggests names.
        field = others.lazy.compactMap { $0.focusedField }.first
        selection = field?.selectedTextRange
        UIView.performWithoutAnimation { _ = field?.resignFirstResponder() }
        // Being the key window keeps a hardware keyboard away from the app.
        window.makeKeyAndVisible()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func uncover() {
        silencedWindows.forEach { $0.accessibilityElementsHidden = false }
        silencedWindows = []
        appWindow?.makeKey()
        window.isHidden = true
        if let field, field.window != nil, field.becomeFirstResponder() {
            field.selectedTextRange = selection
        }
        field = nil
        selection = nil
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }
}

extension UIView {
    /// The text field being typed in, in this view.
    fileprivate var focusedField: (UIView & UITextInput)? {
        if isFirstResponder, let field = self as? (UIView & UITextInput) { return field }
        return subviews.lazy.compactMap { $0.focusedField }.first
    }
}

/// What the cover shows. Nothing in it comes from the data.
struct LockCoverView: View {
    let lock: AppLock

    // Read from the bundle so the name stays defined in project.yml only.
    private let appName =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? ""

    init(lock: AppLock) {
        self.lock = lock
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            // Large text on an iPhone in landscape.
            ScrollView { content }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }

    private var content: some View {
        VStack(spacing: 16) {
            Image(systemName: "figure.run")
                .font(.largeTitle)
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(appName)
                .font(.title2.weight(.semibold))
                .accessibilityIdentifier("lock-cover")
            switch lock.cover {
            case .none, .plain:
                EmptyView()
            case .locked:
                if lock.hasFailed { AuthenticationFailure() }
                Button("Déverrouiller") { lock.unlock() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("unlock")
            case .passcodeRemoved:
                Text("Cet appareil n'a plus de code. Le verrouillage est désactivé.")
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("passcode-removed")
                Button("Continuer") { lock.acknowledgeRemovedPasscode() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .accessibilityIdentifier("continue-unlocked")
            }
        }
        .padding()
    }
}
