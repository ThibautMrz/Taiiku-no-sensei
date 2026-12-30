import XCTest

/// Launching and capturing, shared by the UI tests.
@MainActor
class UITestCase: XCTestCase {
    /// Today for the demo data, a Tuesday. Never the real day: from 1 to 15 August,
    /// the sessions of the demo would be in two school years.
    private static let demoDay = DateComponents(year: 2026, month: 12, day: 15)

    var today: Date {
        var noon = Self.demoDay
        noon.hour = 12
        return Calendar(identifier: .gregorian).date(from: noon) ?? .distantPast
    }

    /// 44 points, less the rounding of a frame read as 43.99999999999997.
    let minimumTarget: CGFloat = 43.99

    /// Launches the app, in landscape on iPad. It opens on the classes, or at home
    /// as for the teacher when `atHome` is true.
    func launch(_ arguments: String..., atHome: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let app = XCUIApplication()
        let day = Self.demoDay
        app.launchArguments =
            arguments + ["-demo-today", "\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"]
            + (atHome ? [] : ["-open-classes"])
        app.launch()
        return app
    }

    /// Waits for the element, then taps it.
    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element) is missing", file: file, line: line)
        element.tap()
    }

    /// A form does not build the rows under its lower edge: it has to be scrolled to them.
    func scroll(to element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
    }

    var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    /// Any element with this identifier. Prefer a typed query when the type is known: over
    /// a sheet with a keyboard, this one takes up to 30 seconds on a busy Mac, then fails.
    func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    /// The name of a student, on the board or in a list. It opens their card.
    func student(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons["student-\(name)"]
    }

    /// The same, once its label tells this state: "dispensé" or "archivé".
    func student(_ name: String, _ state: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(
            NSPredicate(format: "identifier == %@ AND label CONTAINS %@", "student-\(name)", state)
        ).firstMatch
    }

    /// The button of the system has another name from one version to the next. It
    /// is the only one on the left of the bar.
    func openSidebar(_ app: XCUIApplication) {
        let button = app.navigationBars.buttons.allElementsBoundByIndex.first {
            $0.isHittable && $0.frame.minX < 60
        }
        XCTAssertNotNil(button, "No button brings the sidebar back")
        button?.tap()
    }

    /// The row holds the switch itself, and a tap in its middle does nothing.
    func flipSwitch(_ setting: XCUIElement) {
        XCTAssertTrue(setting.waitForExistence(timeout: 10))
        let inner = setting.switches.firstMatch
        (inner.exists ? inner : setting).tap()
    }

    /// Goes to the home screen, and waits until the app has really left.
    func leave(_ app: XCUIApplication) {
        XCUIDevice.shared.press(.home)
        // A slow simulator once took more than 10 seconds to tell it. The state changes
        // only while something waits for it, never during a plain sleep.
        var hasLeft: Bool { [.runningBackground, .runningBackgroundSuspended].contains(app.state) }
        for _ in 0..<15 where !hasLeft { _ = app.wait(for: .runningBackground, timeout: 2) }
        XCTAssertTrue(hasLeft, "app state: \(app.state.rawValue)")
    }

    /// The first time, a new simulator covers the keyboard with a tip in English.
    func closeKeyboardTip(_ app: XCUIApplication) {
        let button = app.buttons["Continue"]
        if button.waitForExistence(timeout: 2) {
            button.tap()
        }
    }

    /// Adds a screenshot to the test result. CI extracts it under this name.
    func capture(_ name: String) {
        let attachment = XCTAttachment(image: upright(XCUIScreen.main.screenshot().image))
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// In landscape the screen is captured sideways: the pixels stay in
    /// portrait and the PNG loses the orientation. Draws the picture as seen.
    private func upright(_ image: UIImage) -> UIImage {
        var source = image
        if XCUIDevice.shared.orientation == .landscapeLeft,
            source.size.height > source.size.width,
            let pixels = source.cgImage
        {
            source = UIImage(cgImage: pixels, scale: source.scale, orientation: .left)
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = source.scale
        return UIGraphicsImageRenderer(size: source.size, format: format).image { _ in
            source.draw(at: .zero)
        }
    }
}
