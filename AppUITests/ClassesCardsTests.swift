import XCTest

final class ClassesCardsTests: UITestCase {
    func testThreeBannersPreviewAndChooseBoard() {
        let app = launch("-demo-planning", "-demo-activity-history")
        tap(app.buttons["tab-2de 2"])
        for index in 0..<3 {
            let card = app.buttons["class-lessons-\(index)"]
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            XCTAssertTrue(card.isHittable)
            XCTAssertGreaterThanOrEqual(card.frame.height, minimumTarget)
        }
        let dates = app.staticTexts["sequence-dates"]
        XCTAssertTrue(dates.waitForExistence(timeout: 10))
        let current = dates.label
        let first = app.staticTexts["other-dates-0"].label
        let second = app.staticTexts["other-dates-1"].label
        for period in [first, second, current] {
            XCTAssertEqual(period.components(separatedBy: " – ").count, 2)
        }
        XCTAssertEqual(Set([first, second, current]).count, 3)
        capture("classe-trois-sequences")

        tap(app.buttons["class-lessons-2"])
        let goal = app.staticTexts["lesson-goal-3"]
        scroll(to: goal, in: app)
        XCTAssertTrue(goal.waitForExistence(timeout: 10))
        XCTAssertTrue(goal.label.contains("Construire l’attaque"))
        XCTAssertEqual(app.staticTexts["lesson-number-3"].label, "Leçon 3")
        XCTAssertTrue(app.staticTexts["lesson-day-3"].label.contains("15 décembre"))
        capture("classe-deroule")
        tap(app.buttons["close-class-lessons"])
        XCTAssertTrue(goal.waitForNonExistence(timeout: 10))
        XCTAssertEqual(dates.label, current)

        tap(app.buttons["class-lessons-0"])
        XCTAssertTrue(app.staticTexts["lesson-goal-1"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["lesson-goal-1"].label, "Objectif à préciser")
        tap(app.buttons["class-show-board"])
        XCTAssertTrue(app.buttons["class-show-board"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(dates.label, first)
        XCTAssertTrue(app.buttons["sequence-menu"].isHittable)
    }
}
