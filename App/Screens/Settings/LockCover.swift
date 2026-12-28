import OSLog
import SwiftUI
import UIKit

func stallNow() { Thread.sleep(forTimeInterval: 7) }
nonisolated func dlog(_ s: String) {
    let line = Data("\(Date().timeIntervalSince1970) \(s)\n".utf8)
    if let h = FileHandle(forWritingAtPath: "/tmp/sensei-diag.log") { h.seekToEndOfFile(); h.write(line); h.closeFile() } else { try? line.write(to: URL(fileURLWithPath: "/tmp/sensei-diag.log")) }
}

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
            if ProcessInfo.processInfo.arguments.contains("-stall-launch") { Task { @MainActor in try? await Task.sleep(for: .milliseconds(500)); stallNow() } }
            dlog("anchor init")
        }

        deinit { dlog("anchor deinit") }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("Not made from a storyboard")
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            dlog("anchor window=\(window != nil) cover=\(cover != nil)")
            guard let window else { return }
            // Without a scene of its own the window is in the only one of the app.
            let scenes = UIApplication.shared.connectedScenes.lazy.compactMap { $0 as? UIWindowScene }
            guard let scene = window.windowScene ?? scenes.first else {
                Logger(subsystem: Bundle.main.bundleIdentifier ?? "Sensei", category: "lock")
                    .error("No scene for the cover: the app cannot be hidden")
                return
            }
            if let cover {
                guard cover.scene !== scene else { return }
                cover.remove()
            }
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
    private(set) weak var scene: UIWindowScene?
    /// Hidden from VoiceOver while the cover shows.
    private var silencedWindows: [UIWindow] = []
    private var shown = AppLock.Cover.none
    private var isRemoved = false
    private weak var field: (UIView & UITextInput)?
    private var selection: UITextRange?

    init(lock: AppLock, over appWindow: UIWindow, in scene: UIWindowScene, colorScheme: ColorScheme? = nil) {
        self.lock = lock
        self.appWindow = appWindow
        self.scene = scene
        window = UIWindow(windowScene: scene)
        super.init()
        dlog("cover init")
        window.windowLevel = .alert + 1
        // Hides the app even before the first drawing of the view.
        window.backgroundColor = .systemBackground
        window.accessibilityViewIsModal = true
        if let colorScheme { window.overrideUserInterfaceStyle = colorScheme == .dark ? .dark : .light }
        window.rootViewController = UIHostingController(rootView: LockCoverView(lock: lock))

        // These come before the picture made for the app switcher. A change of
        // `scenePhase` reaches the views later, at a time that is not documented.
        // They are about the whole app, which has one window on screen. With several,
        // each would need its own phase, and this design would have to change.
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
        center.addObserver(
            self, selector: #selector(windowAppeared(_:)), name: UIWindow.didBecomeVisibleNotification,
            object: nil)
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

    /// A window can appear while the app is covered: it is hidden from VoiceOver too.
    @objc private func windowAppeared(_ notification: Notification) {
        guard !window.isHidden, let other = notification.object as? UIWindow else { return }
        silence([other])
    }

    /// Before another cover takes its place.
    func remove() {
        NotificationCenter.default.removeObserver(self)
        isRemoved = true
        if !window.isHidden { uncover() }
    }

    deinit { dlog("cover deinit") }

    func change(to phase: AppLock.Phase) {
        dlog("phase \(phase)")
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
        guard !isRemoved else { return }
        let old = shown
        shown = lock.cover
        dlog("update \(old)->\(shown) hidden=\(window.isHidden) key=\(window.isKeyWindow)")
        defer { dlog("updated hidden=\(window.isHidden) app ax hidden=\(appWindow?.accessibilityElementsHidden as Any) app hidden=\(appWindow?.isHidden as Any) windows=\(scene?.windows.map { "\(type(of: $0)) ax=\($0.accessibilityElementsHidden) h=\($0.isHidden)" } ?? [])") }
        if shown == .none {
            if !window.isHidden { uncover() }
        } else if window.isHidden {
            cover()
        } else {
            // When the app opens, its own window takes this role after the cover.
            if !window.isKeyWindow { window.makeKey() }
            // A button or a message came: VoiceOver has to find it.
            if shown != old && shown != .plain {
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            }
        }
    }

    private func cover() {
        let others = scene?.windows.filter { $0 !== window } ?? []
        silence(others)
        // No window can be above the keyboard, and it suggests names.
        field = nil
        for other in others {
            field = other.focusedField
            if field != nil { break }
        }
        selection = field?.selectedTextRange
        UIView.performWithoutAnimation { _ = field?.resignFirstResponder() }
        // Being the key window keeps a hardware keyboard away from the app.
        window.makeKeyAndVisible()
        UIAccessibility.post(notification: .screenChanged, argument: nil)
    }

    private func silence(_ windows: [UIWindow]) {
        for other in windows where other !== window && !other.accessibilityElementsHidden {
            other.accessibilityElementsHidden = true
            silencedWindows.append(other)
        }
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
    /// The text field being typed in, in this view. Each view is visited once: a
    /// lazy `compactMap` followed by `first` would double the work at each level.
    var focusedField: (UIView & UITextInput)? {
        if isFirstResponder, let field = self as? (UIView & UITextInput) { return field }
        for view in subviews {
            if let field = view.focusedField { return field }
        }
        return nil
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
