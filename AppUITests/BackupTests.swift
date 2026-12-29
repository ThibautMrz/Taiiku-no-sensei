import XCTest

/// `-backup-file` stands in for the file pickers of the system: one file, written
/// and read at once. The demo data comes with a backup made today, `-old-backup`
/// makes it 8 days old and `-no-backup` removes it. The device has a fictitious
/// key, already noted, unless `-no-key` is given.
final class BackupTests: UITestCase {
    private let key = "DEM0-TEST-DEM0-TEST-DEM0-TEST-DEM0-7K3P"
    private let keyAdvice =
        "Conserve cette clé hors de l’iPad. Sans elle, personne ne peut ouvrir tes "
        + "sauvegardes sur un autre appareil."
    private let restoreWarning = "La restauration remplace toutes les données actuelles."
    private let noBackup = "Aucune sauvegarde pour le moment"

    func testFirstBackupClearsTheReminder() {
        var app = launch("-demo", "-no-backup", "-no-key", "-backup-file")
        let reminder = app.buttons["backup-reminder"]
        XCTAssertTrue(reminder.waitForExistence(timeout: 10))
        XCTAssertTrue(reminder.label.contains(noBackup))
        XCTAssertGreaterThanOrEqual(reminder.frame.height, minimumTarget)
        capture("suivi-rappel-premiere")

        tap(reminder)
        let last = app.staticTexts["last-backup"]
        XCTAssertTrue(last.waitForExistence(timeout: 10))
        XCTAssertEqual(last.label, noBackup)
        XCTAssertGreaterThanOrEqual(app.buttons["create-backup"].frame.height, minimumTarget)
        XCTAssertGreaterThanOrEqual(app.buttons["restore-backup"].frame.height, minimumTarget)
        XCTAssertGreaterThanOrEqual(app.buttons["show-key"].frame.height, minimumTarget)

        // The key comes first, and "Annuler" writes nothing.
        tap(app.buttons["create-backup"])
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["recovery-key"].label, key)
        XCTAssertEqual(app.staticTexts["key-advice"].label, keyAdvice)
        XCTAssertGreaterThanOrEqual(app.buttons["copy-key"].frame.height, minimumTarget)
        XCTAssertFalse(app.buttons["confirm-key"].isEnabled)
        capture("sauvegarde-cle")
        tap(app.buttons["cancel-step"])
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(last.label, noBackup)

        // Asked again, as long as its last group was not typed.
        tap(app.buttons["create-backup"])
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["recovery-key"].label, key)
        let group = app.textFields["last-group"]
        tap(group)
        closeKeyboardTip(app)
        type("DEM0", in: group, of: app)
        tap(app.buttons["confirm-key"])
        XCTAssertTrue(element("key-error", in: app).waitForExistence(timeout: 10))
        type(deletion(4) + "7k3p", in: group, of: app)
        tap(app.buttons["confirm-key"])
        waitForSuccess("Sauvegarde enregistrée.", in: app)
        XCTAssertTrue(last.label.hasPrefix("Copie du "))
        XCTAssertTrue(last.label.hasSuffix(" · Vérifiée"))
        capture("sauvegarde")
        closeBackup(in: app)
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertFalse(reminder.exists)

        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["backup-reminder"].exists)
    }

    func testRestoreWhileABoardIsBehind() {
        var app = launch("-demo", "-backup-file")
        let absentA = app.buttons["absent-Élève A"]
        let absentB = app.buttons["absent-Élève B"]
        // "Absent" replaces a forgotten kit, which a second tap would give back.
        tap(app.buttons["kit-Élève B"])
        tap(absentB)
        openBackup(in: app)
        createBackup(in: app)
        closeBackup(in: app)

        // After the backup, on the same board, then on another session.
        tap(absentA)
        XCTAssertTrue(absentA.isSelected)
        tap(isPad ? app.buttons["board-session-4"] : app.buttons["next-session"])
        XCTAssertFalse(absentB.isSelected)
        openBackup(in: app)
        tap(app.buttons["restore-backup"])
        XCTAssertTrue(app.staticTexts["restore-warning"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["restore-warning"].label, restoreWarning)
        let lastCopy = element("device-last-backup", in: app)
        XCTAssertTrue(lastCopy.label.hasPrefix("Dernière sauvegarde de cet appareil"), lastCopy.label)
        XCTAssertTrue(lastCopy.label.hasSuffix("Vérifiée"), lastCopy.label)
        XCTAssertEqual(element("count-Séances", in: app).label, "Séances, ce fichier : 10, cet appareil : 10")
        XCTAssertGreaterThanOrEqual(app.buttons["confirm-restore"].frame.height, minimumTarget)
        tap(app.buttons["confirm-restore"])
        waitForSuccess("Sauvegarde restaurée.", in: app)
        XCTAssertTrue(app.staticTexts["last-backup"].label.hasPrefix("Données reprises de la copie du "))
        capture("sauvegarde-restauree")
        closeBackup(in: app)

        // Back on the session of the day, with the marks of the file.
        XCTAssertTrue(app.buttons["tab-2de 4"].isSelected)
        XCTAssertTrue(absentB.waitForExistence(timeout: 10))
        XCTAssertTrue(absentB.isSelected)
        XCTAssertFalse(absentA.isSelected)
        // The mark replaced before the restore is forgotten.
        tap(absentB)
        XCTAssertFalse(absentB.isSelected)
        XCTAssertFalse(app.buttons["kit-Élève B"].isSelected)
        tap(app.buttons["kit-Élève B"])
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))
        tap(student("Élève B", in: app))
        XCTAssertEqual(element("year-kits", in: app).label, "Oublis de matériel : 1")
        tap(app.buttons["close-card"])
        XCTAssertTrue(app.buttons["close-card"].waitForNonExistence(timeout: 10))
        tap(app.buttons["tab-Tle 6"])
        XCTAssertTrue(student("Élève AC", in: app).waitForExistence(timeout: 10))

        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(app.buttons["kit-Élève B"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["kit-Élève B"].isSelected)
        XCTAssertFalse(app.buttons["absent-Élève A"].isSelected)
    }

    /// A new device, without data nor key, opens the file of the first one.
    func testRestoreOnAnotherDevice() {
        var app = launch("-demo", "-backup-file")
        openBackup(in: app)
        createBackup(in: app)
        app.terminate()

        app = launch("-demo-empty", "-no-key", "-backup-file")
        openBackup(in: app)
        XCTAssertFalse(app.buttons["create-backup"].isEnabled)
        tap(app.buttons["restore-backup"])
        let field = element("file-key", in: app)
        tap(field)
        closeKeyboardTip(app)
        // Too short, then with a wrong last character.
        type("dem0testdem0testdem0testdem0", in: field, of: app)
        tap(app.buttons["open-file"])
        let error = element("key-error", in: app)
        XCTAssertTrue(error.waitForExistence(timeout: 10))
        XCTAssertTrue(error.label.contains("pas complète"))
        type("7k3q", in: field, of: app)
        XCTAssertTrue(error.waitForNonExistence(timeout: 10))
        tap(app.buttons["open-file"])
        XCTAssertTrue(error.waitForExistence(timeout: 10))
        XCTAssertTrue(error.label.contains("n'ouvre pas ce fichier"))
        XCTAssertTrue(error.label.contains("le fichier est abîmé"))
        capture("sauvegarde-cle-erronee")
        type(deletion(1) + "p", in: field, of: app)
        tap(app.buttons["open-file"])

        // "Annuler" changes nothing, and forgets the file and its key.
        XCTAssertTrue(app.buttons["confirm-restore"].waitForExistence(timeout: 10))
        XCTAssertFalse(element("device-last-backup", in: app).exists)
        XCTAssertEqual(element("count-Élèves", in: app).label, "Élèves, ce fichier : 36, cet appareil : 0")
        capture("sauvegarde-controle")
        tap(app.buttons["cancel-step"])
        XCTAssertTrue(app.buttons["confirm-restore"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.buttons["create-backup"].isEnabled)
        tap(app.buttons["restore-backup"])
        type(key, in: field, of: app)
        tap(app.buttons["open-file"])
        tap(app.buttons["confirm-restore"])
        waitForSuccess("Sauvegarde restaurée.", in: app)

        // The device had no key: it keeps this one.
        tap(app.buttons["show-key"])
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["recovery-key"].label, key)
        tap(app.navigationBars["Clé de récupération"].buttons.firstMatch)
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForNonExistence(timeout: 10))
        closeBackup(in: app)
        XCTAssertTrue(student("Élève B", in: app).waitForExistence(timeout: 10))
    }

    /// A whole year, with the one before, on an empty device: it can be changed, and
    /// the change is there after a relaunch.
    func testARestoredYearCanBeChanged() {
        var app = launch("-demo-years", "-backup-file")
        openBackup(in: app)
        createBackup(in: app)
        app.terminate()

        app = launch("-demo-empty", "-no-key", "-backup-file")
        openBackup(in: app)
        tap(app.buttons["restore-backup"])
        let field = element("file-key", in: app)
        tap(field)
        closeKeyboardTip(app)
        type(key, in: field, of: app)
        tap(app.buttons["open-file"])
        XCTAssertTrue(app.buttons["confirm-restore"].waitForExistence(timeout: 10))
        XCTAssertEqual(element("count-Séances", in: app).label, "Séances, ce fichier : 13, cet appareil : 0")
        tap(app.buttons["confirm-restore"])
        waitForSuccess("Sauvegarde restaurée.", in: app)
        closeBackup(in: app)

        // The late session, filled in and validated.
        tap(app.buttons["absent-Élève B"])
        tap(app.buttons["kit-Élève A"])
        tap(app.buttons["validate-session"])
        XCTAssertTrue(element("session-validated", in: app).waitForExistence(timeout: 10))

        app.terminate()
        app = launch("-demo-keep")
        XCTAssertTrue(app.buttons["absent-Élève B"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["absent-Élève B"].isSelected)
        XCTAssertTrue(app.buttons["kit-Élève A"].isSelected)
        XCTAssertTrue(element("session-validated", in: app).exists)
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 3 absences")
        tap(student("Élève B", in: app))
        XCTAssertTrue(element("year-absences", in: app).waitForExistence(timeout: 10))
        XCTAssertEqual(element("year-absences", in: app).label, "Absences : 3")
        let yearBefore = element("past-year-1", in: app)
        XCTAssertTrue(yearBefore.label.hasSuffix("1 absence, 1 oubli"), yearBefore.label)
    }

    /// No copy can be made, but a file still opens with its key.
    func testRestoreWhenTheDeviceKeyCannotBeRead() {
        var app = launch("-demo", "-backup-file")
        openBackup(in: app)
        createBackup(in: app)
        app.terminate()

        app = launch("-demo-keep", "-unreadable-key", "-backup-file")
        openBackup(in: app)
        tap(app.buttons["create-backup"])
        waitForProblem("Clé de récupération indisponible", "n'a pas pu être lue", in: app)
        tap(app.buttons["restore-backup"])
        let field = element("file-key", in: app)
        tap(field)
        closeKeyboardTip(app)
        type(key, in: field, of: app)
        tap(app.buttons["open-file"])
        tap(app.buttons["confirm-restore"])
        // No word of a key that could not be kept: it was not meant to be.
        waitForSuccess("Sauvegarde restaurée.", in: app)
        XCTAssertFalse(element("backup-success", in: app).label.contains("clé"))
    }

    func testDamagedFileIsRefused() {
        let app = launch("-demo", "-backup-file-damaged")

        openBackup(in: app)
        tap(app.buttons["restore-backup"])
        waitForProblem("Restauration impossible", "est abîmé", in: app)
        capture("sauvegarde-fichier-abime")
        closeBackup(in: app)
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 2 absences")
    }

    func testFailedRestoreKeepsTheBoard() {
        let app = launch("-demo", "-backup-file", "-fail-saves")

        openBackup(in: app)
        createBackup(in: app)
        tap(app.buttons["restore-backup"])
        tap(app.buttons["confirm-restore"])
        waitForProblem("Restauration impossible", "L'enregistrement a échoué", in: app)
        XCTAssertFalse(element("backup-success", in: app).exists)
        closeBackup(in: app)
        XCTAssertEqual(app.staticTexts["total-Élève B"].label, "Élève B, total : 2 absences")
        XCTAssertTrue(app.buttons["tab-2de 4"].isSelected)
    }

    func testFailedExportIsNotABackup() {
        let app = launch("-demo", "-no-backup", "-backup-file-unreachable")

        tap(app.buttons["backup-reminder"])
        tap(app.buttons["create-backup"])
        waitForProblem("Sauvegarde impossible", "n'a pas pu être enregistré", in: app)
        XCTAssertEqual(app.staticTexts["last-backup"].label, noBackup)
    }

    func testNoSpaceLeftIsTold() {
        let app = launch("-demo", "-no-backup", "-backup-file-full")

        tap(app.buttons["backup-reminder"])
        tap(app.buttons["create-backup"])
        waitForProblem("Sauvegarde impossible", "plus assez de place", in: app)
        capture("sauvegarde-manque-de-place")
        XCTAssertEqual(app.staticTexts["last-backup"].label, noBackup)
    }

    /// The pickers of the system open. They belong to the system, so the test
    /// goes no further: a file prepared but not written is not a backup.
    func testSystemPickersOpen() {
        var app = launch("-demo", "-no-backup")
        tap(app.buttons["backup-reminder"])
        tap(app.buttons["create-backup"])
        waitUntilCovered(app.buttons["create-backup"])
        capture("sauvegarde-choix-du-lieu")

        app.terminate()
        app = launch("-demo-keep")
        let reminder = app.buttons["backup-reminder"]
        XCTAssertTrue(reminder.waitForExistence(timeout: 10))
        XCTAssertTrue(reminder.label.contains(noBackup))
        tap(reminder)
        tap(app.buttons["restore-backup"])
        waitUntilCovered(app.buttons["restore-backup"])
        capture("sauvegarde-choix-du-fichier")
    }

    func testReminderAfterSevenDaysInDarkMode() {
        var app = launch("-demo", "-old-backup")
        let text = "Dernière sauvegarde : il y a 7 jours ou plus"
        XCTAssertTrue(app.buttons["backup-reminder"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["backup-reminder"].label.contains(text))
        capture("suivi-rappel")

        app.terminate()
        app = launch("-demo", "-old-backup", "-dark")
        XCTAssertTrue(app.buttons["backup-reminder"].waitForExistence(timeout: 10))
        capture("suivi-rappel-sombre")
        tap(app.buttons["backup-reminder"])
        XCTAssertTrue(app.buttons["create-backup"].waitForExistence(timeout: 10))
        // This copy of the demo data was never read again.
        XCTAssertTrue(app.staticTexts["last-backup"].label.hasSuffix(" · Non vérifiée"))
        capture("sauvegarde-sombre")
        tap(app.buttons["show-key"])
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForExistence(timeout: 10))
        // Already noted: nothing to type.
        XCTAssertFalse(app.textFields["last-group"].exists)
        capture("sauvegarde-cle-sombre")
    }

    func testBackupWithLargeText() {
        let app = launch(
            "-demo", "-old-backup", "-backup-file", "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityL")

        XCTAssertTrue(app.buttons["backup-reminder"].waitForExistence(timeout: 10))
        capture("suivi-rappel-grand-texte")
        tap(app.buttons["backup-reminder"])
        XCTAssertTrue(app.buttons["create-backup"].waitForExistence(timeout: 10))
        capture("sauvegarde-grand-texte")
        tap(app.buttons["show-key"])
        XCTAssertTrue(app.staticTexts["recovery-key"].waitForExistence(timeout: 10))
        capture("sauvegarde-cle-grand-texte")
    }

    // MARK: Steps

    private func openBackup(in app: XCUIApplication) {
        tap(app.buttons["more-menu"])
        tap(app.buttons["Sauvegarde"])
        XCTAssertTrue(app.buttons["create-backup"].waitForExistence(timeout: 10))
    }

    private func createBackup(in app: XCUIApplication) {
        tap(app.buttons["create-backup"])
        waitForSuccess("Sauvegarde enregistrée.", in: app)
    }

    private func waitForSuccess(_ text: String, in app: XCUIApplication) {
        let success = element("backup-success", in: app)
        XCTAssertTrue(success.waitForExistence(timeout: 20))
        XCTAssertTrue(success.label.contains(text), success.label)
    }

    /// Every message about a failure also tells that the data is kept.
    private func waitForProblem(_ title: String, _ cause: String, in app: XCUIApplication) {
        let problem = element("backup-problem", in: app)
        XCTAssertTrue(problem.waitForExistence(timeout: 20))
        XCTAssertTrue(problem.label.contains(title), problem.label)
        XCTAssertTrue(problem.label.contains(cause), problem.label)
        XCTAssertTrue(problem.label.hasSuffix("sont conservées."), problem.label)
    }

    /// Taps the field only when it is not being edited: a tap can move the cursor.
    private func type(_ text: String, in field: XCUIElement, of app: XCUIApplication) {
        if !app.keyboards.firstMatch.exists { tap(field) }
        field.typeText(text)
    }

    /// Typed, erases this many characters.
    private func deletion(_ count: Int) -> String {
        String(repeating: XCUIKeyboardKey.delete.rawValue, count: count)
    }

    private func closeBackup(in app: XCUIApplication) {
        tap(app.buttons["close-backup"])
        XCTAssertTrue(app.buttons["close-backup"].waitForNonExistence(timeout: 10))
    }

    /// Waits until something else is above this button.
    private func waitUntilCovered(_ button: XCUIElement) {
        for _ in 0..<15 where button.exists && button.isHittable {
            Thread.sleep(forTimeInterval: 1)
        }
        XCTAssertFalse(button.exists && button.isHittable)
        // Then the picker loads its files.
        Thread.sleep(forTimeInterval: 3)
    }
}
