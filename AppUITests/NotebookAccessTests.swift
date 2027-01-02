import XCTest

/// Check the same lesson in two navigation stacks, and an older one in the same class.
final class NotebookAccessTests: UITestCase {
    func testHomeAndClassShareOnlyTheSelectedLesson() {
        let app = launch("-demo-planning", "-demo-activity-history", atHome: true)
        let lesson = app.buttons["home-grid-2de 2-3"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 20))
        scroll(to: lesson, in: app)
        tap(lesson)
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        let book = app.buttons["session-notebook"]
        let close = app.buttons["notebook-close"]
        let text = app.textViews["notebook-text"]
        let launchButton = app.buttons["launch-session"]
        XCTAssertTrue(launchButton.waitForExistence(timeout: 10))
        XCTAssertTrue(launchButton.isHittable)
        scroll(to: book, in: app)
        XCTAssertTrue(book.waitForExistence(timeout: 10))
        XCTAssertTrue(book.isHittable)
        XCTAssertTrue(launchButton.isHittable)
        XCTAssertFalse(book.frame.intersects(launchButton.frame))
        if !isPad {
            for name in ["Accueil", "Planning", "Classes", "Activités", "Plus"] {
                let button = app.tabBars.buttons[name]
                XCTAssertTrue(button.exists, name)
                XCTAssertTrue(button.isHittable, button.label)
                XCTAssertFalse(book.frame.intersects(button.frame), button.label)
            }
        }
        capture("accueil-acces-carnet")
        tap(book)
        tap(text)
        let note = "Exercice de rotation"
        text.typeText(note)
        tap(close)
        XCTAssertTrue(book.waitForExistence(timeout: 10))

        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        let tab = app.tabBars.buttons["Classes"]
        if !isPad {
            tap(tab)
            tap(app.buttons["tab-2de 2"])
        } else {
            let item = element("section-classes", in: app)
            if !item.exists || !item.isHittable { openSidebar(app) }
            tap(item)
            tap(app.buttons["tab-2de 2"])
        }
        let current = app.buttons["class-lessons-2"]
        tap(current)
        let third = app.buttons["lesson-notebook-3"]
        scroll(to: third, in: app)
        tap(third)
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertEqual(text.value as? String, note)
        tap(close)
        tap(app.buttons["close-class-lessons"])

        // Same class, same activity, same number, different session ID.
        tap(app.buttons["class-lessons-0"])
        scroll(to: third, in: app)
        tap(third)
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertNotEqual(text.value as? String, note)
        tap(text)
        text.typeText("Observation ancienne")
        tap(close)
        tap(third)
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertEqual(text.value as? String, "Observation ancienne")
        tap(close)
    }
}
