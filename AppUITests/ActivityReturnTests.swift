import XCTest

final class ActivityReturnTests: UITestCase {
    func testCollapseExpandAndBackToActivities() {
        let app = launch("-demo-planning", atHome: true)
        let tab = app.tabBars.buttons["Activités"]
        if tab.waitForExistence(timeout: 4) {
            tap(tab)
        } else {
            tap(element("section-activities", in: app))
        }
        let filter = app.buttons["sequences-current"]
        XCTAssertTrue(filter.waitForExistence(timeout: 10))
        let toggle = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "fold-lessons-")).firstMatch
        guard toggle.waitForExistence(timeout: 10) else { return XCTFail("Aucune séquence") }
        let title = String(toggle.identifier.dropFirst("fold-lessons-".count))
        let first = app.buttons["sequence-session-\(title)-1"]
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tap(toggle)
        XCTAssertTrue(first.waitForNonExistence(timeout: 5))
        tap(toggle)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        tap(first)
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        let back = app.navigationBars.buttons["Séquences"]
        if back.exists { tap(back) } else { tap(app.navigationBars.buttons.firstMatch) }
        XCTAssertTrue(filter.waitForExistence(timeout: 10))
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["planning-period"].exists)
        capture("activites-retour")
    }
}
