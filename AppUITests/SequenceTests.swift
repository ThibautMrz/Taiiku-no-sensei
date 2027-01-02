import XCTest

/// In the demo data, "2de 4" follows "Badminton" from 15 days ago to 20 days
/// from now, then "Volley-ball" from 27 to 48 days from now.
final class SequenceTests: UITestCase {
    func testCreateSequence() {
        let app = launch("-demo")

        tap(app.buttons["tab-Tle 6"])
        XCTAssertTrue(app.staticTexts["Aucune séquence"].waitForExistence(timeout: 10))
        capture("sequence-aucune")

        tap(app.buttons["new-sequence"])
        XCTAssertTrue(app.buttons["save-sequence"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["save-sequence"].isEnabled)
        type("Badminton", in: app.textFields["sequence-activity-field"], of: app)
        // From 6 sessions to 4.
        let fewer = app.steppers.firstMatch.buttons.element(boundBy: 0)
        tap(fewer)
        tap(fewer)
        for index in 0..<4 {
            let preview = app.staticTexts["preview-date-\(index + 1)"]
            scroll(to: preview, in: app)
            XCTAssertTrue(preview.waitForExistence(timeout: 10))
            XCTAssertEqual(preview.label, shortDay(7 * index))
        }
        XCTAssertFalse(app.staticTexts["preview-date-5"].exists)
        capture("sequence-nouvelle")
        tap(app.buttons["save-sequence"])

        XCTAssertTrue(app.staticTexts["sequence-activity"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["sequence-activity"].label, "Badminton")
        XCTAssertEqual(
            app.staticTexts["sequence-dates"].label,
            "4 séances · du \(shortDay(0)) au \(shortDay(21))")
        XCTAssertGreaterThanOrEqual(app.buttons["sequence-menu"].frame.height, minimumTarget)
        capture("sequence")

        openDates(app)
        for index in 0..<4 {
            let session = app.buttons["session-\(index + 1)"]
            XCTAssertTrue(session.waitForExistence(timeout: 10))
            XCTAssertTrue(
                session.label.contains(shortDay(7 * index)), "\(session.label) is not week \(index)")
        }
        XCTAssertFalse(app.buttons["session-5"].exists)
    }

    func testOverlapMessage() {
        let app = launch("-demo")

        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Nouvelle séquence"])
        type("Danse", in: app.textFields["sequence-activity-field"], of: app)
        tap(app.buttons["save-sequence"])
        let ofClass = "Cette classe suit déjà « Badminton » jusqu’au \(fullDay(20))"
        XCTAssertTrue(app.alerts.staticTexts[ofClass].waitForExistence(timeout: 10))
        capture("sequence-chevauchement")
        tap(app.alerts.buttons["OK"])
        tap(app.buttons["Annuler"])

        tap(app.buttons["tab-Groupe badminton"])
        tap(app.buttons["new-sequence"])
        type("Escalade", in: app.textFields["sequence-activity-field"], of: app)
        tap(app.buttons["save-sequence"])
        XCTAssertTrue(app.staticTexts["sequence-activity"].waitForExistence(timeout: 10))
        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Nouvelle séquence"])
        type("Danse", in: app.textFields["sequence-activity-field"], of: app)
        tap(app.buttons["save-sequence"])
        // Six sessions from today.
        let ofGroup = "Ce groupe suit déjà « Escalade » jusqu’au \(fullDay(35))"
        XCTAssertTrue(app.alerts.staticTexts[ofGroup].waitForExistence(timeout: 10))
        capture("sequence-chevauchement-groupe")
    }

    func testPickAnotherSequenceAndRefuseASessionInIt() {
        let app = launch("-demo")
        let activity = app.staticTexts["sequence-activity"]

        XCTAssertTrue(activity.waitForExistence(timeout: 10))
        XCTAssertEqual(activity.label, "Badminton")
        tap(app.buttons["sequence-menu"])
        XCTAssertTrue(app.buttons["Volley-ball · \(shortDay(27))"].waitForExistence(timeout: 10))
        capture("sequence-menu")
        tap(app.buttons["Volley-ball · \(shortDay(27))"])
        XCTAssertEqual(activity.label, "Volley-ball")
        // Picked until another class is chosen.
        tap(app.buttons["tab-Tle 6"])
        tap(app.buttons["tab-2de 4"])
        XCTAssertTrue(activity.waitForExistence(timeout: 10))
        XCTAssertEqual(activity.label, "Badminton")

        openDates(app)
        tap(app.buttons["add-session"])
        // A week after the last one, which is the first day of the volleyball.
        XCTAssertTrue(app.staticTexts["chosen-date"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["chosen-date"].label, shortDay(27))
        capture("seance-ajout")
        tap(app.buttons["save-session-date"])
        let refusal = "Cette classe suit déjà « Volley-ball » jusqu’au \(fullDay(48))"
        XCTAssertTrue(app.alerts.staticTexts[refusal].waitForExistence(timeout: 10))
        capture("seance-chevauchement")
    }

    func testDeleteSessions() {
        let app = launch("-demo")
        openDates(app)
        capture("sequence-dates")

        XCTAssertGreaterThanOrEqual(app.buttons["delete-session-1"].frame.height, minimumTarget)
        tap(app.buttons["delete-session-1"])
        let question = "Supprimer la séance et son suivi ?"
        XCTAssertTrue(app.alerts.staticTexts[question].waitForExistence(timeout: 10))
        capture("seance-suppression")
        tap(app.alerts.buttons["Annuler"])
        XCTAssertTrue(app.buttons["session-6"].exists)

        // Without records, the last session goes at once.
        tap(app.buttons["delete-session-6"])
        XCTAssertTrue(app.buttons["session-6"].waitForNonExistence(timeout: 10))
        XCTAssertFalse(app.alerts.firstMatch.exists)

        tap(app.buttons["delete-session-1"])
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(app.buttons["session-5"].waitForNonExistence(timeout: 10))
        XCTAssertTrue(app.buttons["session-1"].label.contains(shortDay(-8)))
    }

    func testDeleteSequence() {
        let app = launch("-demo")
        let question = "Supprimer la séquence et son suivi ?"

        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Supprimer la séquence"])
        XCTAssertTrue(app.alerts.staticTexts[question].waitForExistence(timeout: 10))
        capture("sequence-suppression")
        tap(app.alerts.buttons["Supprimer"])

        let activity = app.staticTexts["sequence-activity"]
        XCTAssertTrue(app.staticTexts["sequence-activity"].waitForExistence(timeout: 10))
        XCTAssertEqual(activity.label, "Volley-ball")
        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Supprimer la séquence"])
        tap(app.alerts.buttons["Supprimer"])
        XCTAssertTrue(app.staticTexts["Aucune séquence"].waitForExistence(timeout: 10))
    }

    func testSequenceInDarkMode() {
        let app = launch("-demo", "-dark")

        XCTAssertTrue(app.staticTexts["sequence-activity"].waitForExistence(timeout: 10))
        capture("sequence-sombre")
        openDates(app)
        capture("sequence-dates-sombre")
    }

    func testSequenceWithLargeText() {
        let app = launch(
            "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL")

        XCTAssertTrue(app.staticTexts["sequence-activity"].waitForExistence(timeout: 10))
        capture("sequence-grand-texte")
        openDates(app)
        capture("sequence-dates-grand-texte")
    }

    // MARK: Steps

    private func openDates(_ app: XCUIApplication) {
        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Modifier la séquence"])
        tap(app.buttons["session-dates"])
        XCTAssertTrue(app.buttons["session-1"].waitForExistence(timeout: 10))
    }

    /// Types in the field, then closes the keyboard with its return key.
    private func type(_ text: String, in field: XCUIElement, of app: XCUIApplication) {
        tap(field)
        field.typeText(text)
        closeKeyboardTip(app)
        field.typeText("\n")
    }

    // MARK: Expected dates, days from today

    private func shortDay(_ offset: Int) -> String {
        let date = day(offset)
        let style = french.weekday(.abbreviated).day().month(.abbreviated)
        let isThisSchoolYear = schoolYear(of: date) == schoolYear(of: today)
        return ordinal(date.formatted(isThisSchoolYear ? style : style.year()))
    }

    private func fullDay(_ offset: Int) -> String {
        ordinal(day(offset).formatted(french.weekday(.wide).day().month(.wide).year()))
    }

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: today) ?? today
    }

    private var french: Date.FormatStyle {
        Date.FormatStyle(locale: Locale(identifier: "fr_FR"), calendar: Calendar(identifier: .gregorian))
    }

    private func schoolYear(of date: Date) -> Int {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: date)
        return (parts.year ?? 0) - ((parts.month ?? 0) >= 8 ? 0 : 1)
    }

    private func ordinal(_ text: String) -> String {
        text.replacingOccurrences(of: " 1 ", with: " 1er ")
    }
}
