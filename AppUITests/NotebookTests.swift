import XCTest

final class NotebookTests: UITestCase {
    private func showLesson(in app: XCUIApplication, dark: Bool = false) -> Bool {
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
        let button = app.buttons["session-notebook"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        scroll(to: button, in: app)
        XCTAssertTrue(button.isHittable)
        let launch = app.buttons["launch-session"]
        XCTAssertTrue(launch.waitForExistence(timeout: 10))
        XCTAssertTrue(launch.isHittable)
        XCTAssertFalse(button.frame.intersects(launch.frame))
        if compact {
            let tabs = app.tabBars.buttons
            for name in ["Accueil", "Planning", "Classes", "Activités", "Plus"] {
                let item = tabs[name]
                XCTAssertTrue(item.isHittable)
                XCTAssertFalse(button.frame.intersects(item.frame))
            }
        }
        capture(dark ? "carnet-acces-sombre" : "carnet-acces")
        return compact
    }

    func testSessionCommandsRemainTouchable() {
        let app = launch("-demo-planning", "-demo-activity-history", atHome: true)
        let compact = showLesson(in: app)
        if compact {
            let tabs = app.tabBars.buttons
            for name in ["Accueil", "Planning", "Classes", "Plus"] {
                let item = tabs[name]
                tap(item)
                XCTAssertTrue(item.isSelected)
                XCTAssertFalse(app.buttons["notebook-close"].exists)
                tap(tabs["Activités"])
                XCTAssertTrue(tabs["Activités"].isSelected)
                XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
            }
        }
        let launch = app.buttons["launch-session"]
        tap(launch)
        XCTAssertTrue(app.staticTexts["field-title"].waitForExistence(timeout: 10))
    }

    func testPaperInDarkMode() {
        let app = launch("-demo-planning", "-demo-activity-history", "-dark", atHome: true)
        _ = showLesson(in: app, dark: true)
        tap(app.buttons["session-notebook"])
        let canvas = element("notebook-canvas", in: app)
        XCTAssertTrue(canvas.waitForExistence(timeout: 10))
        if isPad {
            let finger = app.switches["notebook-finger"]
            if finger.value as? String != "1" { flipSwitch(finger) }
        }
        let start = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.15))
        let end = canvas.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.2))
        start.press(forDuration: 0.15, thenDragTo: end)
        let saved = element("notebook-saved", in: app)
        XCTAssertTrue(saved.waitForExistence(timeout: 10))
        tap(app.buttons["notebook-undo"])
        XCTAssertTrue(saved.waitForNonExistence(timeout: 10))
        // Wait until the empty drawing actually saved, not merely until debounce started.
        XCTAssertTrue(element("notebook-empty", in: app).waitForExistence(timeout: 10))
        tap(app.buttons["notebook-redo"])
        XCTAssertTrue(saved.waitForExistence(timeout: 10))
        tap(app.buttons["notebook-close"])
        tap(app.buttons["session-notebook"])
        XCTAssertTrue(element("notebook-saved", in: app).waitForExistence(timeout: 10))
        capture("carnet-dessin-sombre")
    }

    func testPastLessonAndIndexOpenTheSamePage() {
        let app = launch("-demo-planning", "-demo-activity-history", atHome: true)
        let compact = showLesson(in: app)
        let open = app.buttons["session-notebook"]
        let close = app.buttons["notebook-close"]
        let editor = app.textViews["notebook-text"]
        tap(open)
        tap(editor)
        closeKeyboardTip(app)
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
        XCTAssertTrue(element("notebook-class", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(element("notebook-activity", in: app).exists)
        tap(app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@", "notebook-entry-")).firstMatch)
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        XCTAssertEqual(editor.value as? String, "Rotation du groupe")
    }
}
