import XCTest

@MainActor
final class ScreenshotTests: XCTestCase {
    func testHome() {
        let app = launch("-demo")

        XCTAssertTrue(app.staticTexts["Taiiku no Sensei"].waitForExistence(timeout: 10))
        capture("accueil")
    }

    /// Launches the app, in landscape on iPad.
    private func launch(_ arguments: String...) -> XCUIApplication {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    /// Adds a screenshot to the test result. CI extracts it under this name.
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
