import XCTest

final class ScreenshotTests: UITestCase {
    func testHome() {
        let app = launch("-demo")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["student-Élève A"].exists)
        capture("accueil")
    }

    func testHomeInDarkMode() {
        let app = launch("-demo", "-dark")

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
