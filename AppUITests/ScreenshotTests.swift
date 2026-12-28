import XCTest

final class ScreenshotTests: UITestCase {
    func testHome() {
        let app = launch("-demo")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["student-Élève A"].exists)
        capture("accueil")
    }

    func testHomeInDarkMode() {
        // Set before the launch: a change while running is not in the capture.
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        let app = launch("-demo")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        capture("accueil-sombre")
    }

    func testHomeWithLargeText() {
        let app = launch(
            "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        capture("accueil-grand-texte")
    }
}
