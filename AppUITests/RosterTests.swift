import XCTest

final class RosterTests: UITestCase {
    func testCreateClassWithPastedList() {
        let app = launch("-demo-empty")

        XCTAssertTrue(app.staticTexts["Taiiku no Sensei"].waitForExistence(timeout: 10))
        capture("accueil-vide")

        tap(app.buttons["create-first-class"])
        tap(app.textFields["class-name"])
        app.textFields["class-name"].typeText("2de 9")
        capture("classe-editeur")
        tap(app.buttons["save-class"])

        tap(app.buttons["paste-list"])
        tap(app.textViews["import-text"])
        app.textViews["import-text"].typeText("Élève A\nÉlève B\nÉlève A")
        XCTAssertEqual(app.staticTexts["import-count"].label, "3 élèves")
        XCTAssertTrue(app.staticTexts["Deux élèves ont le même nom"].exists)
        capture("classe-import")
        tap(app.buttons["import-confirm"])

        XCTAssertTrue(app.buttons["tab-2de 9"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["student-Élève B"].waitForExistence(timeout: 10))
        capture("classe-liste")
    }

    func testDeleteClassAsksFirst() {
        let app = launch("-demo")
        let question = "Supprimer la classe et toutes les données de ses élèves ?"

        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer la classe"])
        XCTAssertTrue(app.alerts.staticTexts[question].waitForExistence(timeout: 10))
        capture("classe-suppression")
        tap(app.alerts.buttons["Annuler"])
        XCTAssertTrue(app.buttons["tab-2de 4"].exists)

        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer la classe"])
        tap(app.alerts.buttons["Supprimer"])
        // "Élève AC" is the first of the other class, shown once this one is gone.
        XCTAssertTrue(app.staticTexts["student-Élève AC"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-2de 4"].exists)
        // The group keeps the students of the other class only.
        tap(app.buttons["tab-Groupe badminton"])
        XCTAssertTrue(app.staticTexts["student-Élève AC"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["student-Élève W"].exists)
    }

    func testCreateGroup() {
        let app = launch("-demo")

        tap(app.buttons["tab-Groupe badminton"])
        XCTAssertTrue(app.staticTexts["student-Élève W"].waitForExistence(timeout: 10))
        capture("groupe-deux-classes")

        tap(app.buttons["add-menu"])
        tap(app.buttons["Nouveau groupe"])
        tap(app.textFields["group-name"])
        // The return key closes the keyboard, which would hide the students.
        app.textFields["group-name"].typeText("Escalade\n")
        tap(app.buttons["member-Élève A"])
        tap(app.buttons["member-Élève B"])
        capture("groupe-editeur")
        tap(app.buttons["save-group"])

        XCTAssertTrue(app.buttons["tab-Escalade"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["student-Élève B"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["student-Élève C"].exists)
        capture("groupe-liste")
    }

    func testArchiveAndRestore() {
        let app = launch("-demo")

        tap(app.buttons["tab-Tle 6"])
        tap(app.buttons["more-menu"])
        tap(app.buttons["Archiver la classe"])

        tap(app.buttons["student-menu-Élève A"])
        tap(app.buttons["Archiver"])
        XCTAssertTrue(app.staticTexts["student-Élève B"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["student-Élève A"].exists)
        XCTAssertFalse(app.buttons["tab-Tle 6"].exists)

        tap(app.buttons["more-menu"])
        tap(app.buttons["Archives"])
        XCTAssertTrue(app.buttons["restore-Tle 6"].waitForExistence(timeout: 10))
        capture("archives")
        tap(app.buttons["restore-Élève A"])
        tap(app.buttons["restore-Tle 6"])
        tap(app.buttons["close-archives"])

        XCTAssertTrue(app.staticTexts["student-Élève A"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-Tle 6"].exists)
    }
}
