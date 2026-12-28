import XCTest

/// In the demo data, "2de 4" had badminton 15, 8 and 1 days ago. The last of
/// these sessions is not validated: it is late, and the one shown first.
final class BoardTests: UITestCase {
    func testMarkAndValidate() {
        var app = launch("-demo")
        let total = app.staticTexts["total-Élève B"]
        XCTAssertTrue(total.waitForExistence(timeout: 10))
        XCTAssertEqual(total.label, "Élève B, total : 2 absences")

        let absent = app.buttons["absent-Élève B"]
        XCTAssertGreaterThanOrEqual(absent.frame.height, 44)
        XCTAssertGreaterThanOrEqual(absent.frame.width, 44)
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        // Counted once the session is validated.
        XCTAssertEqual(total.label, "Élève B, total : 2 absences")
        tap(app.buttons["kit-Élève AA"])
        // A second tap undoes the first.
        tap(app.buttons["absent-Élève A"])
        tap(app.buttons["absent-Élève A"])
        XCTAssertFalse(app.buttons["absent-Élève A"].isSelected)

        let top = absent.frame.minY
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        // The reminder says that nothing is left, and the rows stay in place.
        XCTAssertTrue(app.staticTexts["Aucune séance à valider"].exists)
        XCTAssertEqual(absent.frame.minY, top, accuracy: 0.5)
        XCTAssertFalse(app.buttons["validate-session"].exists)
        XCTAssertEqual(total.label, "Élève B, total : 3 absences")
        XCTAssertFalse(app.buttons["late-sessions"].exists)
        capture("suivi")

        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Aucune séance à valider"].exists)
        XCTAssertTrue(app.buttons["absent-Élève B"].isSelected)
        XCTAssertTrue(app.buttons["kit-Élève AA"].isSelected)
        XCTAssertFalse(app.buttons["absent-Élève A"].isSelected)
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 3 absences")
        // Still editable.
        tap(app.buttons["absent-Élève B"])
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 2 absences")
    }

    func testKitDisabledWhenAbsent() {
        let app = launch("-demo")
        let kit = app.buttons["kit-Élève B"]

        XCTAssertTrue(kit.waitForExistence(timeout: 10))
        XCTAssertTrue(kit.isEnabled)
        tap(app.buttons["absent-Élève B"])
        XCTAssertFalse(kit.isEnabled)
        tap(app.buttons["absent-Élève B"])
        XCTAssertTrue(kit.isEnabled)
    }

    func testAnotherClassBetweenTheTwoTapsKeepsTheMark() {
        let app = launch("-demo")
        let absent = app.buttons["absent-Élève B"]
        let kit = app.buttons["kit-Élève B"]

        tap(kit)
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        tap(app.buttons["tab-Tle 6"])
        XCTAssertTrue(absent.waitForNonExistence(timeout: 10))
        tap(app.buttons["tab-2de 4"])
        XCTAssertTrue(absent.waitForExistence(timeout: 10))
        XCTAssertTrue(absent.isSelected)
        tap(absent)
        XCTAssertFalse(absent.isSelected)
        XCTAssertTrue(kit.isSelected)

        // The same with another sequence of the class.
        tap(absent)
        tap(app.buttons["sequence-menu"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Volley-ball · '")).firstMatch)
        XCTAssertEqual(app.staticTexts["sequence-activity"].label, "Volley-ball")
        XCTAssertFalse(absent.isSelected)
        tap(app.buttons["sequence-menu"])
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Badminton · '")).firstMatch)
        XCTAssertEqual(app.staticTexts["sequence-activity"].label, "Badminton")
        XCTAssertTrue(absent.isSelected)
        tap(absent)
        XCTAssertTrue(kit.isSelected)
    }

    func testPastSessionShowsToValidate() {
        let app = launch("-demo")
        let late = app.buttons["late-sessions"]

        XCTAssertTrue(late.waitForExistence(timeout: 10))
        XCTAssertTrue(late.label.contains("1 séance à valider"))
        XCTAssertTrue(selectedSession(in: app).label.contains("à valider"))
        XCTAssertEqual(app.staticTexts["mark-Élève B-1"].label, "Élève B, \(spokenDay(-15)), absent")
        capture("suivi-retard")

        // To the next session, and back with the reminder.
        selectSession(4, in: app)
        XCTAssertFalse(selectedSession(in: app).label.contains("à valider"))
        // To come: asks before.
        tap(app.buttons["validate-session"])
        let question = "Cette séance est à venir. La valider quand même ?"
        XCTAssertTrue(app.alerts.staticTexts[question].waitForExistence(timeout: 10))
        capture("suivi-a-venir")
        tap(app.alerts.buttons["Annuler"])
        XCTAssertTrue(app.buttons["validate-session"].exists)
        tap(app.buttons["validate-session"])
        tap(app.alerts.buttons["Valider"])
        let validated = element("session-validated", in: app)
        XCTAssertTrue(validated.waitForExistence(timeout: 10))
        XCTAssertTrue(validated.label.contains("Séance validée"))
        tap(late)
        XCTAssertTrue(selectedSession(in: app).label.contains("à valider"))
    }

    func testExemptStudentAndLongPress() {
        let app = launch("-demo")
        let absent = app.buttons["absent-Élève D"]

        XCTAssertTrue(absent.waitForExistence(timeout: 10))
        XCTAssertTrue(student("Élève D", "dispensé", in: app).exists)
        tap(absent)
        XCTAssertTrue(student("Élève D", "dispensé", in: app).waitForNonExistence(timeout: 10))
        // Back to exempt, not to present.
        tap(absent)
        XCTAssertTrue(student("Élève D", "dispensé", in: app).waitForExistence(timeout: 10))

        app.buttons["absent-Élève B"].press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Dispensé"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Présent"].exists)
        capture("suivi-appui-long")
        tap(app.buttons["Dispensé"])
        XCTAssertTrue(student("Élève B", "dispensé", in: app).waitForExistence(timeout: 10))
        tap(app.buttons["student-menu-Élève B"])
        XCTAssertTrue(app.buttons["Renommer"].waitForExistence(timeout: 10))
        capture("suivi-menu-eleve")
    }

    func testFailedSaveIsToldAndUndone() {
        let app = launch("-demo", "-fail-saves")
        let failure = app.alerts.staticTexts["L'enregistrement a échoué. Réessaie."]

        tap(app.buttons["absent-Élève B"])
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        tap(app.alerts.buttons["OK"])
        XCTAssertFalse(app.buttons["absent-Élève B"].isSelected)
        tap(app.buttons["validate-session"])
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        tap(app.alerts.buttons["OK"])
        XCTAssertTrue(app.buttons["validate-session"].exists)

        // The class shown has sessions and records: a deletion that fails keeps them.
        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer la classe"])
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(failure.waitForExistence(timeout: 10))
        tap(app.alerts.buttons["OK"])
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 2 absences")
    }

    func testDeletingWhatTheBoardShows() {
        let app = launch("-demo")

        // A session, then the sequence, then the class.
        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Modifier la séquence"])
        tap(app.buttons["session-dates"])
        tap(app.buttons["delete-session-1"])
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(app.buttons["session-6"].waitForNonExistence(timeout: 10))
        tap(app.navigationBars["Dates des séances"].buttons.element(boundBy: 0))
        tap(app.buttons["Annuler"])
        XCTAssertTrue(app.staticTexts["total-Élève B"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 1 absence")

        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Supprimer la séquence"])
        tap(app.alerts.buttons["Supprimer"])
        // The board of the next sequence, without records.
        XCTAssertTrue(app.staticTexts["total-Élève B"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["absent-Élève B"].exists)
        tap(app.buttons["more-menu"])
        tap(app.buttons["Supprimer la classe"])
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(student("Élève AC", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["tab-2de 4"].exists)
    }

    func testLongSequenceOpensOnToday() {
        let app = launch("-demo-long")

        XCTAssertTrue(app.buttons["absent-Élève A"].waitForExistence(timeout: 20))
        // The 20th session of 30, on screen without scrolling.
        XCTAssertTrue(app.buttons["absent-Élève A"].isHittable)
        XCTAssertTrue(selectedSession(in: app).label.contains(spokenDay(0)))
        capture("suivi-long")
        app.swipeUp()
        if isPad { app.swipeRight() }
        capture("suivi-long-defile")
        guard isPad else { return }

        // The sessions start 230 points from the left. The date cut by this edge
        // takes a tap on what is left of it.
        let headerY = app.buttons["board-session-1"].frame.midY
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 233, dy: headerY)).tap()
        XCTAssertFalse(selectedSession(in: app).label.contains(spokenDay(0)))
    }

    func testBoardInDarkMode() {
        let app = launch("-demo", "-dark")

        tap(app.buttons["absent-Élève B"])
        tap(app.buttons["kit-Élève AA"])
        XCTAssertTrue(app.buttons["kit-Élève AA"].isSelected)
        capture("suivi-sombre")
    }

    func testBoardWithLargeText() {
        let app = launch(
            "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")

        tap(app.buttons["absent-Élève A"])
        XCTAssertTrue(app.buttons["absent-Élève A"].isSelected)
        capture("suivi-grand-texte")
        app.swipeUp()
        capture("suivi-grand-texte-defile")
    }

    func testBoardWithLargerText() {
        let app = launch("-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXL")

        tap(app.buttons["absent-Élève A"])
        XCTAssertTrue(app.buttons["absent-Élève A"].isSelected)
        capture("suivi-texte-moyen")
    }

    // MARK: Steps

    /// The header of the selected column, or the session shown on iPhone.
    private func selectedSession(in app: XCUIApplication) -> XCUIElement {
        isPad
            ? app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'board-session-'"))
                .matching(NSPredicate(format: "selected == true")).firstMatch
            : app.buttons["session-menu"]
    }

    /// Selects a session from the third one.
    private func selectSession(_ number: Int, in app: XCUIApplication) {
        if isPad {
            tap(app.buttons["board-session-\(number)"])
        } else {
            for _ in 3..<number { tap(app.buttons["next-session"]) }
        }
    }

    /// "8 décembre", days from today.
    private func spokenDay(_ offset: Int) -> String {
        let date = Calendar.current.date(byAdding: .day, value: offset, to: .now) ?? .now
        let style = Date.FormatStyle(
            locale: Locale(identifier: "fr_FR"), calendar: Calendar(identifier: .gregorian))
        let text = date.formatted(style.day().month(.wide))
        return text.hasPrefix("1 ") ? "1er " + text.dropFirst(2) : text
    }
}
