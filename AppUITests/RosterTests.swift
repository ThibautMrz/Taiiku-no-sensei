import XCTest

final class RosterTests: UITestCase {
    func testCreateClassWithPastedList() {
        let app = launch("-demo-empty")

        XCTAssertTrue(app.staticTexts["Taiiku no Sensei"].waitForExistence(timeout: 10))
        capture("accueil-vide")

        tap(app.buttons["create-first-class"])
        tap(app.textFields["class-name"])
        app.textFields["class-name"].typeText("2de 9")
        closeKeyboardTip(app)
        capture("classe-editeur")
        tap(app.buttons["save-class"])

        XCTAssertTrue(app.buttons["add-student"].waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(app.buttons["add-student"].frame.height, 44)
        XCTAssertGreaterThanOrEqual(app.buttons["tab-2de 9"].frame.height, 44)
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
        XCTAssertTrue(app.alerts.staticTexts["2de 4"].exists)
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

    func testRenamingTheClassShownKeepsItOnScreen() {
        let app = launch("-demo")

        // Without a tap on its tab: it is shown because it comes first.
        tap(app.buttons["more-menu"])
        tap(app.buttons["Modifier la classe"])
        let field = app.textFields["class-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        // At the end of the field, to put the cursor after the name.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 5) + "Tle 9")
        closeKeyboardTip(app)
        tap(app.buttons["save-class"])

        // "Tle 9" now sorts after "Tle 6".
        XCTAssertTrue(app.buttons["tab-Tle 9"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-Tle 9"].isSelected)
        XCTAssertTrue(app.staticTexts["student-Élève A"].exists)
    }

    func testDeleteGroupKeepsItsStudents() {
        let app = launch("-demo")

        tap(app.buttons["tab-Groupe badminton"])
        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer le groupe"])
        let question = "Supprimer le groupe, ses séquences et son suivi ?"
        XCTAssertTrue(app.alerts.staticTexts[question].waitForExistence(timeout: 10))
        XCTAssertTrue(app.alerts.staticTexts["Groupe badminton"].exists)
        capture("groupe-suppression")
        tap(app.alerts.buttons["Supprimer"])

        // "Élève AA" and "Élève AC" were members.
        XCTAssertTrue(app.staticTexts["student-Élève AA"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-Groupe badminton"].exists)
        tap(app.buttons["tab-Tle 6"])
        XCTAssertTrue(app.staticTexts["student-Élève AC"].waitForExistence(timeout: 10))
    }

    func testFailedSaveIsToldAndKeepsTheClassShown() {
        let app = launch("-demo", "-fail-saves")
        let failure = app.alerts.staticTexts["L'enregistrement a échoué. Réessaie."]
        tap(app.buttons["tab-Tle 6"])

        // From the two buttons of the deletion alert, then from the menu.
        for button in ["Supprimer", "Archiver plutôt"] {
            tap(app.buttons["more-menu"])
            tap(app.buttons["Supprimer la classe"])
            tap(app.alerts.buttons[button])
            XCTAssertTrue(failure.waitForExistence(timeout: 10), "No error after \(button)")
            tap(app.alerts.buttons["OK"])
            XCTAssertTrue(app.buttons["tab-Tle 6"].isSelected)
        }
        tap(app.buttons["more-menu"])
        tap(app.buttons["Archiver la classe"])
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        capture("erreur-enregistrement")
        tap(app.alerts.buttons["OK"])
        XCTAssertTrue(app.buttons["tab-Tle 6"].isSelected)
    }

    func testCreateGroup() {
        let app = launch("-demo")

        tap(app.buttons["tab-Groupe badminton"])
        XCTAssertTrue(app.staticTexts["student-Élève AA"].waitForExistence(timeout: 10))
        // On iPhone "Élève W", the ninth row, is below the screen.
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["student-Élève W"].waitForExistence(timeout: 10))
        capture("groupe-deux-classes")

        // The members are already ticked when the group is edited.
        tap(app.buttons["more-menu"])
        tap(app.buttons["Modifier le groupe"])
        XCTAssertTrue(app.staticTexts["12 élèves dans ce groupe"].waitForExistence(timeout: 10))
        capture("groupe-modifier")
        tap(app.buttons["Annuler"])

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

    func testAddAndRenameStudent() {
        let app = launch("-demo")

        tap(app.buttons["tab-Tle 6"])
        tap(app.buttons["add-menu"])
        tap(app.buttons["Ajouter un élève"])
        tap(app.textFields["student-name"])
        app.textFields["student-name"].typeText("Élève AK")
        closeKeyboardTip(app)
        capture("eleve-ajout")
        tap(app.buttons["save-student"])
        XCTAssertTrue(app.textFields["student-name"].waitForNonExistence(timeout: 10))
        // The new student is the ninth row, below the screen on iPhone.
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["student-Élève AK"].waitForExistence(timeout: 10))

        tap(app.buttons["student-menu-Élève AK"])
        tap(app.buttons["Renommer"])
        let field = app.textFields["student-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "Élève AK")
        // The field has the focus, with the cursor after the name.
        field.typeText("L")
        tap(app.buttons["save-student"])
        XCTAssertTrue(app.staticTexts["student-Élève AKL"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["student-Élève AK"].exists)
    }

    func testArchiveAndRestore() {
        let app = launch("-demo")

        tap(app.buttons["tab-Tle 6"])
        tap(app.buttons["more-menu"])
        tap(app.buttons["Archiver la classe"])

        tap(app.buttons["student-menu-Élève A"])
        tap(app.buttons["Archiver"])
        // Still on the board, for the records of the past sessions.
        XCTAssertTrue(app.staticTexts["archived-Élève A"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-Tle 6"].exists)

        tap(app.buttons["more-menu"])
        tap(app.buttons["Archives"])
        XCTAssertTrue(app.buttons["restore-Tle 6"].waitForExistence(timeout: 10))
        capture("archives")
        tap(app.buttons["restore-Élève A"])
        tap(app.buttons["restore-Tle 6"])
        tap(app.buttons["close-archives"])

        XCTAssertTrue(app.staticTexts["archived-Élève A"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["student-Élève A"].exists)
        XCTAssertTrue(app.buttons["tab-Tle 6"].exists)
    }
}
