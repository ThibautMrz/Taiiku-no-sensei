import XCTest

/// From the board to a grade, then the card of the student and the frameworks.
final class AssessmentTests: UITestCase {
    private func openSection(_ title: String, _ id: String, in app: XCUIApplication) {
        let tab = app.tabBars.buttons[title]
        if tab.waitForExistence(timeout: 5) { tab.tap() } else { tap(element("section-\(id)", in: app)) }
    }

    func testAssessFromTheField() {
        let app = launch("-demo-planning", atHome: true)
        openSection("Planning", "planning", in: app)
        tap(app.buttons["planning-session-2de 2-3"])
        tap(app.buttons["launch-session"])
        XCTAssertTrue(app.staticTexts["field-title"].waitForExistence(timeout: 10))
        capture("terrain-raccourcis")
        tap(app.buttons["field-assessment"])
        XCTAssertTrue(app.staticTexts["Volley-ball lycée"].waitForExistence(timeout: 10))
        capture("evaluation")
        tap(app.buttons["close-sheet"])
        XCTAssertTrue(app.buttons["close-sheet"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["field-title"].exists)
    }

    /// From the menu of the board: it is the sequence of the class shown.
    func testAssessFromTheMenuOfTheSequence() {
        let app = launch("-demo-planning")
        tap(element("tab-2de 2", in: app))
        capture("suivi-controles")
        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Évaluer"])
        XCTAssertTrue(app.staticTexts["Volley-ball lycée"].waitForExistence(timeout: 10))
        // With the count of its criteria: the board behind has the same name.
        let row = NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Élève G", "renseignés")
        XCTAssertTrue(app.buttons.matching(row).firstMatch.waitForExistence(timeout: 10))
        tap(app.buttons["close-sheet"])
        XCTAssertTrue(app.buttons["close-sheet"].waitForNonExistence(timeout: 10))
    }

    func testTheFrameworks() {
        let app = launch("-demo-planning", atHome: true)
        openSection("Plus", "more", in: app)
        capture("plus")
        tap(app.buttons["more-frameworks"])
        XCTAssertTrue(app.buttons["assessment-create-framework"].waitForExistence(timeout: 10))
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Volley-ball lycée")).firstMatch)
        XCTAssertTrue(app.staticTexts["Construire l’attaque"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Modifier le référentiel"].exists)
        capture("referentiel")
    }

    func testTheProgressOfAStudent() {
        let app = launch("-demo-planning")
        tap(element("tab-2de 2", in: app))
        tap(student("Élève G", in: app))
        tap(app.buttons["card-progress"])
        XCTAssertTrue(app.staticTexts["Note incomplète"].waitForExistence(timeout: 10))
        capture("progression")
        tap(app.staticTexts["Note incomplète"])
        XCTAssertTrue(app.staticTexts["Moyenne des niveaux renseignés"].waitForExistence(timeout: 10))
        capture("progression-courbe")
    }
}
