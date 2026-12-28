import Foundation
import Testing
import UIKit

@testable import Sensei

/// The window that hides the app, in the scene of the app under test.
@MainActor
struct LockCoverTests {
    private let scene: UIWindowScene
    private let appWindow: UIWindow
    private let field = UITextField(frame: CGRect(x: 0, y: 0, width: 200, height: 44))
    private let lock: AppLock

    init() throws {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        scene = try #require(scenes.first)
        appWindow = UIWindow(windowScene: scene)
        let defaults = try #require(UserDefaults(suiteName: "LockCoverTests-\(UUID().uuidString)"))
        defaults.set(true, forKey: "lock")
        lock = AppLock(
            authenticator: DemoAuthenticator(["-auth-ok"], delay: .zero), defaults: defaults, key: "lock")
    }

    /// Shows a sheet with a text field in the window of the app.
    private func showSheet() {
        appWindow.rootViewController = UIViewController()
        appWindow.makeKeyAndVisible()
        let sheet = UIViewController()
        sheet.view.addSubview(field)
        appWindow.rootViewController?.present(sheet, animated: false)
        field.text = "Élève A"
    }

    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<100 where !isDone() { try await Task.sleep(for: .milliseconds(50)) }
        #expect(isDone())
    }

    @Test func itHidesTheSheetsAndTheKeyboardThenGivesThemBack() async throws {
        showSheet()
        defer { appWindow.isHidden = true }
        let cover = LockCover(lock: lock, over: appWindow, in: scene)
        defer { cover.window.isHidden = true }
        cover.change(to: .active)
        try await wait { cover.window.isHidden }
        #expect(!lock.isLocked)
        #expect(!appWindow.accessibilityElementsHidden)
        try await wait { field.becomeFirstResponder() }

        // Covered at once: the picture for the app switcher does not wait.
        cover.change(to: .inactive)
        #expect(!cover.window.isHidden)
        #expect(cover.window.windowLevel.rawValue > UIWindow.Level.alert.rawValue)
        #expect(cover.window.isKeyWindow)
        #expect(cover.window.backgroundColor?.cgColor.alpha == 1)
        #expect(cover.window.accessibilityViewIsModal)
        #expect(appWindow.accessibilityElementsHidden)
        #expect(!field.isFirstResponder)

        cover.change(to: .active)
        #expect(cover.window.isHidden)
        #expect(!appWindow.accessibilityElementsHidden)
        #expect(field.isFirstResponder)
        #expect(field.text == "Élève A")

        cover.change(to: .background)
        #expect(lock.isLocked)
        #expect(!cover.window.isHidden)
        cover.change(to: .active)
        #expect(!cover.window.isHidden)
        try await wait { cover.window.isHidden }
        #expect(field.isFirstResponder)
        #expect(field.text == "Élève A")
        #expect(appWindow.rootViewController?.presentedViewController != nil)
    }

    /// Counts how many times it is asked if it has the focus.
    private final class CountingView: UIView {
        static var visits = 0
        override var isFirstResponder: Bool {
            Self.visits += 1
            return super.isFirstResponder
        }
    }

    /// SwiftUI nests dozens of views. A search that doubles its work at each level
    /// freezes the app.
    @Test func aDeepFieldIsFoundInOneVisitOfEachView() async throws {
        let depth = 30
        let root = CountingView()
        var deepest: UIView = root
        for _ in 1..<depth {
            let view = CountingView()
            deepest.addSubview(view)
            deepest = view
        }
        deepest.addSubview(field)
        appWindow.rootViewController = UIViewController()
        appWindow.rootViewController?.view.addSubview(root)
        appWindow.makeKeyAndVisible()
        defer { appWindow.isHidden = true }
        try await wait { field.becomeFirstResponder() }

        CountingView.visits = 0
        #expect(appWindow.focusedField === field)
        #expect(CountingView.visits == depth)
    }

    @Test func aWindowThatAppearsUnderTheCoverIsSilencedToo() async throws {
        showSheet()
        defer { appWindow.isHidden = true }
        let cover = LockCover(lock: lock, over: appWindow, in: scene)
        defer { cover.window.isHidden = true }
        cover.change(to: .active)
        try await wait { cover.window.isHidden }
        cover.change(to: .inactive)

        let late = UIWindow(windowScene: scene)
        defer { late.isHidden = true }
        late.isHidden = false
        #expect(late.accessibilityElementsHidden)
        #expect(!cover.window.accessibilityElementsHidden)
        cover.change(to: .active)
        #expect(!late.accessibilityElementsHidden)
    }

    @Test func aRemovedCoverStaysAway() async throws {
        showSheet()
        defer { appWindow.isHidden = true }
        let cover = LockCover(lock: lock, over: appWindow, in: scene)
        #expect(!cover.window.isHidden)
        cover.remove()
        #expect(cover.window.isHidden)
        #expect(!appWindow.accessibilityElementsHidden)
        cover.change(to: .background)
        #expect(cover.window.isHidden)
    }
}
