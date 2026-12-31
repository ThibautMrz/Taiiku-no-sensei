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
        XCTAssertGreaterThanOrEqual(absent.frame.height, minimumTarget)
        XCTAssertGreaterThanOrEqual(absent.frame.width, minimumTarget)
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
        // A slow simulator was asked before the tap had its effect.
        for _ in 0..<10 where !kit.isSelected { Thread.sleep(forTimeInterval: 1) }
        XCTAssertTrue(kit.isSelected, "Still absent: \(absent.isSelected)")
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
        XCTAssertEqual(app.staticTexts["count-present"].label, "35 présents")
        capture("suivi-long")
        // The last of the 35 students is marked as the first ones.
        let last = app.buttons["absent-Élève Z"]
        for _ in 0..<8 where !last.isHittable { app.swipeUp() }
        XCTAssertTrue(last.isHittable)
        tap(last)
        XCTAssertTrue(last.isSelected)
        XCTAssertEqual(app.staticTexts["count-present"].label, "34 présents")
        XCTAssertEqual(app.staticTexts["count-absent"].label, "1 absent")
        if isPad { app.swipeRight() }
        capture("suivi-long-defile")
        guard isPad else { return }

        // The sessions start 230 points from the left. The date cut by this edge
        // takes a tap on what is left of it.
        let headerY = app.buttons["board-session-1"].frame.midY
        app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 233, dy: headerY)).tap()
        XCTAssertFalse(selectedSession(in: app).label.contains(spokenDay(0)))
    }

    // MARK: Counters, inspector and full table

    func testCountersFollowTheMarks() {
        let app = launch("-demo")
        let present = app.staticTexts["count-present"]

        XCTAssertTrue(present.waitForExistence(timeout: 10))
        XCTAssertEqual(present.label, "27 présents")
        XCTAssertEqual(app.staticTexts["count-absent"].label, "0 absent")
        XCTAssertEqual(app.staticTexts["count-exempt"].label, "1 dispensé")
        let top = app.buttons["absent-Élève B"].frame.minY
        tap(app.buttons["kit-Élève AA"])
        tap(app.buttons["absent-Élève B"])
        XCTAssertEqual(present.label, "26 présents, dont 1 oubli")
        XCTAssertEqual(app.staticTexts["count-absent"].label, "1 absent")
        XCTAssertEqual(app.buttons["absent-Élève B"].frame.minY, top, accuracy: 0.5)
        // On iPhone the note lies on the button: VoiceOver reads it with the button.
        let note = app.staticTexts["validation-note"]
        XCTAssertEqual(
            isPad ? note.label : app.buttons["validate-session"].value as? String,
            "Brouillon · Les totaux excluent cette séance.")
        XCTAssertEqual(note.exists, isPad)
    }

    func testTheInspectorChangesTheMark() {
        guard isPad else { return }
        var app = launch("-demo")
        let absent = app.buttons["absent-Élève B"]
        let kit = app.switches["inspector-kit"]
        let total = app.staticTexts["total-Élève B"]

        // Open at first in landscape, without any student.
        XCTAssertTrue(element("inspector-empty", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["inspector-place"].label, "Séance 3 sur 6")
        XCTAssertEqual(app.buttons.matching(identifier: "validate-session").count, 1)
        capture("suivi-inspecteur-sans-eleve")

        // A mark of another session shows the student in that session.
        tap(app.staticTexts["mark-Élève B-1"])
        XCTAssertTrue(app.buttons["inspector-student"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["inspector-student"].label, "Élève B")
        XCTAssertTrue(app.buttons["board-session-1"].isSelected)
        XCTAssertEqual(app.staticTexts["inspector-day"].label, spokenDay(-15))
        XCTAssertTrue(app.buttons["state-absent"].isSelected)
        XCTAssertTrue(student("Élève B", in: app).isSelected)
        XCTAssertTrue(app.staticTexts["history-2"].label.contains("absent"))
        XCTAssertFalse(app.staticTexts["history-1"].exists)

        // A button of the day chooses the student too.
        tap(app.buttons["board-session-3"])
        tap(app.buttons["absent-Élève A"])
        XCTAssertEqual(app.buttons["inspector-student"].label, "Élève A")
        XCTAssertTrue(app.buttons["state-absent"].isSelected)
        XCTAssertFalse(kit.isEnabled)
        XCTAssertTrue(app.staticTexts["Indisponible si absent"].exists || kit.label.contains("Indisponible"))
        tap(app.buttons["absent-Élève A"])
        XCTAssertTrue(app.buttons["state-present"].isSelected)
        XCTAssertTrue(kit.isEnabled)

        // From the inspector to the board.
        tap(app.staticTexts["mark-Élève B-2"])
        tap(app.buttons["board-session-3"])
        XCTAssertEqual(app.buttons["inspector-student"].label, "Élève B")
        XCTAssertGreaterThanOrEqual(app.buttons["state-exempt"].frame.height, minimumTarget)
        flipSwitch(kit)
        XCTAssertTrue(app.buttons["kit-Élève B"].isSelected)
        tap(absent)
        // A state chosen by hand: "Absent" has nothing to give back any more.
        tap(app.buttons["state-exempt"])
        XCTAssertTrue(student("Élève B", "dispensé", in: app).waitForExistence(timeout: 10))
        tap(app.buttons["state-absent"])
        XCTAssertTrue(absent.isSelected)
        tap(absent)
        XCTAssertFalse(absent.isSelected)
        XCTAssertFalse(app.buttons["kit-Élève B"].isSelected)
        tap(app.buttons["state-absent"])

        // Validated, corrected, then opened again.
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(total.label, "Élève B, total : 3 absences")
        capture("suivi-inspecteur")
        tap(app.buttons["state-present"])
        XCTAssertEqual(total.label, "Élève B, total : 2 absences")
        flipSwitch(kit)
        XCTAssertEqual(total.label, "Élève B, total : 2 absences, 1 oubli")
        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(app.buttons["kit-Élève B"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["kit-Élève B"].isSelected)
        XCTAssertFalse(app.buttons["absent-Élève B"].isSelected)
        XCTAssertEqual(app.staticTexts["count-present"].label, "27 présents, dont 1 oubli")
    }

    func testTheInspectorClosesAndStaysClosed() {
        guard isPad else { return }
        var app = launch("-demo")

        tap(app.buttons["inspector-toggle"])
        XCTAssertTrue(app.staticTexts["inspector-day"].waitForNonExistence(timeout: 10))
        // The validation goes to the foot of the board, and is there once.
        XCTAssertEqual(app.buttons.matching(identifier: "validate-session").count, 1)
        capture("suivi-sans-inspecteur")
        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["inspector-day"].exists)
        tap(app.buttons["inspector-toggle"])
        XCTAssertTrue(app.staticTexts["inspector-day"].waitForExistence(timeout: 10))
    }

    /// The sidebar and the inspector at once, then the upright iPad.
    func testTheTightBoard() {
        guard isPad else { return }
        let app = launch("-demo")
        let absent = app.buttons["absent-Élève B"]

        tap(absent)
        openSidebar(app)
        XCTAssertTrue(element("sidebar-2de 4", in: app).waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("suivi-serre")
        expectTightBoard(app)

        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 2)
        // Closed at first upright. The sidebar covers the board there.
        let line = element("sidebar-2de 4", in: app)
        if line.exists && line.isHittable { line.tap() }
        Thread.sleep(forTimeInterval: 1)
        tap(app.buttons["inspector-toggle"])
        XCTAssertTrue(app.staticTexts["inspector-day"].waitForExistence(timeout: 10))
        capture("suivi-serre-portrait")
        expectTightBoard(app)
        XCTAssertTrue(absent.isSelected)
        tap(absent)
        XCTAssertFalse(absent.isSelected)
    }

    /// Each change of width leaves the selected session in full between the names and
    /// the totals. With larger text, so that the six sessions no longer fit beside the
    /// sidebar and the inspector: with the 30 of `-demo-long`, each question of the
    /// test takes 8 seconds.
    func testTheSelectedSessionStaysOnScreenWhenTheWidthChanges() {
        guard isPad else { return }
        let app = launch("-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXL")
        let toggle = app.buttons["inspector-toggle"]
        let day = app.staticTexts["inspector-day"]

        XCTAssertTrue(day.waitForExistence(timeout: 10))
        tap(app.buttons["board-session-5"])
        expectSelectedSession(app, "beside the inspector")
        openSidebar(app)
        XCTAssertTrue(element("sidebar-2de 4", in: app).waitForExistence(timeout: 10))
        expectSelectedSession(app, "beside both")
        capture("suivi-serre-defile")
        // The sessions really do not fit there.
        XCTAssertLessThan(
            app.staticTexts["mark-Élève B-1"].frame.minX, student("Élève B", in: app).frame.maxX - 20)
        tap(toggle)
        XCTAssertTrue(day.waitForNonExistence(timeout: 10))
        expectSelectedSession(app, "beside the sidebar")
        tap(toggle)
        XCTAssertTrue(day.waitForExistence(timeout: 10))
        expectSelectedSession(app, "beside both again")
    }

    private func expectSelectedSession(
        _ app: XCUIApplication, _ place: String, file: StaticString = #filePath, line: UInt = #line
    ) {
        // The end of the animations.
        Thread.sleep(forTimeInterval: 1.5)
        // The menu is the last thing beside the name.
        let left = app.buttons["student-menu-Élève B"].frame.maxX
        // The totals are 8 points at least from their left edge.
        let right = app.staticTexts["total-Élève B"].frame.minX - 8
        for id in ["absent-Élève B", "kit-Élève B"] {
            let button = app.buttons[id].frame
            XCTAssertGreaterThanOrEqual(button.minX, left - 1, "\(id) \(place)", file: file, line: line)
            XCTAssertLessThanOrEqual(button.maxX, right + 1, "\(id) \(place)", file: file, line: line)
        }
    }

    /// Absent, without kit and exempt: the longest totals, beside four marks, one of
    /// them "D + O". "Élève D" is exempt from the second session to the fourth.
    func testTheLongestTotals() {
        let app = launch("-demo")

        tap(app.buttons["kit-Élève D"])
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        if isPad {
            tap(app.buttons["board-session-1"])
        } else {
            for _ in 0..<2 { tap(app.buttons["previous-session"]) }
        }
        tap(app.buttons["absent-Élève D"])
        if isPad {
            tap(app.buttons["board-session-5"])
        } else {
            for _ in 0..<4 { tap(app.buttons["next-session"]) }
        }
        XCTAssertEqual(
            app.staticTexts["total-Élève D"].label, "Élève D, total : 1 absence, 1 oubli, dispense")
        if isPad {
            openSidebar(app)
            Thread.sleep(forTimeInterval: 1)
        }
        capture("suivi-totaux")
    }

    /// In the gym, the list matters most.
    func testSixStudentsOnIPhone() {
        guard !isPad else { return }
        let app = launch("-demo")
        let validate = app.buttons["validate-session"]

        XCTAssertTrue(validate.waitForExistence(timeout: 10))
        // Below the last button of a row: 6 points, then the line.
        let bottom = validate.frame.minY - 4
        let shown = ["A", "AA", "AB", "B", "C", "D", "E", "F"].filter {
            app.buttons["absent-Élève \($0)"].frame.maxY + 6 <= bottom
        }
        XCTAssertGreaterThanOrEqual(shown.count, 6, "\(shown)")
        // Nothing became too small for a finger.
        for id in [
            "tab-2de 4", "tab-Tle 6", "sequence-menu", "late-sessions", "previous-session", "session-menu",
            "next-session", "student-Élève A", "student-menu-Élève A", "absent-Élève A", "kit-Élève A",
            "validate-session",
        ] {
            let frame = app.buttons[id].frame
            XCTAssertGreaterThanOrEqual(frame.height, 43.9, id)
            XCTAssertGreaterThanOrEqual(frame.width, 43.9, id)
        }
        // The rows stay in place when "Dispensé" comes and goes, and at the validation.
        let next = app.buttons["absent-Élève E"]
        let top = next.frame.minY
        tap(app.buttons["absent-Élève D"])
        XCTAssertTrue(student("Élève D", "dispensé", in: app).waitForNonExistence(timeout: 10))
        XCTAssertEqual(next.frame.minY, top, accuracy: 0.5)
        tap(app.buttons["absent-Élève D"])
        XCTAssertTrue(student("Élève D", "dispensé", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(next.frame.minY, top, accuracy: 0.5)
        tap(validate)
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(next.frame.minY, top, accuracy: 0.5)
        XCTAssertEqual(app.staticTexts["validation-note"].label, "Les totaux comptent cette séance.")
        capture("suivi-iphone-valide")
    }

    /// On its side, a phone has little height: what is above the students scrolls away.
    func testBoardOfAPhoneOnItsSide() {
        guard !isPad else { return }
        let app = launch("-demo")
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["validate-session"].waitForExistence(timeout: 10))
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 2)
        let validate = app.buttons["validate-session"]
        expectAboveTheTabBar(validate, in: app)
        capture("suivi-iphone-paysage")

        // One small scroll, on the counters, which do nothing.
        let start = app.staticTexts["count-present"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -120)))
        Thread.sleep(forTimeInterval: 1)
        let (top, bottom) = (app.buttons["tab-2de 4"].frame.maxY, validate.frame.minY - 4)
        let shown = ["A", "AA", "AB", "B", "C", "D", "E", "F"].filter {
            let frame = app.buttons["absent-Élève \($0)"].frame
            return frame.minY - 6 >= top && frame.maxY + 6 <= bottom
        }
        XCTAssertGreaterThanOrEqual(shown.count, 2, "\(shown)")
        capture("suivi-iphone-paysage-defile")

        let absent = app.buttons["absent-Élève \(shown.last ?? "A")"]
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        tap(absent)
        XCTAssertFalse(absent.isSelected)
        // A fast swipe goes past many students, not a few at a time: this one is the 15th.
        let far = app.buttons["absent-Élève M"]
        XCTAssertGreaterThan(far.frame.minY, validate.frame.minY)
        // On the names: a swipe of the whole screen starts on the validation button here.
        let corner = app.coordinate(withNormalizedOffset: .zero)
        let low = corner.withOffset(CGVector(dx: absent.frame.minX - 200, dy: bottom - 10))
        let high = corner.withOffset(CGVector(dx: absent.frame.minX - 200, dy: top + 10))
        for _ in 0..<3 where far.frame.minY >= validate.frame.minY {
            low.press(forDuration: 0.01, thenDragTo: high, withVelocity: .fast, thenHoldForDuration: 0)
            Thread.sleep(forTimeInterval: 1.5)
        }
        XCTAssertLessThan(far.frame.minY, validate.frame.minY)
        // The full table has room for its rows too.
        tap(app.buttons["table-toggle"])
        XCTAssertTrue(app.buttons["board-session-3"].waitForExistence(timeout: 10))
        capture("suivi-iphone-paysage-tableau")
        tap(app.buttons["table-toggle"])
        tap(validate)
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
    }

    /// With the largest text, both ways.
    func testValidationOfAPhoneWithTheLargestText() {
        guard !isPad else { return }
        let app = launch(
            "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL")
        defer { XCUIDevice.shared.orientation = .portrait }
        let validate = app.buttons["validate-session"]
        XCTAssertTrue(validate.waitForExistence(timeout: 10))
        expectAboveTheTabBar(validate, in: app)
        capture("suivi-iphone-tres-grand-texte")

        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 2)
        expectAboveTheTabBar(validate, in: app)
        capture("suivi-iphone-tres-grand-texte-paysage")
        let absent = app.buttons["absent-Élève A"]
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        tap(validate)
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
    }

    private func expectAboveTheTabBar(_ button: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(button.isHittable)
        let tabs = app.tabBars.buttons.allElementsBoundByIndex
        XCTAssertEqual(tabs.count, 5)
        for tab in tabs {
            XCTAssertLessThanOrEqual(button.frame.maxY, tab.frame.minY, "\(button.frame) meets \(tab.frame)")
        }
    }

    private func expectTightBoard(_ app: XCUIApplication) {
        for button in [app.buttons["absent-Élève B"], app.buttons["kit-Élève AA"]] {
            XCTAssertTrue(button.isHittable)
            XCTAssertGreaterThanOrEqual(button.frame.width, minimumTarget)
            XCTAssertGreaterThanOrEqual(button.frame.height, minimumTarget)
        }
        // Read in full, whatever the button shows.
        XCTAssertEqual(app.buttons["absent-Élève B"].label, "Absent, Élève B")
        XCTAssertTrue(app.staticTexts["mark-Élève B-2"].isHittable)
    }

    func testFullTableOnIPhone() {
        guard !isPad else { return }
        let app = launch("-demo")
        let toggle = app.buttons["table-toggle"]

        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Tableau")
        tap(toggle)
        XCTAssertTrue(app.buttons["board-session-3"].waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.label, "Jour")
        XCTAssertFalse(app.buttons["absent-Élève B"].exists)
        XCTAssertFalse(app.buttons["validate-session"].exists)
        // Between the names and the totals. Not `isHittable`, which is also true of what
        // is hidden under the names.
        let names = student("Élève B", in: app).frame
        let totals = app.staticTexts["total-Élève B"].frame
        func isShown(_ number: Int) -> Bool {
            let mark = app.staticTexts["mark-Élève B-\(number)"].frame
            return mark.width > 40 && mark.minX >= names.maxX - 1 && mark.maxX <= totals.minX + 1
        }
        let shown = (1...6).filter { isShown($0) }
        XCTAssertGreaterThanOrEqual(shown.count, 3, "\(shown)")
        XCTAssertFalse(shown.contains(1), "\(shown)")
        capture("suivi-tableau")

        // The marks scroll with their dates, the names stay. The drag starts on a mark:
        // a swipe over the whole screen can start on the names.
        let mark = app.staticTexts["mark-Élève B-2"]
        let left = mark.frame.minX
        let start = mark.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 150, dy: 0)))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertGreaterThan(mark.frame.minX, left + 30)
        XCTAssertTrue(isShown(1))
        let date = app.buttons["board-session-1"].frame
        XCTAssertEqual(date.midX, app.staticTexts["mark-Élève B-1"].frame.midX, accuracy: 1)
        XCTAssertEqual(student("Élève B", in: app).frame.minX, names.minX, accuracy: 0.5)
        // The dates stay when the students scroll.
        app.swipeUp()
        XCTAssertEqual(app.buttons["board-session-1"].frame.minY, date.minY, accuracy: 0.5)
        capture("suivi-tableau-defile")
        app.swipeUp()

        // A mark opens the list of its day, on its student.
        tap(app.staticTexts["mark-Élève Z-2"])
        XCTAssertTrue(app.buttons["absent-Élève Z"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["session-menu"].label.contains(", 2 sur 6"))
        XCTAssertTrue(app.buttons["absent-Élève Z"].isHittable)
        tap(app.buttons["absent-Élève Z"])
        XCTAssertTrue(app.buttons["absent-Élève Z"].isSelected)
        tap(toggle)
        XCTAssertEqual(
            app.staticTexts["mark-Élève Z-2"].label, "Élève Z, \(spokenDay(-8)), absent")
        tap(toggle)
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
    }

    func testFullTableOfALongSequence() {
        guard !isPad else { return }
        let app = launch("-demo-long")

        tap(app.buttons["table-toggle"])
        XCTAssertTrue(app.staticTexts["mark-Élève A-20"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["mark-Élève A-20"].isHittable)
        capture("suivi-tableau-long")
    }

    func testFullTableInDarkMode() {
        guard !isPad else { return }
        let app = launch("-demo", "-dark")

        tap(app.buttons["table-toggle"])
        XCTAssertTrue(app.buttons["board-session-3"].waitForExistence(timeout: 10))
        capture("suivi-tableau-sombre")
    }

    func testBoardInDarkMode() {
        let app = launch("-demo", "-dark")

        tap(app.buttons["absent-Élève B"])
        tap(app.buttons["kit-Élève AA"])
        XCTAssertTrue(app.buttons["kit-Élève AA"].isSelected)
        capture("suivi-sombre")
        guard isPad else { return }
        tap(app.buttons["inspector-toggle"])
        XCTAssertTrue(app.staticTexts["inspector-day"].waitForNonExistence(timeout: 10))
        capture("suivi-sans-inspecteur-sombre")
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
        let date = Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today
        let style = Date.FormatStyle(
            locale: Locale(identifier: "fr_FR"), calendar: Calendar(identifier: .gregorian))
        let text = date.formatted(style.day().month(.wide))
        return text.hasPrefix("1 ") ? "1er " + text.dropFirst(2) : text
    }
}
