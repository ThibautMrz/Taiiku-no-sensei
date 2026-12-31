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
        XCTAssertTrue(volley.label.contains("14 h – 15 h 55"))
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
        XCTAssertTrue(app.buttons["Lundi, 8 h – 8 h 55"].waitForExistence(timeout: 10))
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
        if !isPad { for _ in 0..<2 { app.swipeDown() } }
        tap(app.buttons["sequences-coming"])
        XCTAssertTrue(element("no-sequence", in: app).waitForExistence(timeout: 10))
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
