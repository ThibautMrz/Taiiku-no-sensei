import XCTest

/// A session on the field, on Tuesday 15 December: timer, teams and report.
final class FieldTests: UITestCase {
    private func openVolley(_ app: XCUIApplication) {
        let tab = app.tabBars.buttons["Planning"]
        if tab.waitForExistence(timeout: 5) { tab.tap() } else { tap(element("section-planning", in: app)) }
        tap(app.buttons["planning-session-2de 2-3"])
    }

    func testAWholeSession() {
        let app = launch("-demo-planning", atHome: true)
        openVolley(app)
        tap(app.buttons["launch-session"])

        let title = app.staticTexts["field-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "Échauffement collectif")
        tap(app.buttons["next-phase"])
        // By its label: the plan of the session, under this screen, has the same titles.
        let second = NSPredicate(format: "label == %@", "Passe et manchette")
        XCTAssertTrue(app.staticTexts.matching(identifier: "field-title").matching(second).firstMatch.waitForExistence(timeout: 10))
        tap(app.buttons["pause-field"])
        XCTAssertTrue(app.staticTexts["En pause"].waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(app.buttons["pause-field"].frame.height, minimumTarget)
        capture("terrain")

        tap(app.buttons["field-teams"])
        tap(app.buttons["draw-teams"])
        XCTAssertEqual(app.staticTexts["team-sizes"].label, "2 équipes de 2 et 2 équipes de 1")
        capture("terrain-equipes")
        tap(app.buttons["save-teams"])
        XCTAssertTrue(app.buttons["save-teams"].waitForNonExistence(timeout: 10))

        tap(app.buttons["reduce-field"])
        XCTAssertTrue(app.buttons["field-bar"].waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(app.buttons["field-bar"].frame.height, minimumTarget)
        capture("terrain-reprendre")
        tap(app.buttons["field-bar"])
        XCTAssertTrue(app.staticTexts["En pause"].waitForExistence(timeout: 10))

        tap(app.buttons["end-session"])
        tap(app.alerts.buttons["confirm-end"].firstMatch)
        tap(app.buttons["outcome-progressing"])
        XCTAssertTrue(app.staticTexts["report-attendance"].label.contains("à valider"))
        let followUp = app.textFields["report-follow-up"]
        scroll(to: followUp, in: app)
        tap(followUp)
        followUp.typeText("Le service")
        closeKeyboardTip(app)
        capture("terrain-bilan")
        tap(app.buttons["save-report"])
        XCTAssertTrue(app.buttons["reduce-field"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.buttons["field-bar"].exists)
    }

    /// The timer goes on while the app is closed.
    func testTheSessionIsStillUnderWayAfterARelaunch() {
        let app = launch("-demo-planning", atHome: true)
        openVolley(app)
        tap(app.buttons["launch-session"])
        XCTAssertTrue(app.staticTexts["field-time"].waitForExistence(timeout: 10))
        app.terminate()

        let again = launch("-demo-keep", atHome: true)
        tap(again.buttons["field-bar"])
        XCTAssertTrue(again.staticTexts["Échauffement collectif"].waitForExistence(timeout: 10))
    }
}
