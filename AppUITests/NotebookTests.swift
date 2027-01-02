import XCTest

final class NotebookTests: UITestCase {
    func testPastLessonAndIndexOpenTheSamePage() {
        let app = launch("-demo-planning", "-demo-activity-history", atHome: true)
        let tab = app.tabBars.buttons["Activités"]
        let compact = tab.waitForExistence(timeout: 4)
        if compact {
            tap(tab)
        } else {
            let item = element("section-activities", in: app)
            if !item.waitForExistence(timeout: 3) || !item.isHittable { openSidebar(app) }
            tap(item)
        }
        tap(app.buttons["sequences-finished"])
        let lesson = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "sequence-session-")).firstMatch
        tap(lesson)
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        let open = app.buttons["session-notebook"]
        let close = app.buttons["notebook-close"]
        let editor = app.textViews["notebook-text"]
        tap(open)
        tap(editor)
        editor.typeText("Rotation du groupe")
        tap(close)
        tap(open)
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, "Rotation du groupe")
        tap(close)
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        let index = element("section-notebook", in: app)
        if compact {
            tap(app.tabBars.buttons["Plus"])
        } else if !index.exists || !index.isHittable {
            openSidebar(app)
        }
        tap(index)
        tap(app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "notebook-entry-")).firstMatch)
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, "Rotation du groupe")
    }
}
