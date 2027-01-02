import XCTest

final class ActivityReturnTests: UITestCase {
    private func activities(_ app: XCUIApplication) {
        let tab = app.tabBars.buttons["Activités"]
        if tab.waitForExistence(timeout: 4) {
            tap(tab)
        } else {
            let item = element("section-activities", in: app)
            if !item.waitForExistence(timeout: 3) || !item.isHittable { openSidebar(app) }
            tap(item)
        }
    }

    private func back(_ app: XCUIApplication) {
        let back = app.navigationBars.buttons["Séquences"]
        if back.exists { tap(back) } else { tap(app.navigationBars.buttons.firstMatch) }
        XCTAssertTrue(app.buttons["sequences-current"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["planning-period"].exists)
    }

    private func firstOwner(_ app: XCUIApplication) -> XCUIElement {
        let first = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "fold-owner-")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        return app.buttons[first.identifier]
    }

    func testCollapseExpandAndBackToActivities() {
        let app = launch("-demo-planning", atHome: true)
        activities(app)
        let toggle = firstOwner(app)
        let owner = String(toggle.identifier.dropFirst("fold-owner-".count))
        let first = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "sequence-session-\(owner)-")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tap(toggle)
        XCTAssertTrue(first.waitForNonExistence(timeout: 5))
        tap(toggle)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        tap(first)
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        back(app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
    }

    func testFinishedLessonSurvivesBoardAndKeepsOtherOwnerFolded() {
        let app = launch("-demo-planning", "-demo-activity-history", atHome: true)
        activities(app)
        tap(app.buttons["sequences-finished"])
        let toggle = firstOwner(app)
        let owner = String(toggle.identifier.dropFirst("fold-owner-".count))
        let hidden = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "sequence-session-\(owner)-")).firstMatch
        XCTAssertTrue(hidden.waitForExistence(timeout: 8))
        tap(toggle)
        XCTAssertTrue(hidden.waitForNonExistence(timeout: 5))
        let third = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND identifier ENDSWITH %@", "sequence-session-", "-3")).firstMatch
        scroll(to: third, in: app)
        let lesson = app.buttons[third.identifier]
        tap(lesson)
        let day = app.staticTexts["plan-day"]
        XCTAssertTrue(day.waitForExistence(timeout: 10))
        let date = day.label
        let board = app.buttons["open-board"]
        scroll(to: board, in: app)
        tap(board)
        XCTAssertTrue(board.waitForNonExistence(timeout: 10))
        activities(app)
        XCTAssertTrue(day.waitForExistence(timeout: 10))
        XCTAssertEqual(day.label, date)
        back(app)
        XCTAssertTrue(lesson.waitForExistence(timeout: 8))
        XCTAssertTrue(toggle.exists)
        XCTAssertEqual(toggle.value as? String, "Replié")
        XCTAssertFalse(hidden.exists)
        capture("activites-retour-suivi")
    }
}
