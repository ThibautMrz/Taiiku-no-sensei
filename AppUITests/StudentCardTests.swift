import XCTest

/// In the demo data, "Élève B" was absent in the two validated sessions of "2de
/// 4", and "Élève D" is exempt from the second session to the fourth. The six
/// sessions are 15, 8 and 1 days ago, then in 6, 13 and 20 days.
final class StudentCardTests: UITestCase {
    func testAddExemption() {
        let app = launch("-demo")
        XCTAssertTrue(student("Élève D", in: app).waitForExistence(timeout: 10))
        // With a badge under the name, and without.
        XCTAssertGreaterThanOrEqual(student("Élève D", in: app).frame.height, 44)
        XCTAssertGreaterThanOrEqual(student("Élève A", in: app).frame.height, 44)
        showFifthSession(in: app)
        XCTAssertTrue(app.staticTexts["mark-Élève D-5"].waitForExistence(timeout: 10))
        XCTAssertFalse(exemptMark("Élève D", 5, in: app).exists)

        // From today to two weeks later: the fourth and fifth sessions.
        openCard(of: "Élève D", in: app)
        scroll(to: app.buttons["add-exemption"], in: app)
        XCTAssertTrue(app.buttons["exemption-1"].exists)
        XCTAssertFalse(app.buttons["exemption-2"].exists)
        tap(app.buttons["add-exemption"])
        XCTAssertTrue(app.navigationBars["Nouvelle dispense"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["N'écris pas le motif médical."].exists)
        XCTAssertEqual(app.textFields.count, 0)
        XCTAssertTrue(app.buttons["save-exemption"].isEnabled)
        capture("fiche-dispense")
        tap(app.buttons["save-exemption"])
        XCTAssertTrue(app.buttons["save-exemption"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["exemption-2"].waitForExistence(timeout: 10))
        closeCard(in: app)
        XCTAssertTrue(exemptMark("Élève D", 5, in: app).waitForExistence(timeout: 10))

        // The most recent one is first in the list.
        openCard(of: "Élève D", in: app)
        scroll(to: app.buttons["delete-exemption-1"], in: app)
        XCTAssertGreaterThanOrEqual(app.buttons["delete-exemption-1"].frame.height, 44)
        tap(app.buttons["delete-exemption-1"])
        XCTAssertTrue(app.alerts.staticTexts["Supprimer cette dispense ?"].waitForExistence(timeout: 10))
        capture("fiche-dispense-suppression")
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(app.buttons["exemption-2"].waitForNonExistence(timeout: 10))
        closeCard(in: app)
        XCTAssertTrue(exemptMark("Élève D", 5, in: app).waitForNonExistence(timeout: 10))
        // The exemption that was there before stays.
        XCTAssertTrue(exemptMark("Élève D", 4, in: app).exists)
    }

    func testCardOfAStudent() {
        let app = launch("-demo")

        // Marked by hand: a second tap on "Absent" gives back the forgotten kit.
        tap(app.buttons["kit-Élève B"])
        tap(app.buttons["absent-Élève B"])
        XCTAssertFalse(app.buttons["kit-Élève B"].isSelected)
        tap(app.buttons["absent-Élève B"])
        XCTAssertTrue(app.buttons["kit-Élève B"].isSelected)

        openCard(of: "Élève B", in: app)
        XCTAssertEqual(element("card-name", in: app).label, "Élève B")
        XCTAssertEqual(element("card-class", in: app).label, "Classe : 2de 4")
        // The session above is not validated.
        XCTAssertEqual(element("year-absences", in: app).label, "Absences : 2")
        XCTAssertEqual(element("year-kits", in: app).label, "Oublis de matériel : 0")
        XCTAssertEqual(element("year-exemptions", in: app).label, "Séances dispensées : 0")
        scroll(to: app.buttons["add-exemption"], in: app)
        XCTAssertTrue(element("no-exemption", in: app).exists)
        tap(app.buttons["add-exemption"])
        tap(app.buttons["save-exemption"])
        XCTAssertTrue(app.buttons["exemption-1"].waitForExistence(timeout: 10))
        tap(app.buttons["exemption-1"])
        XCTAssertTrue(app.navigationBars["Modifier la dispense"].waitForExistence(timeout: 10))
        tap(app.buttons["Annuler"])
        XCTAssertTrue(app.buttons["save-exemption"].waitForNonExistence(timeout: 10))
        closeCard(in: app)
        XCTAssertTrue(app.buttons["kit-Élève B"].isSelected)

        openCard(of: "Élève B", in: app)
        capture("fiche-eleve")
        scroll(to: app.buttons["add-exemption"], in: app)
        capture("fiche-eleve-bas")
    }

    func testEmptyCardThenRenameAndArchive() {
        let app = launch("-demo")
        // Without a sequence: the plain list of students.
        tap(app.buttons["tab-Tle 6"])
        openCard(of: "Élève AC", in: app)

        XCTAssertEqual(element("card-class", in: app).label, "Classe : Tle 6")
        XCTAssertEqual(element("card-groups", in: app).label, "Groupe : Groupe badminton")
        XCTAssertTrue(app.staticTexts["Aucune séance validée."].exists)
        capture("fiche-vide")
        scroll(to: app.buttons["add-exemption"], in: app)
        XCTAssertTrue(app.staticTexts["Aucune absence ni oubli."].exists)
        XCTAssertTrue(app.staticTexts["Aucune dispense."].exists)
        closeCard(in: app)

        openCard(of: "Élève AC", in: app)
        tap(app.buttons["card-menu"])
        tap(app.buttons["Renommer"])
        let field = app.textFields["student-name"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        // The field has the focus, with the cursor after the name.
        field.typeText("X")
        closeKeyboardTip(app)
        tap(app.buttons["save-student"])
        XCTAssertTrue(field.waitForNonExistence(timeout: 10))
        XCTAssertEqual(element("card-name", in: app).label, "Élève ACX")

        tap(app.buttons["card-menu"])
        tap(app.buttons["Archiver"])
        XCTAssertTrue(element("card-archived", in: app).waitForExistence(timeout: 10))
        closeCard(in: app)
        XCTAssertTrue(student("Élève ACX", in: app).waitForNonExistence(timeout: 10))
        XCTAssertTrue(student("Élève AD", in: app).exists)
    }

    func testFailedSaveIsToldInTheCard() {
        let app = launch("-demo", "-fail-saves")
        let failure = app.alerts.staticTexts["L'enregistrement a échoué. Réessaie."]

        openCard(of: "Élève D", in: app)
        scroll(to: app.buttons["add-exemption"], in: app)
        tap(app.buttons["add-exemption"])
        tap(app.buttons["save-exemption"])
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        tap(app.alerts.buttons["OK"])
        tap(app.buttons["Annuler"])
        XCTAssertTrue(app.buttons["save-exemption"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.buttons["exemption-2"].exists)

        tap(app.buttons["delete-exemption-1"])
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        tap(app.alerts.buttons["OK"])
        XCTAssertTrue(app.buttons["exemption-1"].exists)
    }

    func testCardInDarkMode() {
        let app = launch("-demo", "-dark")

        openCard(of: "Élève B", in: app)
        capture("fiche-sombre")
    }

    func testCardWithLargeText() {
        let app = launch(
            "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")

        tap(app.buttons["absent-Élève A"])
        tap(app.buttons["validate-session"])
        openCard(of: "Élève A", in: app)
        XCTAssertEqual(element("year-absences", in: app).label, "Absences : 1")
        capture("fiche-grand-texte")
        scroll(to: app.buttons["add-exemption"], in: app)
        capture("fiche-grand-texte-bas")
        tap(app.buttons["add-exemption"])
        XCTAssertTrue(app.buttons["save-exemption"].waitForExistence(timeout: 10))
        capture("fiche-dispense-grand-texte")
    }

    // MARK: Steps

    private func openCard(of name: String, in app: XCUIApplication) {
        tap(student(name, in: app))
        XCTAssertTrue(element("card-name", in: app).waitForExistence(timeout: 10))
    }

    private func closeCard(in app: XCUIApplication) {
        tap(app.buttons["close-card"])
        XCTAssertTrue(app.buttons["close-card"].waitForNonExistence(timeout: 10))
    }

    /// The lists create the rows below the screen only when they come near it.
    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !(element.exists && element.isHittable) {
            app.swipeUp()
        }
    }

    /// On iPhone the mark of a session is shown once a later one is selected.
    private func showFifthSession(in app: XCUIApplication) {
        guard !isPad else { return }
        for _ in 3..<6 { tap(app.buttons["next-session"]) }
    }

    /// The mark of a session, once it says that the student is exempt.
    private func exemptMark(_ name: String, _ number: Int, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(
            NSPredicate(
                format: "identifier == %@ AND label CONTAINS %@", "mark-\(name)-\(number)", "dispensé")
        ).firstMatch
    }
}
