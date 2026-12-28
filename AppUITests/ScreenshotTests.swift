import XCTest

final class ScreenshotTests: UITestCase {
    func testClasses() {
        let app = launch("-demo")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        XCTAssertTrue(student("Élève A", in: app).exists)
        capture("classes")
    }

    func testClassesInDarkMode() {
        let app = launch("-demo", "-dark")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        capture("classes-sombre")
    }

    func testClassesWithLargeText() {
        let app = launch(
            "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")

        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        capture("classes-grand-texte")
    }
}
