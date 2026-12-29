import XCTest

/// Whole lessons, from home to the data found again. In `-demo-lesson`, "2de 4" has
/// 30 students and the third session of badminton today. "Élève B" was absent in the
/// two sessions before. `-demo-limits` has "2de 1", one student with a long name in a
/// sequence with a long title, and "2de 0", without students.
final class FullLessonTests: UITestCase {
    func testFullLesson() {
        var app = launch("-demo-lesson", atHome: true)
        // Asked again of the app each time: it is launched twice.
        var session: XCUIElement { app.buttons["home-session-2de 4-3"] }
        var absentA: XCUIElement { app.buttons["absent-Élève A"] }
        XCTAssertTrue(session.waitForExistence(timeout: 20))
        capture("cours-accueil")

        // From home to the board, in two actions at most.
        var actionCount = 0
        while !session.isHittable && actionCount < 3 {
            app.swipeUp()
            actionCount += 1
        }
        session.tap()
        actionCount += 1
        XCTAssertTrue(absentA.waitForExistence(timeout: 10))
        XCTAssertLessThanOrEqual(actionCount, 2)
        XCTAssertEqual(app.staticTexts["count-present"].label, "30 présents")

        // The session before is beside the names, and opens.
        let lastWeek = app.staticTexts["mark-Élève B-2"]
        XCTAssertTrue(lastWeek.exists)
        XCTAssertEqual(lastWeek.label, "Élève B, 8 décembre, absent")
        tap(isPad ? app.buttons["board-session-2"] : app.buttons["previous-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["absent-Élève B"].isSelected)
        capture("cours-seance-precedente")
        tap(isPad ? app.buttons["board-session-3"] : app.buttons["next-session"])
        XCTAssertTrue(app.buttons["validate-session"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["absent-Élève B"].isSelected)

        // An absence, two forgotten kits and an exemption.
        tap(absentA)
        tap(app.buttons["kit-Élève AA"])
        tap(app.buttons["kit-Élève AC"])
        tap(student("Élève AB", in: app))
        scroll(to: app.buttons["add-exemption"], in: app)
        tap(app.buttons["add-exemption"])
        tap(app.buttons["save-exemption"])
        XCTAssertTrue(app.buttons["save-exemption"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["exemption-1"].waitForExistence(timeout: 10))
        closeCard(in: app)
        XCTAssertTrue(student("Élève AB", "dispensé", in: app).waitForExistence(timeout: 10))
        expectCounts("28 présents, dont 2 oublis", "1 absent", "1 dispensé", in: app)
        capture("cours-saisie")

        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["total-Élève A"].label, "Élève A, total : 1 absence")
        XCTAssertEqual(app.staticTexts["total-Élève AA"].label, "Élève AA, total : 1 oubli")
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 2 absences")

        // Corrected once validated: "Élève AA" was not there.
        tap(app.buttons["absent-Élève AA"])
        XCTAssertEqual(app.staticTexts["total-Élève AA"].label, "Élève AA, total : 1 absence")
        expectCounts("27 présents, dont 1 oubli", "2 absents", "1 dispensé", in: app)

        app.terminate()
        app = launch("-demo-keep", atHome: true)
        XCTAssertTrue(session.waitForExistence(timeout: 20))
        XCTAssertTrue(session.label.hasSuffix("séance validée"), session.label)
        tap(session)
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        XCTAssertTrue(absentA.isSelected)
        XCTAssertTrue(app.buttons["absent-Élève AA"].isSelected)
        XCTAssertTrue(app.buttons["kit-Élève AC"].isSelected)
        XCTAssertTrue(student("Élève AB", "dispensé", in: app).exists)
        expectCounts("27 présents, dont 1 oubli", "2 absents", "1 dispensé", in: app)
        XCTAssertEqual(app.staticTexts["total-Élève AA"].label, "Élève AA, total : 1 absence")
        XCTAssertEqual(app.staticTexts["total-Élève AC"].label, "Élève AC, total : 1 oubli")
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 2 absences")
        capture("cours-relance")
        tap(student("Élève AB", in: app))
        XCTAssertTrue(element("year-exemptions", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(element("year-exemptions", in: app).label, "Séances dispensées : 1")
        closeCard(in: app)
    }

    /// A phone call in the middle of the roll, then the app closed by the system.
    func testAnInterruptionLosesNothing() {
        var app = launch("-demo")
        var absentA: XCUIElement { app.buttons["absent-Élève A"] }
        var kitB: XCUIElement { app.buttons["kit-Élève B"] }

        // Not the session shown first.
        tap(isPad ? app.buttons["board-session-4"] : app.buttons["next-session"])
        tap(absentA)
        tap(kitB)
        leave(app)
        app.activate()
        XCTAssertTrue(absentA.waitForExistence(timeout: 10))
        XCTAssertTrue(absentA.isSelected)
        XCTAssertTrue(kitB.isSelected)
        XCTAssertTrue(app.buttons["validate-session"].exists)
        if isPad {
            XCTAssertTrue(app.buttons["board-session-4"].isSelected)
        } else {
            XCTAssertTrue(app.buttons["session-menu"].label.contains(", 4 sur 6"))
        }
        // The roll goes on.
        tap(app.buttons["absent-Élève AA"])

        leave(app)
        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(absentA.waitForExistence(timeout: 10))
        // Again on the late session, which has no mark.
        XCTAssertFalse(absentA.isSelected)
        tap(isPad ? app.buttons["board-session-4"] : app.buttons["next-session"])
        XCTAssertTrue(absentA.isSelected)
        XCTAssertTrue(app.buttons["absent-Élève AA"].isSelected)
        XCTAssertTrue(kitB.isSelected)
        XCTAssertTrue(app.buttons["validate-session"].exists)
    }

    // MARK: Limits

    func testOneStudentWithALongNameAndNone() {
        let name = "Élève Prénom-Composé De La Particule-Interminable"
        let app = launch("-demo-limits", atHome: true)

        tap(app.buttons["home-session-2de 1-1"])
        let absent = app.buttons["absent-\(name)"]
        XCTAssertTrue(absent.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["count-present"].label, "1 présent")
        let title = app.staticTexts["sequence-title"]
        XCTAssertTrue(title.label.hasPrefix("Construire le point"))
        // On a phone, it goes on more than one line rather than being cut.
        if !isPad { XCTAssertGreaterThan(title.frame.height, 30) }
        // The name leaves their place to the menu and the buttons.
        let nameFrame = student(name, in: app).frame
        let menuFrame = app.buttons["student-menu-\(name)"].frame
        XCTAssertLessThanOrEqual(nameFrame.maxX, menuFrame.minX + 1)
        XCTAssertLessThanOrEqual(menuFrame.maxX, absent.frame.minX + 1)
        for button in [absent, app.buttons["kit-\(name)"], app.buttons["student-menu-\(name)"]] {
            XCTAssertGreaterThanOrEqual(button.frame.width, minimumTarget)
            XCTAssertGreaterThanOrEqual(button.frame.height, minimumTarget)
        }
        tap(absent)
        XCTAssertEqual(app.staticTexts["count-present"].label, "0 présent")
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["total-\(name)"].label, "\(name), total : 1 absence")
        capture("limite-un-eleve")
        tap(student(name, in: app))
        XCTAssertTrue(element("card-name", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(element("card-name", in: app).label, name)
        capture("limite-nom-long-fiche")
        closeCard(in: app)

        // Without students: how to add them, and nothing to validate.
        tap(app.buttons["tab-2de 0"])
        XCTAssertTrue(app.buttons["paste-list"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["sequence-activity"].label, "Escalade")
        XCTAssertFalse(app.buttons["validate-session"].exists)
        capture("limite-sans-eleve")
    }

    /// The largest text before the accessibility sizes: the long title stays whole.
    func testALongTitleWithLargerText() {
        let app = launch("-demo-limits", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL")

        tap(app.buttons["tab-2de 1"])
        let title = app.staticTexts["sequence-title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertTrue(title.label.hasSuffix("près du filet"), title.label)
        // Three lines at least on a phone. The capture shows the end of the title.
        if !isPad { XCTAssertGreaterThan(title.frame.height, 60) }
        XCTAssertTrue(app.buttons["absent-Élève Prénom-Composé De La Particule-Interminable"].isHittable)
        capture("limite-titre-grand-texte")
    }

    /// Beside another app, an iPad gives the app the width of a phone.
    func testANarrowWindowOnIPad() {
        guard isPad else { return }
        let app = launch("-demo", "-narrow-window")
        let absent = app.buttons["absent-Élève B"]

        XCTAssertTrue(absent.waitForExistence(timeout: 10))
        // The screen of a phone: one session at a time, and the full table.
        XCTAssertTrue(app.buttons["table-toggle"].exists)
        XCTAssertFalse(app.buttons["inspector-toggle"].exists)
        let targets = [
            "absent-Élève B", "kit-Élève B", "student-menu-Élève B", "session-menu", "sequence-menu",
            "validate-session",
        ]
        for id in targets {
            let button = app.buttons[id]
            XCTAssertTrue(button.isHittable, id)
            XCTAssertGreaterThanOrEqual(button.frame.minX, 0, id)
            XCTAssertLessThanOrEqual(button.frame.maxX, 375, id)
            XCTAssertGreaterThanOrEqual(button.frame.height, minimumTarget, id)
        }
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        capture("fenetre-etroite")
        tap(app.buttons["table-toggle"])
        XCTAssertTrue(app.buttons["board-session-3"].waitForExistence(timeout: 10))
        capture("fenetre-etroite-tableau")
        tap(app.buttons["table-toggle"])
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
    }

    // MARK: Steps

    private func expectCounts(
        _ present: String, _ absent: String, _ exempt: String, in app: XCUIApplication,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        for (id, text) in [("count-present", present), ("count-absent", absent), ("count-exempt", exempt)] {
            XCTAssertEqual(app.staticTexts[id].label, text, file: file, line: line)
        }
    }

    private func leave(_ app: XCUIApplication) {
        XCUIDevice.shared.press(.home)
        // A slow simulator once took more than 10 seconds to tell it. The state changes
        // only while something waits for it, never during a plain sleep.
        var hasLeft: Bool { [.runningBackground, .runningBackgroundSuspended].contains(app.state) }
        for _ in 0..<15 where !hasLeft { _ = app.wait(for: .runningBackground, timeout: 2) }
        XCTAssertTrue(hasLeft, "app state: \(app.state.rawValue)")
    }

    private func closeCard(in app: XCUIApplication) {
        tap(app.buttons["close-card"])
        XCTAssertTrue(app.buttons["close-card"].waitForNonExistence(timeout: 10))
    }

    private func scroll(to element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
    }
}
