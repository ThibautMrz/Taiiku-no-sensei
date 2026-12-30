import XCTest

/// The library from "Plus" and from the plan of a session, with one fictitious link.
final class LibraryUITests: UITestCase {
    private func openSection(_ title: String, _ id: String, in app: XCUIApplication) {
        let tab = app.tabBars.buttons[title]
        if tab.waitForExistence(timeout: 5) { tab.tap() } else { tap(element("section-\(id)", in: app)) }
    }

    func testTheDocumentsOfASession() {
        let app = launch("-demo-planning", atHome: true)
        openSection("Planning", "planning", in: app)
        tap(app.buttons["planning-session-2de 2-3"])
        let documents = app.buttons["open-documents"]
        if !documents.waitForExistence(timeout: 5) || !documents.isHittable { app.swipeUp() }
        tap(documents)
        XCTAssertTrue(app.staticTexts["Passe haute"].waitForExistence(timeout: 10))
        capture("documents-seance")
        tap(app.buttons["Retirer le lien vers Passe haute"])
        XCTAssertTrue(app.staticTexts["Passe haute"].waitForNonExistence(timeout: 10))
    }

    func testANewLink() {
        let app = launch("-demo-planning", atHome: true)
        openSection("Plus", "more", in: app)
        tap(app.buttons["more-library"])
        XCTAssertTrue(app.staticTexts["Passe haute"].waitForExistence(timeout: 10))
        capture("bibliotheque")
        tap(app.buttons["library-add"])
        let title = app.textFields["Titre"]
        tap(title)
        title.typeText("Service")
        closeKeyboardTip(app)
        tap(app.buttons["Lien internet"])
        let address = app.textFields["https://…"]
        tap(address)
        address.typeText("https://example.invalid/service")
        capture("bibliotheque-ajout")
        tap(app.buttons["Enregistrer"])
        XCTAssertTrue(app.staticTexts["Service"].waitForExistence(timeout: 10))
    }
}
