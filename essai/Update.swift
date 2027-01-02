
extension BackupTests {
    private var lesson: String { "home-grid-2de 2-3" }
    private var goal: String { "Construire l’attaque en trois touches et appeler le ballon avant la passe." }

    /// Version 1.0.
    func testUpdate1WritesTheOldData() {
        let app = launch("-demo-planning", "-backup-file")
        openBackup(in: app)
        createBackup(in: app)
        capture("maj-1-ancienne-sauvegarde")
        app.terminate()
    }

    /// Version 1.1, installed over 1.0: the same database.
    func testUpdate2KeepsTheData() {
        var app = launch("-demo-keep", atHome: true)
        openLesson(in: app)
        capture("maj-2-seance-conservee")
        tap(app.buttons["session-notebook"])
        let text = app.textViews["notebook-text"]
        tap(text)
        closeKeyboardTip(app)
        text.typeText("Note fictive")
        tap(app.buttons["notebook-close"])
        XCTAssertTrue(app.buttons["notebook-close"].waitForNonExistence(timeout: 10))
        app.terminate()
        app = launch("-demo-keep", atHome: true)
        openLesson(in: app)
        tap(app.buttons["session-notebook"])
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertEqual(text.value as? String, "Note fictive")
        capture("maj-2-carnet")
        app.terminate()
    }

    /// Version 1.1, emptied: the file made by 1.0.
    func testUpdate3RestoresTheOldBackup() {
        var app = launch("-demo-empty", "-backup-file")
        openBackup(in: app)
        tap(app.buttons["restore-backup"])
        XCTAssertTrue(app.buttons["confirm-restore"].waitForExistence(timeout: 20))
        capture("maj-3-compte")
        tap(app.buttons["confirm-restore"])
        waitForSuccess("Sauvegarde restaurée.", in: app)
        app.terminate()
        app = launch("-demo-keep", atHome: true)
        openLesson(in: app)
        capture("maj-3-seance-restauree")
        app.terminate()
    }

    private func openLesson(in app: XCUIApplication) {
        let button = app.buttons[lesson]
        XCTAssertTrue(button.waitForExistence(timeout: 20))
        scroll(to: button, in: app)
        tap(button)
        XCTAssertTrue(app.staticTexts["plan-day"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts[goal].waitForExistence(timeout: 10))
    }
}
