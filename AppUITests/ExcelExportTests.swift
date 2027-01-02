import XCTest

final class ExcelExportTests: UITestCase {
    func testRosterFromMore() {
        let app = launch("-demo-planning", atHome: true)
        let tab = app.tabBars.buttons["Plus"]
        if tab.waitForExistence(timeout: 5) { tab.tap() } else { tap(element("section-more", in: app)) }
        let export = app.buttons["more-excel"]
        scroll(to: export, in: app)
        tap(export)
        tap(element("excel-class-2de 2", in: app))
        let save = app.buttons["excel-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertTrue(save.isEnabled)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Élève G"))
            .firstMatch.waitForExistence(timeout: 10))
        capture("excel-classe")
    }

    func testNotesFromTheBoard() {
        let app = launch("-demo-planning")
        tap(element("tab-2de 2", in: app))
        tap(app.buttons["sequence-menu"])
        tap(app.buttons["Évaluer"])
        XCTAssertTrue(app.staticTexts["Volley-ball lycée"].waitForExistence(timeout: 10))
        let export = app.buttons["Exporter une sélection"]
        scroll(to: export, in: app)
        tap(export)
        let preview = app.buttons["Aperçu de la sélection"]
        XCTAssertTrue(preview.waitForExistence(timeout: 10))
        XCTAssertFalse(preview.isEnabled)
        tap(app.buttons["Tout sélectionner"])
        tap(preview)
        XCTAssertTrue(app.buttons["assessment-confirm-export"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", ".xlsx"))
            .firstMatch.waitForExistence(timeout: 10))
        capture("excel-notes")
    }
}
