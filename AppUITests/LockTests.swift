import XCTest

/// `-auth-ok` and `-auth-fails` stand in for Face ID and the passcode: the answers
/// follow the arguments, and the last one repeats. `-lock-on` starts with the lock
/// on, `-no-passcode` is a device without any.
final class LockTests: UITestCase {
    func testTurningTheLockOnAndOff() {
        var app = launch("-demo", "-auth-ok")
        openLock(in: app)
        let setting = app.switches["lock-setting"]
        XCTAssertTrue(setting.waitForExistence(timeout: 10))
        XCTAssertGreaterThanOrEqual(setting.frame.height, 44)
        waitForValue("0", of: setting)
        flip(setting)
        waitForValue("1", of: setting)
        capture("verrouillage-reglage")

        // Asked again at the next launch, at once.
        app.terminate()
        app = launch("-demo-keep", "-auth-ok")
        openLock(in: app)
        waitForValue("1", of: app.switches["lock-setting"])
        flip(app.switches["lock-setting"])
        waitForValue("0", of: app.switches["lock-setting"])
        tap(app.buttons["close-lock"])
        XCTAssertTrue(app.buttons["close-lock"].waitForNonExistence(timeout: 10))
    }

    func testARefusalKeepsTheLockOff() {
        let app = launch("-demo", "-auth-fails")
        openLock(in: app)
        let setting = app.switches["lock-setting"]
        XCTAssertTrue(setting.waitForExistence(timeout: 10))
        flip(setting)
        XCTAssertTrue(app.staticTexts["authentication-failed"].waitForExistence(timeout: 10))
        waitForValue("0", of: setting)
    }

    func testALockedAppShowsNothing() {
        let app = launch("-demo", "-lock-on", "-auth-fails", "-auth-ok")
        XCTAssertTrue(app.buttons["unlock"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["authentication-failed"].exists)
        XCTAssertGreaterThanOrEqual(app.buttons["unlock"].frame.height, 44)
        XCTAssertFalse(app.buttons["tab-2de 4"].exists)
        capture("verrouillage")

        tap(app.buttons["unlock"])
        XCTAssertTrue(app.buttons["tab-2de 4"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["lock-cover"].exists)
        XCTAssertTrue(app.buttons["tab-2de 4"].isHittable)
    }

    func testLockedInDarkModeWithLargeText() {
        let app = launch(
            "-demo", "-lock-on", "-auth-fails", "-dark",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")
        XCTAssertTrue(app.buttons["unlock"].waitForExistence(timeout: 10))
        capture("verrouillage-sombre-grand-texte")
    }

    /// The sheet and what was typed in it are found again.
    func testLeavingLocksAndLosesNothing() {
        let app = launch("-demo", "-lock-on", "-auth-ok", "-auth-fails", "-auth-ok")
        tap(app.buttons["add-menu"])
        tap(app.buttons["Nouvelle classe"])
        let name = app.textFields["class-name"]
        tap(name)
        closeKeyboardTip(app)
        name.typeText("1re 5")

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 2)
        app.activate()
        XCTAssertTrue(app.buttons["unlock"].waitForExistence(timeout: 10))
        XCTAssertFalse(name.exists)
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        capture("verrouillage-sur-une-feuille")

        tap(app.buttons["unlock"])
        XCTAssertTrue(name.waitForExistence(timeout: 10))
        XCTAssertEqual(name.value as? String, "1re 5")
        tap(app.buttons["save-class"])
        XCTAssertTrue(app.buttons["tab-1re 5"].waitForExistence(timeout: 10))
    }

    func testADeviceWithoutPasscodeCannotLock() {
        let app = launch("-demo", "-no-passcode")
        openLock(in: app)
        let text = app.staticTexts["needs-passcode"]
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertEqual(text.label, "Ajoute d’abord un code à cet appareil.")
        XCTAssertFalse(app.switches["lock-setting"].isEnabled)
        capture("verrouillage-sans-code")
    }

    func testARemovedPasscodeTurnsTheLockOff() {
        let app = launch("-demo", "-lock-on", "-no-passcode")
        let text = app.staticTexts["passcode-removed"]
        XCTAssertTrue(text.waitForExistence(timeout: 10))
        XCTAssertEqual(text.label, "Cet appareil n'a plus de code. Le verrouillage est désactivé.")
        capture("verrouillage-code-retire")
        tap(app.buttons["continue-unlocked"])
        openLock(in: app)
        XCTAssertTrue(app.staticTexts["needs-passcode"].waitForExistence(timeout: 10))
        waitForValue("0", of: app.switches["lock-setting"])
    }

    /// Diagnostic: the same steps many times, some on a busy machine.
    func testDiagnosticRepeats() {
        var missed = 0
        let trace = URL(fileURLWithPath: "/tmp/sensei-diag.log")
        for turn in 0..<28 {
            try? FileManager.default.removeItem(at: trace)
            let stall = ["", "", "-stall-tap", "-stall-launch"][turn % 4]
            let app = launch("-demo", "-lock-on", "-auth-fails", "-auth-ok", stall)
            continueAfterFailure = true
            let found = app.buttons["unlock"].waitForExistence(timeout: 30)
            _ = app.buttons["tab-2de 4"].exists
            let t1 = Date()
            app.buttons["unlock"].tap()
            let t2 = Date()
            let tab = app.buttons["tab-2de 4"].waitForExistence(timeout: 10)
            NSLog("DIAG turn=\(turn) stall=\(stall) unlock=\(found) tap=\(t2.timeIntervalSince(t1)) tab=\(tab) after=\(Date().timeIntervalSince(t2))")
            if !tab {
                missed += 1
                capture("diag-miss-\(turn)-a")
                for line in app.debugDescription.split(separator: "\n").prefix(50) { NSLog("DIAGTREE \(turn) \(line)") }
                let late = app.buttons["tab-2de 4"].waitForExistence(timeout: 20)
                NSLog("DIAG turn=\(turn) later tab=\(late) cover=\(app.staticTexts["lock-cover"].exists) unlock=\(app.buttons["unlock"].exists)")
                capture("diag-miss-\(turn)-b")
            }
            if !tab || turn < 4 {
                for line in ((try? String(contentsOf: trace, encoding: .utf8)) ?? "no trace").split(separator: "\n") { NSLog("DIAGTRACE \(turn) \(line)") }
            }
            app.terminate()
        }
        XCTAssertEqual(missed, 0)
    }

    // MARK: Steps

    private func openLock(in app: XCUIApplication) {
        tap(app.buttons["more-menu"])
        tap(app.buttons["Verrouillage"])
    }

    /// The row holds the switch itself, and a tap in its middle does nothing.
    private func flip(_ setting: XCUIElement) {
        XCTAssertTrue(setting.waitForExistence(timeout: 10))
        let inner = setting.switches.firstMatch
        (inner.exists ? inner : setting).tap()
    }

    private func waitForValue(_ value: String, of element: XCUIElement) {
        let changed = expectation(for: NSPredicate(format: "value == %@", value), evaluatedWith: element)
        wait(for: [changed], timeout: 10)
    }
}
