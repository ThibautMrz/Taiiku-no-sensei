import XCTest

final class HomeGridTests: UITestCase {
    func testOpeningTheLessonAtHome() {
        let app = launch("-demo-planning", atHome: true)
        let lesson = app.buttons["home-grid-2de 2-3"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 20))
        XCTAssertTrue(lesson.label.contains("14 h – 15 h 50"))
        XCTAssertTrue(lesson.label.contains("Gymnase A"))
        XCTAssertTrue(lesson.label.contains("Volley-ball"))
        XCTAssertGreaterThanOrEqual(lesson.frame.height, minimumTarget)
        scroll(to: lesson, in: app)
        capture("accueil-emploi-du-temps")
        tap(lesson)
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["planning-period"].exists)
        let day = app.staticTexts["plan-day"].label
        let board = app.buttons["open-board"]
        scroll(to: board, in: app)
        tap(board)
        XCTAssertTrue(board.waitForNonExistence(timeout: 10))
        if isPad {
            let item = element("section-home", in: app)
            if !item.exists || !item.isHittable { openSidebar(app) }
            tap(item)
        } else {
            tap(app.tabBars.buttons["Accueil"])
        }
        // iPhone keeps the list at “Ouvrir le suivi”. Its header can be
        // unloaded, even though the same preparation has reopened.
        for _ in 0..<4 where !app.staticTexts["plan-day"].exists { app.swipeDown() }
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["plan-day"].label, day)
        XCTAssertTrue(app.staticTexts["plan-time"].label.contains("14 h – 15 h 50"))
        let back = app.navigationBars.buttons["Accueil"]
        tap(back.exists ? back : app.navigationBars.buttons.firstMatch)
        XCTAssertTrue(lesson.waitForExistence(timeout: 10))
    }

    func testPaletteAndLogoPickerEntry() {
        let app = launch("-demo-planning", atHome: true)
        tap(app.buttons["home-style"])
        let forest = app.buttons["home-palette-Forêt"]
        tap(forest)
        tap(app.buttons["home-style-done"])
        tap(app.buttons["home-style"])
        XCTAssertTrue(forest.waitForExistence(timeout: 10))
        XCTAssertTrue(forest.isSelected)
        XCTAssertTrue(app.buttons["home-style-import"].exists)
        tap(app.buttons["home-palette-Lagon"])
        tap(app.buttons["home-style-done"])
    }
}
