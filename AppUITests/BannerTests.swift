import XCTest

/// The photos behind the titles. They are hidden from VoiceOver, and so from these
/// tests: the choice of the photo is tested in Core, and the captures show it.
final class BannerTests: UITestCase {
    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    func testHomeAndBoard() {
        captureHomeAndBoard("") { self.launch("-demo", atHome: $0) }
    }

    func testHomeAndBoardInDarkMode() {
        captureHomeAndBoard("-sombre") { self.launch("-demo", "-dark", atHome: $0) }
    }

    func testWithLargeText() {
        captureHomeAndBoard("-tres-grand-texte") {
            self.launch(
                "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
                atHome: $0)
        }
    }

    /// Dance, step and an activity without a photo, from the sheet to the board.
    func testTheBannerFollowsTheActivity() {
        let app = launch("-demo")
        let activity = app.staticTexts["sequence-activity"]

        for (tab, name, capture) in [("tab-Tle 6", "Danse", "danse"), ("tab-Groupe badminton", "Step", "step")] {
            tap(app.buttons[tab])
            tap(app.buttons["new-sequence"])
            let field = app.textFields["sequence-activity-field"]
            tap(field)
            field.typeText(name)
            closeKeyboardTip(app)
            // Above the keyboard, with the banner.
            XCTAssertTrue(field.isHittable)
            self.capture("banniere-feuille-\(capture)")
            field.typeText("\n")
            tap(app.buttons["save-sequence"])
            XCTAssertTrue(activity.waitForExistence(timeout: 10))
            XCTAssertEqual(activity.label, name)
            XCTAssertGreaterThanOrEqual(app.buttons["sequence-menu"].frame.height, minimumTarget)
            self.capture("banniere-suivi-\(capture)")
        }

        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Modifier la séquence"])
        let field = app.textFields["sequence-activity-field"]
        tap(field)
        field.typeText(" ")
        XCTAssertTrue(field.isHittable)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5))
        field.typeText("Ultimate\n")
        capture("banniere-feuille-inconnue")
        tap(app.buttons["save-sequence"])
        XCTAssertTrue(app.buttons["save-sequence"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(activity.label, "Ultimate")
        capture("banniere-suivi-inconnue")
    }

    func testEveryBanner() {
        let app = launch("-demo", "-demo-banners")

        XCTAssertTrue(app.staticTexts["banner-Volley-ball"].waitForExistence(timeout: 10))
        capture("bannieres-toutes")
    }

    // MARK: Steps

    /// `launch` opens the app at home when it is given true.
    private func captureHomeAndBoard(_ suffix: String, launch: (Bool) -> XCUIApplication) {
        let home = launch(true)
        XCTAssertTrue(home.staticTexts["home-title"].waitForExistence(timeout: 10))
        captureBothWays("banniere-accueil", suffix)

        let board = launch(false)
        XCTAssertTrue(board.staticTexts["sequence-activity"].waitForExistence(timeout: 10))
        XCTAssertEqual(board.staticTexts["sequence-activity"].label, "Badminton")
        captureBothWays("banniere-suivi", suffix)
    }

    private func captureBothWays(_ name: String, _ suffix: String) {
        for (orientation, word) in [(UIDeviceOrientation.portrait, "portrait"), (.landscapeLeft, "paysage")] {
            XCUIDevice.shared.orientation = orientation
            // The time to turn.
            Thread.sleep(forTimeInterval: 2)
            capture("\(name)-\(word)\(suffix)")
        }
    }
}
