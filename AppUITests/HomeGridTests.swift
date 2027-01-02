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
