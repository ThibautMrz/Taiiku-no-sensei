import Foundation
import SenseiCore
import Testing

struct ExcelWorkbookTests {
    /// Use a reader independent of the writer on the Linux/macOS host.
    private func readSheet(_ bytes: Data) throws -> String {
        #if os(Linux) || os(macOS)
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".xlsx")
        defer { try? FileManager.default.removeItem(at: path) }
        try bytes.write(to: path)
        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzip.arguments = ["-p", path.path]
        let output = Pipe()
        unzip.standardOutput = output
        try unzip.run()
        let xml = output.fileHandleForReading.readDataToEndOfFile()
        unzip.waitUntilExit()
        #expect(unzip.terminationStatus == 0)
        let contents = String(decoding: xml, as: UTF8.self)
        #expect(contents.contains("Target=\"xl/workbook.xml\""))
        #expect(contents.contains("Target=\"worksheets/sheet1.xml\""))
        return contents
        #else
        return String(decoding: bytes, as: UTF8.self)
        #endif
    }

    @Test func rosterKeepsHomonymsAndNeverInterpretsFormulas() throws {
        var names = (1...30).map { "Élève \($0)" }
        names += ["=Élève A & <B>", "=Élève A & <B>"]
        let xml = try readSheet(ExcelExport.roster(className: "2de", year: "2026-2027", students: names))
        #expect(xml.components(separatedBy: "=Élève A &amp; &lt;B&gt;").count == 3)
        #expect(xml.contains("r=\"B33\" t=\"inlineStr\""))
        #expect(!xml.contains("<f>"))
        #expect(xml.contains("Année scolaire"))
        #expect(xml.contains("2026-2027"))
    }

    @Test func gradesAreNumericAndMissingIsNotZero() throws {
        let xml = try readSheet(ExcelExport.results(sequence: "Volley", records: [
            .init(student: "Élève A", calculated: nil, correction: nil, absences: 1, details: "Non évalué"),
            .init(student: "Élève B", calculated: 0, correction: 8.5, absences: 0, details: "Test")
        ]))
        #expect(xml.contains("r=\"D2\" t=\"inlineStr\""))
        #expect(xml.contains("Note incomplète"))
        #expect(xml.contains("Non évalué"))
        #expect(xml.contains("r=\"F2\" t=\"n\"><v>1.0</v>"))
        #expect(xml.contains("r=\"D3\" t=\"n\"><v>0.0</v>"))
        #expect(xml.contains("r=\"E3\" t=\"n\"><v>8.5</v>"))
    }

    @Test func simpleGradesAndInvalidInputs() throws {
        let xml = try readSheet(ExcelExport.grades(className: "Classe", records: [
            .init(student: "Élève C", day: "12/12/2026", title: "_x000A_\u{1}Test", value: 8.75)
        ]))
        #expect(xml.contains("_x005F_x000A_Test"))
        #expect(xml.contains("r=\"E2\" t=\"n\"><v>8.75</v>"))
        #expect(throws: ExcelExport.Failure.self) {
            try ExcelExport.grades(className: "Classe", records: [
                .init(student: "Élève D", day: "", title: "", value: .nan)
            ])
        }
        #expect(throws: ExcelExport.Failure.self) {
            try ExcelExport.roster(className: "", year: "", students: [String(repeating: "A", count: 32_768)])
        }
    }
}
