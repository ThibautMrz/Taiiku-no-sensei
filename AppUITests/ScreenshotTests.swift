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
