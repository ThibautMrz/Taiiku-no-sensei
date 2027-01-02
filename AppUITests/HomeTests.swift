import XCTest

/// The app as it opens for the teacher. In the demo data, "2de 4" had badminton
/// yesterday: its third session, not validated, and the only late one. `-demo-long`
/// has one class, "1re 2", whose 20th session is today.
final class HomeTests: UITestCase {
    /// One tap at home is enough.
    func testALateSessionOpensItsBoard() {
        let app = launch("-demo", atHome: true)

        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["home-title"].label, "EPS Lycée")
        XCTAssertEqual(element("home-no-session", in: app).label, "Aucune séance aujourd’hui")
        XCTAssertTrue(app.staticTexts["1 séance à valider"].exists)
        XCTAssertGreaterThanOrEqual(app.buttons["tile-classes"].frame.height, minimumTarget)
        XCTAssertFalse(app.buttons["backup-reminder"].exists)
        capture("accueil")

        let late = app.buttons["home-late-2de 4-3"]
        XCTAssertTrue(late.waitForExistence(timeout: 10))
        XCTAssertTrue(late.label.contains("Badminton · Séance 3/6"))
        XCTAssertTrue(late.label.contains("à valider"))
        XCTAssertGreaterThanOrEqual(late.frame.height, minimumTarget)
        scrollTo(late, in: app)
        late.tap()
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-2de 4"].isSelected)
        XCTAssertTrue(app.buttons["late-sessions"].exists)

        // Validated, it is no longer at home.
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        go(to: "Accueil", "section-home", in: app)
        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        XCTAssertTrue(late.waitForNonExistence(timeout: 10))
    }

    /// "2de 4" has two late sessions here: the board opens on the one chosen at
    /// home, the second, and not on the third, which it shows first by itself.
    func testAnotherSessionThanTheFirstShownOpens() {
        let app = launch("-demo-late", atHome: true)

        XCTAssertTrue(app.buttons["home-late-2de 4-3"].waitForExistence(timeout: 10))
        let late = app.buttons["home-late-2de 4-2"]
        scrollTo(late, in: app)
        tap(late)
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-2de 4"].isSelected)
        if isPad {
            XCTAssertTrue(app.buttons["board-session-2"].isSelected)
            XCTAssertFalse(app.buttons["board-session-3"].isSelected)
        } else {
            XCTAssertTrue(app.buttons["session-menu"].label.contains(", 2 sur 6"))
        }
        // Absent that day, and present in the third session.
        XCTAssertTrue(app.buttons["absent-Élève B"].isSelected)
    }

    func testTheSessionOfTheDayOpensItsBoard() {
        let app = launch("-demo-long", atHome: true)
        let session = app.buttons["home-session-1re 2-20"]

        XCTAssertTrue(session.waitForExistence(timeout: 20))
        XCTAssertTrue(session.label.contains("Musculation · Séance 20/30"))
        capture("accueil-seance-du-jour")

        // Another day of the week, then today again.
        let days = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'week-day-'"))
        let today = days.matching(NSPredicate(format: "label CONTAINS 'aujourd’hui'")).firstMatch
        let other = days.matching(NSPredicate(format: "NOT label CONTAINS 'aujourd’hui'")).firstMatch
        XCTAssertTrue(today.isSelected)
        XCTAssertGreaterThanOrEqual(today.frame.height, minimumTarget)
        XCTAssertGreaterThanOrEqual(today.frame.width, minimumTarget)
        tap(other)
        XCTAssertTrue(other.isSelected)
        XCTAssertEqual(element("home-no-session", in: app).label, "Aucune séance ce jour-là")
        XCTAssertFalse(session.exists)
        // Another section, then back: still the day that was picked.
        go(to: "Plus", "section-more", in: app)
        XCTAssertTrue(app.buttons["more-backup"].waitForExistence(timeout: 10))
        go(to: "Accueil", "section-home", in: app)
        XCTAssertTrue(other.waitForExistence(timeout: 10))
        XCTAssertTrue(other.isSelected)
        tap(today)

        tap(session)
        XCTAssertTrue(app.buttons["absent-Élève A"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["tab-1re 2"].isSelected)
        XCTAssertTrue(app.buttons["validate-session"].exists)
    }

    /// The class, the session picked and the memory of the marks stay.
    func testGoingThroughTheSectionsKeepsTheBoard() {
        let app = launch("-demo", atHome: true)
        let absent = app.buttons["absent-Élève B"]
        let kit = app.buttons["kit-Élève B"]

        // The tile shows all the classes; one of them opens its board.
        tap(app.buttons["tile-classes"])
        tap(app.buttons["list-2de 4"])
        tap(isPad ? app.buttons["board-session-4"] : app.buttons["next-session"])
        tap(kit)
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        go(to: "Plus", "section-more", in: app)
        XCTAssertTrue(app.buttons["more-backup"].waitForExistence(timeout: 10))
        go(to: "Accueil", "section-home", in: app)
        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        go(to: "Classes", "section-classes", in: app)
        XCTAssertTrue(absent.waitForExistence(timeout: 10))
        // Still the fourth session: the third has no mark.
        XCTAssertTrue(absent.isSelected)
        tap(absent)
        XCTAssertFalse(absent.isSelected)
        XCTAssertTrue(kit.isSelected)

        tap(app.buttons["tab-Tle 6"])
        go(to: "Accueil", "section-home", in: app)
        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        go(to: "Classes", "section-classes", in: app)
        XCTAssertTrue(app.buttons["tab-Tle 6"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-Tle 6"].isSelected)
    }

    func testWithoutAnyClass() {
        let app = launch("-demo-empty", atHome: true)

        XCTAssertTrue(app.buttons["home-create-class"].waitForExistence(timeout: 10))
        XCTAssertFalse(element("home-no-session", in: app).exists)
        XCTAssertFalse(app.buttons["backup-reminder"].exists)
        capture("accueil-vide")

        tap(app.buttons["home-create-class"])
        tap(app.textFields["class-name"])
        app.textFields["class-name"].typeText("2de 9")
        closeKeyboardTip(app)
        tap(app.buttons["save-class"])
        // Opened, to add its students.
        XCTAssertTrue(app.buttons["tab-2de 9"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["paste-list"].exists)
        go(to: "Accueil", "section-home", in: app)
        XCTAssertTrue(element("home-no-session", in: app).waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["home-create-class"].exists)
    }

    func testMoreOpensItsThreeScreens() {
        let app = launch("-demo", "-auth-ok", atHome: true)

        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        go(to: "Plus", "section-more", in: app)
        let backup = app.buttons["more-backup"]
        XCTAssertTrue(backup.waitForExistence(timeout: 10))
        XCTAssertTrue(backup.label.contains("Copie du "))
        capture("plus")

        tap(app.buttons["more-archives"])
        tap(app.buttons["close-archives"])
        XCTAssertTrue(app.buttons["close-archives"].waitForNonExistence(timeout: 10))
        // The last row is under the edge of an iPhone.
        let lock = app.buttons["more-lock"]
        scroll(to: lock, in: app)
        XCTAssertTrue(lock.label.contains("Désactivé"))
        XCTAssertGreaterThanOrEqual(lock.frame.height, minimumTarget)
        tap(lock)
        XCTAssertTrue(app.switches["lock-setting"].waitForExistence(timeout: 10))
        tap(app.buttons["close-lock"])
        XCTAssertTrue(app.buttons["close-lock"].waitForNonExistence(timeout: 10))
        tap(backup)
        XCTAssertTrue(app.buttons["create-backup"].waitForExistence(timeout: 10))
        tap(app.buttons["close-backup"])
        XCTAssertTrue(app.buttons["close-backup"].waitForNonExistence(timeout: 10))
    }

    func testTheReminderOpensTheBackup() {
        let app = launch("-demo", "-no-backup", atHome: true)

        let reminder = app.buttons["backup-reminder"]
        XCTAssertTrue(reminder.waitForExistence(timeout: 10))
        XCTAssertTrue(reminder.label.contains("Aucune sauvegarde pour le moment"))
        capture("accueil-rappel")
        tap(reminder)
        XCTAssertTrue(app.buttons["create-backup"].waitForExistence(timeout: 10))
    }

    /// There is no sidebar on iPhone.
    func testTheSidebarOpensAClass() {
        guard isPad else { return }
        let app = launch("-demo", atHome: true)

        let line = element("sidebar-2de 4", in: app)
        XCTAssertTrue(line.waitForExistence(timeout: 10))
        XCTAssertTrue(line.label.contains("Badminton"))
        element("sidebar-Tle 6", in: app).tap()
        XCTAssertTrue(app.buttons["tab-Tle 6"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["tab-Tle 6"].isSelected)
        capture("classes-sans-barre-laterale")
        go(to: "Classes", "section-classes", in: app)
        capture("classes-barre-laterale")
    }

    /// Upright, the sidebar covers the screen: it closes once something is chosen.
    func testTheSidebarOfAnUprightIPad() {
        guard isPad else { return }
        let app = launch("-demo", atHome: true)
        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        XCUIDevice.shared.orientation = .portrait
        Thread.sleep(forTimeInterval: 2)
        capture("accueil-portrait")

        let line = element("sidebar-2de 4", in: app)
        if !line.exists || !line.isHittable { openSidebar(app) }
        tap(line)
        let absent = app.buttons["absent-Élève B"]
        XCTAssertTrue(absent.waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(line.exists && line.isHittable)

        // The same line again: nothing to open, but the sidebar closes too.
        openSidebar(app)
        tap(line)
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(line.exists && line.isHittable)
        tap(absent)
        XCTAssertTrue(absent.isSelected)
        capture("classes-portrait")
    }

    func testHomeInDarkMode() {
        let app = launch("-demo", "-dark", atHome: true)

        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        capture("accueil-sombre")
        go(to: "Plus", "section-more", in: app)
        XCTAssertTrue(app.buttons["more-backup"].waitForExistence(timeout: 10))
        capture("plus-sombre")
    }

    func testHomeWithLargeText() {
        let app = launch(
            "-demo", "-old-backup", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityL", atHome: true)

        XCTAssertTrue(app.staticTexts["home-title"].waitForExistence(timeout: 10))
        // One under the other.
        let (classes, backup) = (app.buttons["tile-classes"].frame, app.buttons["tile-backup"].frame)
        XCTAssertGreaterThanOrEqual(backup.minY, classes.maxY)
        capture("accueil-grand-texte")
        app.swipeUp()
        capture("accueil-grand-texte-defile")
        app.swipeUp()
        capture("accueil-grand-texte-fin")
    }

    // MARK: Steps

    /// With the tabs on iPhone, or with the sidebar, opened first when it is hidden.
    private func go(to title: String, _ id: String, in app: XCUIApplication) {
        guard isPad else {
            tap(app.tabBars.buttons[title])
            return
        }
        let line = element(id, in: app)
        if !line.exists || !line.isHittable { openSidebar(app) }
        tap(line)
    }

    private func scrollTo(_ button: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<3 where !button.isHittable { app.swipeUp() }
    }
}
