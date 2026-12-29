import XCTest

final class RosterTests: UITestCase {
    func testCreateClassWithPastedList() {
        let app = launch("-demo-empty")

        XCTAssertTrue(app.staticTexts["Taiiku no Sensei"].waitForExistence(timeout: 10))
        capture("classes-vide")

        tap(app.buttons["create-first-class"])
        tap(app.textFields["class-name"])
        app.textFields["class-name"].typeText("2de 9")
        closeKeyboardTip(app)
        capture("classe-editeur")
        tap(app.buttons["save-class"])

        XCTAssertTrue(app.buttons["add-student"].waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(app.buttons["add-student"].frame.height, 43.99)
        XCTAssertGreaterThanOrEqual(app.buttons["tab-2de 9"].frame.height, 43.99)
        tap(app.buttons["paste-list"])
        tap(app.textViews["import-text"])
        app.textViews["import-text"].typeText("Élève A\nÉlève B\nÉlève A")
        XCTAssertEqual(app.staticTexts["import-count"].label, "3 élèves")
        XCTAssertTrue(app.staticTexts["Deux élèves ont le même nom"].exists)
        capture("classe-import")
        tap(app.buttons["import-confirm"])

        XCTAssertTrue(app.buttons["tab-2de 9"].waitForExistence(timeout: 10))
        XCTAssertTrue(student("Élève B", in: app).waitForExistence(timeout: 10))
        capture("classe-liste")
    }

    // MARK: The list of all the classes

    func testTheListFindsAClassAndAStudent() {
        let app = launch("-demo")

        XCTAssertTrue(app.buttons["all-classes"].waitForExistence(timeout: 10))
        let button = app.buttons["all-classes"].frame
        XCTAssertGreaterThanOrEqual(min(button.width, button.height), 43.99)
        capture("classes-onglets")
        tap(app.buttons["all-classes"])
        let seconde = app.buttons["list-2de 4"]
        XCTAssertTrue(seconde.waitForExistence(timeout: 10))
        XCTAssertEqual(seconde.label, "2de 4, Badminton · Séance 3/6, 28 élèves")
        XCTAssertTrue(app.buttons["list-Tle 6"].label.contains("Aucune séquence"))
        XCTAssertTrue(app.staticTexts["Terminale"].exists)
        for id in ["list-2de 4", "list-groups", "list-archives", "list-import"] {
            XCTAssertGreaterThanOrEqual(app.buttons[id].frame.height, 43.99, id)
        }
        capture("classes-liste")
        // Back to the board that was shown, then to the list again.
        app.navigationBars.buttons.matching(
            NSPredicate(format: "identifier IN {'close-class-list', 'BackButton'}")
        ).firstMatch.tap()
        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        tap(app.buttons["all-classes"])

        tap(app.buttons["list-groups"])
        XCTAssertTrue(app.buttons["list-Groupe badminton"].waitForExistence(timeout: 10))
        XCTAssertFalse(seconde.exists)
        capture("classes-groupes")

        // Without accents or capitals. The student opens their card.
        let search = app.textFields["class-search"]
        tap(search)
        search.typeText("eleve ac")
        closeKeyboardTip(app)
        let found = app.buttons["found-Élève AC"]
        XCTAssertTrue(found.waitForExistence(timeout: 10))
        XCTAssertEqual(found.label, "Élève AC, Tle 6")
        XCTAssertFalse(app.buttons["found-Élève A"].exists)
        capture("classes-recherche")
        tap(found)
        tap(app.buttons["close-card"])
        XCTAssertTrue(app.buttons["close-card"].waitForNonExistence(timeout: 10))

        tap(app.buttons["clear-search"])
        tap(search)
        search.typeText("tle")
        // The class opens its board, with the tabs.
        tap(app.buttons["list-Tle 6"])
        XCTAssertTrue(app.buttons["tab-Tle 6"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-Tle 6"].isSelected)
        XCTAssertTrue(student("Élève AC", in: app).waitForExistence(timeout: 10))
    }

    func testTheListShowsAndRestoresTheArchives() {
        let app = launch("-demo")

        tap(app.buttons["tab-Tle 6"])
        tap(app.buttons["more-menu"])
        tap(app.buttons["Archiver la classe"])
        XCTAssertTrue(app.buttons["tab-Tle 6"].waitForNonExistence(timeout: 10))

        tap(app.buttons["all-classes"])
        let search = app.textFields["class-search"]
        tap(search)
        search.typeText("Élève AC")
        closeKeyboardTip(app)
        XCTAssertTrue(element("no-result", in: app).waitForExistence(timeout: 10))
        // Their class is archived: they are found there, and it is what comes back.
        tap(app.buttons["list-archives"])
        XCTAssertTrue(app.buttons["archived-Élève AC"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["restore-Élève AC"].exists)
        tap(app.buttons["clear-search"])
        XCTAssertTrue(app.buttons["restore-Tle 6"].waitForExistence(timeout: 10))
        capture("classes-archives")
        tap(app.buttons["restore-Tle 6"])
        XCTAssertTrue(element("no-archive", in: app).waitForExistence(timeout: 10))
        tap(app.buttons["list-classes"])
        XCTAssertTrue(app.buttons["list-Tle 6"].waitForExistence(timeout: 10))
    }

    // MARK: Import

    /// The file has "Élève Neuf" twice, "Élève Dix", "Élève B" of "2de 4" written
    /// "B Élève", and a total.
    func testImportACSVFileWithNamesakes() {
        let app = launch("-demo", "-student-file")

        tap(app.buttons["add-menu"])
        tap(app.buttons["Ajouter une liste"])
        tap(app.buttons["import-from-file"])
        XCTAssertGreaterThanOrEqual(app.buttons["import-from-file"].frame.height, 43.99)
        capture("classe-import-fichier")
        tap(app.buttons["choose-file"])
        XCTAssertTrue(app.staticTexts["import-count"].waitForExistence(timeout: 10))
        // "Élève B" and the total are left out: the same number as on the button.
        XCTAssertEqual(app.staticTexts["import-count"].label, "3 élèves")
        XCTAssertTrue(app.staticTexts["Deux élèves ont le même nom"].exists)
        let confirm = app.buttons["import-confirm"]
        XCTAssertEqual(confirm.label, "Ajouter 3 élèves")
        capture("classe-import-csv")

        // Twins are two students, a name of the class is the same one: by default only.
        let skipTwin = app.buttons["check-skip-2"]
        scrollTo(skipTwin, in: app)
        XCTAssertTrue(app.buttons["check-add-1"].isSelected)
        XCTAssertTrue(app.buttons["check-add-2"].isSelected)
        skipTwin.tap()
        XCTAssertTrue(skipTwin.isSelected)
        XCTAssertEqual(confirm.label, "Ajouter 2 élèves")
        app.buttons["check-add-2"].tap()
        let skipKnown = app.buttons["check-skip-4"]
        scrollTo(skipKnown, in: app)
        XCTAssertTrue(skipKnown.isSelected)
        XCTAssertGreaterThanOrEqual(skipKnown.frame.height, 43.99)
        XCTAssertEqual(
            element("check-4", in: app).label, "B Élève, N° 4 · déjà dans la classe : Élève B")
        capture("classe-import-a-verifier")
        let skipTotal = app.buttons["check-skip-5"]
        scrollTo(skipTotal, in: app)
        XCTAssertTrue(skipTotal.isSelected)
        XCTAssertTrue(element("check-5", in: app).label.contains("ne ressemble pas à un nom"))
        XCTAssertEqual(confirm.label, "Ajouter 3 élèves")

        // A name without any doubt can be left out too.
        let toggle = app.buttons["preview-toggle-3"]
        scrollTo(toggle, in: app)
        XCTAssertGreaterThanOrEqual(min(toggle.frame.width, toggle.frame.height), 43.99)
        toggle.tap()
        XCTAssertEqual(confirm.label, "Ajouter 2 élèves")
        capture("classe-import-apercu")
        toggle.tap()
        XCTAssertEqual(confirm.label, "Ajouter 3 élèves")
        confirm.tap()

        XCTAssertTrue(confirm.waitForNonExistence(timeout: 10))
        tap(app.buttons["all-classes"])
        XCTAssertTrue(app.buttons["list-2de 4"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["list-2de 4"].label.contains("31 élèves"))
    }

    /// Nothing says where the names are: the column is chosen by hand.
    func testTheColumnsOfAFileCanBeChosen() {
        let app = launch("-demo", "-student-file-letters")

        tap(app.buttons["add-menu"])
        tap(app.buttons["Ajouter une liste"])
        tap(app.buttons["import-from-file"])
        tap(app.buttons["choose-file"])
        let nothing = element("import-no-name", in: app)
        XCTAssertTrue(nothing.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["import-confirm"].isEnabled)
        let column = element("csv-full-name", in: app)
        scrollTo(column, in: app)
        choose("Colonne 1 (M)", in: column, of: app)
        XCTAssertTrue(nothing.waitForNonExistence(timeout: 10))
        XCTAssertEqual(app.buttons["import-confirm"].label, "Ajouter 2 élèves")
        // The first of the two lines is now a title.
        flipSwitch(app.switches["csv-header"])
        XCTAssertEqual(app.buttons["import-confirm"].label, "Ajouter 1 élève")
        capture("classe-import-colonnes")
    }

    /// From the list, the class is chosen in the sheet.
    func testImportFromTheListAndAnExcelFile() {
        let app = launch("-demo", "-student-file-excel")

        tap(app.buttons["all-classes"])
        tap(app.buttons["list-import"])
        tap(app.buttons["import-from-file"])
        tap(app.buttons["choose-file"])
        let problem = app.staticTexts["import-problem"]
        XCTAssertTrue(problem.waitForExistence(timeout: 10))
        XCTAssertEqual(problem.label, "Enregistre d'abord la liste au format CSV.")
        capture("classe-import-excel")

        tap(app.buttons["import-from-text"])
        tap(app.textViews["import-text"])
        app.textViews["import-text"].typeText("Élève Neuf")
        closeKeyboardTip(app)
        let confirm = app.buttons["import-confirm"]
        XCTAssertEqual(confirm.label, "Choisis d'abord la classe")
        XCTAssertFalse(confirm.isEnabled)
        let choice = element("import-class", in: app)
        for _ in 0..<3 where !choice.isHittable { app.swipeDown() }
        choose("Tle 6", in: choice, of: app)
        XCTAssertEqual(confirm.label, "Ajouter 1 élève")
        confirm.tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["list-Tle 6"].label.contains("9 élèves"))
    }

    func testAFailedImportWritesNothing() {
        let app = launch("-demo", "-fail-saves", "-student-file")

        tap(app.buttons["add-menu"])
        tap(app.buttons["Ajouter une liste"])
        tap(app.buttons["import-from-file"])
        tap(app.buttons["choose-file"])
        XCTAssertTrue(app.staticTexts["import-count"].waitForExistence(timeout: 10))
        tap(app.buttons["import-confirm"])
        XCTAssertTrue(
            app.alerts.staticTexts["L'enregistrement a échoué. Réessaie."].waitForExistence(timeout: 10))
        tap(app.alerts.buttons["OK"])
        // The list is still there, to try again.
        XCTAssertEqual(app.buttons["import-confirm"].label, "Ajouter 3 élèves")
        tap(app.buttons["Annuler"])
        XCTAssertTrue(app.buttons["import-confirm"].waitForNonExistence(timeout: 10))
        tap(app.buttons["all-classes"])
        XCTAssertTrue(app.buttons["list-2de 4"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["list-2de 4"].label.contains("28 élèves"))
    }

    func testTheListAndTheImportInDarkMode() {
        let app = launch("-demo", "-dark", "-student-file")
        captureListAndImport(app, suffix: "sombre")
    }

    func testTheListAndTheImportWithLargeText() {
        let app = launch(
            "-demo", "-student-file", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityL")
        captureListAndImport(app, suffix: "grand-texte")
    }

    private func captureListAndImport(_ app: XCUIApplication, suffix: String) {
        tap(app.buttons["all-classes"])
        XCTAssertTrue(app.buttons["list-2de 4"].waitForExistence(timeout: 10))
        capture("classes-liste-\(suffix)")
        tap(app.buttons["list-2de 4"])
        tap(app.buttons["add-menu"])
        tap(app.buttons["Ajouter une liste"])
        tap(app.buttons["import-from-file"])
        tap(app.buttons["choose-file"])
        XCTAssertTrue(app.buttons["import-confirm"].waitForExistence(timeout: 10))
        capture("classe-import-csv-\(suffix)")
        scrollTo(app.buttons["check-skip-4"], in: app)
        capture("classe-import-a-verifier-\(suffix)")
    }

    /// Picks a value of a menu. A busy simulator can lose a tap: it is given again,
    /// and a capture then shows that the first one opened nothing.
    private func choose(_ value: String, in menu: XCUIElement, of app: XCUIApplication) {
        let item = app.buttons[value]
        menu.tap()
        for _ in 0..<2 where !item.waitForExistence(timeout: 5) {
            capture("menu-reste-ferme")
            menu.tap()
        }
        tap(item)
    }

    /// The lines of the import are made only once they come near the screen, and
    /// the button at the bottom covers those that pass under it.
    private func scrollTo(_ line: XCUIElement, in app: XCUIApplication) {
        let bottom = app.buttons["import-confirm"].frame.minY
        func isInView() -> Bool { line.exists && line.isHittable && line.frame.maxY <= bottom }
        for _ in 0..<8 where !isInView() { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(isInView(), "\(line) is missing")
    }

    // MARK: Classes and groups

    func testDeleteClassAsksFirst() {
        let app = launch("-demo")
        let question = "Supprimer la classe et toutes les données de ses élèves ?"

        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer la classe"])
        XCTAssertTrue(app.alerts.staticTexts[question].waitForExistence(timeout: 10))
        // The six sessions of badminton and the four of volley-ball.
        let erased = "2de 4\n28 élèves et 10 séances seront effacés."
        XCTAssertTrue(app.alerts.staticTexts[erased].exists)
        XCTAssertTrue(app.alerts.buttons["Archiver plutôt"].exists)
        capture("classe-suppression")
        tap(app.alerts.buttons["Annuler"])
        XCTAssertTrue(app.buttons["tab-2de 4"].exists)

        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer la classe"])
        tap(app.alerts.buttons["Supprimer"])
        // "Élève AC" is the first of the other class, shown once this one is gone.
        XCTAssertTrue(student("Élève AC", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-2de 4"].exists)
        // The group keeps the students of the other class only.
        tap(app.buttons["tab-Groupe badminton"])
        XCTAssertTrue(student("Élève AC", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(student("Élève W", in: app).exists)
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
        XCTAssertTrue(student("Élève A", in: app).exists)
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
        XCTAssertTrue(student("Élève AA", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-Groupe badminton"].exists)
        tap(app.buttons["tab-Tle 6"])
        XCTAssertTrue(student("Élève AC", in: app).waitForExistence(timeout: 10))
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
        XCTAssertTrue(student("Élève AA", in: app).waitForExistence(timeout: 10))
        // On iPhone "Élève W", the ninth row, is below the screen.
        app.swipeUp()
        XCTAssertTrue(student("Élève W", in: app).waitForExistence(timeout: 10))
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
        XCTAssertTrue(student("Élève B", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(student("Élève C", in: app).exists)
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
        // The new student is the ninth row, below the screen on iPhone. A busy
        // simulator can lose a swipe.
        let added = student("Élève AK", in: app)
        for _ in 0..<4 where !added.waitForExistence(timeout: 2) { app.swipeUp() }
        XCTAssertTrue(added.waitForExistence(timeout: 10))

        tap(app.buttons["student-menu-Élève AK"])
        tap(app.buttons["Renommer"])
        let field = app.textFields["student-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        XCTAssertEqual(field.value as? String, "Élève AK")
        // The field has the focus, with the cursor after the name.
        field.typeText("L")
        tap(app.buttons["save-student"])
        XCTAssertTrue(student("Élève AKL", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(student("Élève AK", in: app).exists)
    }

    func testArchiveAndRestore() {
        let app = launch("-demo")

        tap(app.buttons["tab-Tle 6"])
        tap(app.buttons["more-menu"])
        tap(app.buttons["Archiver la classe"])

        tap(app.buttons["student-menu-Élève A"])
        tap(app.buttons["Archiver"])
        // Still on the board, for the records of the past sessions.
        XCTAssertTrue(student("Élève A", "archivé", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-Tle 6"].exists)

        tap(app.buttons["more-menu"])
        tap(app.buttons["Archives"])
        XCTAssertTrue(app.buttons["restore-Tle 6"].waitForExistence(timeout: 10))
        capture("archives")
        tap(app.buttons["restore-Élève A"])
        tap(app.buttons["restore-Tle 6"])
        tap(app.buttons["close-archives"])

        XCTAssertTrue(student("Élève A", "archivé", in: app).waitForNonExistence(timeout: 10))
        XCTAssertTrue(student("Élève A", in: app).exists)
        XCTAssertTrue(app.buttons["tab-Tle 6"].exists)
    }
}
