import XCTest

/// Launching and capturing, shared by the UI tests.
@MainActor
class UITestCase: XCTestCase {
    /// Launches the app, in landscape on iPad.
    func launch(_ arguments: String...) -> XCUIApplication {
        continueAfterFailure = false
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        XCUIDevice.shared.orientation = isPad ? .landscapeLeft : .portrait
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        return app
    }

    /// Waits for the element, then taps it.
    func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: 10), "\(element) is missing", file: file, line: line)
        element.tap()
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
