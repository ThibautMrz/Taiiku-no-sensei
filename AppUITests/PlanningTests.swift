import XCTest

/// The timetable, the preparation of a session and its equipment, on Tuesday 15 December.
final class PlanningTests: UITestCase {
    private func openPlanning(_ arguments: String = "-demo-planning") -> XCUIApplication {
        let app = launch(arguments, atHome: true)
        go(to: app)
        XCTAssertTrue(app.staticTexts["planning-period"].waitForExistence(timeout: 10))
        return app
    }

    private func go(to app: XCUIApplication) {
        let tab = app.tabBars.buttons["Planning"]
        if tab.waitForExistence(timeout: 5) {
            tab.tap()
        } else {
            tap(element("section-planning", in: app))
        }
    }

    func testTheThreeViewsShowTheSessions() {
        let app = openPlanning()
        let volley = app.buttons["planning-session-2de 2-3"]

        XCTAssertEqual(app.staticTexts["planning-period"].label, "14 – 18 décembre 2026")
        XCTAssertEqual(app.staticTexts["planning-letter"].label, "Semaine A")
        XCTAssertTrue(volley.waitForExistence(timeout: 10))
        XCTAssertTrue(volley.label.contains("14 h – 15 h 50"))
        XCTAssertGreaterThanOrEqual(volley.frame.height, minimumTarget)
        capture("planning-semaine")

        tap(app.buttons["planning-list"])
        XCTAssertTrue(app.buttons["planning-session-2de 4-3"].waitForExistence(timeout: 10))
        capture("planning-liste")

        tap(app.buttons["planning-month"])
        XCTAssertTrue(volley.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["planning-period"].label, "Décembre 2026")
        capture("planning-mois")
        tap(app.buttons["planning-day-20261221"])
        XCTAssertTrue(app.staticTexts["Vacances de Noël"].waitForExistence(timeout: 10))
        tap(app.buttons["planning-today"])
        XCTAssertTrue(volley.waitForExistence(timeout: 10))
    }

    func testPreparingASession() {
        let app = openPlanning()
        tap(app.buttons["planning-session-2de 2-3"])

        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        // On a phone, the phases fill more than the screen.
        scroll(to: app.staticTexts["plan-gap"], in: app)
        XCTAssertEqual(app.staticTexts["plan-gap"].label, "5 min libres")
        capture("seance-deroulement")

        if !isPad { app.swipeDown() }
        tap(app.buttons["plan-equipment"])
        let count = app.staticTexts["checklist-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 10))
        XCTAssertEqual(count.label, "2 sur 4")
        scroll(to: app.buttons["booking-Plots"], in: app)
        tap(app.buttons["booking-Plots"])
        XCTAssertTrue(app.staticTexts["3 sur 4"].waitForExistence(timeout: 10))
        capture("seance-materiel")
        tap(app.buttons["edit-plan"])
        XCTAssertTrue(app.staticTexts["Pas assez de matériel"].waitForExistence(timeout: 10))
        capture("seance-materiel-choix")
        tap(app.buttons["close-equipment"])

        tap(app.buttons["plan-organisation"])
        scroll(to: app.switches["cancel-session"], in: app)
        flipSwitch(app.switches["cancel-session"])
        XCTAssertTrue(element("plan-cancelled", in: app).waitForExistence(timeout: 10))
        capture("seance-organisation")
    }

    /// An exception of one day, from the timetable.
    func testChangingTheHourOfOneDay() {
        let app = openPlanning()
        tap(app.buttons["planning-session-2de 2-3"])
        tap(app.buttons["change-time"])
        XCTAssertTrue(app.switches["move-next"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.switches["move-next"].value as? String, "0")
        XCTAssertTrue(element("lesson-end", in: app).exists)
        capture("modifier-heure")
        tap(app.buttons["save-session"])
        XCTAssertTrue(app.buttons["save-session"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["plan-time"].label, "14 h – 15 h 50")
    }

    /// From today, three weeks go through the holidays of Christmas.
    func testANewSequenceShowsTheDatesLeftOut() {
        let app = launch("-demo-planning", atHome: true)
        let tab = app.tabBars.buttons["Activités"]
        if tab.waitForExistence(timeout: 5) { tab.tap() } else { tap(element("section-activities", in: app)) }
        tap(app.buttons["add-sequence"])
        tap(app.buttons["2de 4"])
        // The keyboard would hide the rest of the form on a phone.
        let activity = app.textFields["sequence-activity-field"]
        tap(activity)
        activity.typeText("Danse")
        closeKeyboardTip(app)
        activity.typeText("\n")
        scroll(to: app.switches["follow-slots"], in: app)
        flipSwitch(app.switches["follow-slots"])
        XCTAssertTrue(element("lesson-end", in: app).waitForExistence(timeout: 10))
        capture("sequence-horaire-commun")
        scroll(to: app.staticTexts["skipped-date"].firstMatch, in: app)
        XCTAssertTrue(app.staticTexts["skipped-date"].firstMatch.exists)
        capture("sequence-dates-ecartees")
    }

    /// The break covers sessions that exist: they are listed, and nothing else changes.
    func testABreakTellsTheSessionsItCovers() {
        let app = openPlanning()
        tap(app.buttons["open-timetable"])
        scroll(to: app.buttons["add-break"], in: app)
        tap(app.buttons["add-break"])
        // Tuesday 15 December: volleyball and handball.
        XCTAssertTrue(app.staticTexts["2 séances pendant ces dates"].waitForExistence(timeout: 10))
        capture("vacances-seances-concernees")
        tap(app.buttons["save-break"])
        XCTAssertTrue(app.buttons["save-break"].waitForNonExistence(timeout: 10))
        tap(app.buttons["close-timetable"])
        let volley = app.buttons["planning-session-2de 2-3"]
        XCTAssertTrue(volley.waitForExistence(timeout: 10))
        XCTAssertTrue(volley.label.contains("jour sans cours"))
        capture("planning-jour-sans-cours")
    }

    func testANewSessionJoinsTheWeek() {
        let app = openPlanning()
        tap(app.buttons["new-session"])
        let picker = element("session-sequence", in: app)
        tap(picker)
        tap(app.buttons["2de 4 · Athlétisme"])
        XCTAssertTrue(app.buttons["save-session"].isEnabled)
        capture("nouvelle-seance")
        tap(app.buttons["save-session"])
        XCTAssertTrue(app.buttons["save-session"].waitForNonExistence(timeout: 10))
        // Tuesday, after that of Monday.
        XCTAssertTrue(app.buttons["planning-session-2de 4-4"].waitForExistence(timeout: 10))
    }

    func testTheTimetable() {
        let app = openPlanning()
        tap(app.buttons["open-timetable"])
        tap(app.buttons["add-slot-1re 1"])
        XCTAssertTrue(app.buttons["save-slot"].waitForExistence(timeout: 10))
        capture("creneau")
        tap(app.buttons["save-slot"])
        XCTAssertTrue(app.buttons["save-slot"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Lundi, 8 h – 9 h 50"].waitForExistence(timeout: 10))
        capture("creneaux")
    }

    func testTheSequences() {
        let app = openPlanning()
        let tab = app.tabBars.buttons["Activités"]
        if tab.exists { tab.tap() } else { tap(element("section-activities", in: app)) }
        XCTAssertTrue(app.buttons["sequences-coming"].waitForExistence(timeout: 10))
        capture("sequences")
        scroll(to: app.buttons["edit-sequence-Musculation · 1re 3"], in: app)
        XCTAssertTrue(app.buttons["edit-sequence-Musculation · 1re 3"].exists)
        // The list went down to the last class: the choice is at its top.
        let coming = app.buttons["sequences-coming"]
        for _ in 0..<8 where !(coming.exists && coming.isHittable) { app.swipeDown() }
        tap(coming)
        XCTAssertTrue(element("no-sequence", in: app).waitForExistence(timeout: 10))
    }

    func testTheReminders() {
        let app = launch("-demo-planning", atHome: true)
        let tab = app.tabBars.buttons["Plus"]
        if tab.waitForExistence(timeout: 5) { tab.tap() } else { tap(element("section-more", in: app)) }
        tap(app.buttons["more-reminders"])
        let preparation = app.switches["reminder-preparation"]
        XCTAssertTrue(preparation.waitForExistence(timeout: 10))
        XCTAssertEqual(preparation.value as? String, "0")
        flipSwitch(preparation)
        expectation(for: NSPredicate(format: "value == '1'"), evaluatedWith: preparation)
        waitForExpectations(timeout: 10)
        capture("rappels")
        tap(app.buttons["close-reminders"])
        XCTAssertTrue(app.buttons["more-reminders"].label.contains("Préparation incomplète"))
    }

    func testWithVeryLargeText() {
        let app = launch(
            "-demo-planning", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
            atHome: true)
        go(to: app)
        XCTAssertTrue(app.staticTexts["planning-period"].waitForExistence(timeout: 10))
        capture("planning-tres-grand-texte")
    }
}
