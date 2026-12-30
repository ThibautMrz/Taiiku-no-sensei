import Foundation

/// A snapshot of one explicitly selected row, never an identifier from storage.
public struct AssessmentExportRecord: Equatable, Sendable {
    public let student: String
    public let computed: String
    public let correction: String
    public let details: [String]

    public init(student: String, computed: String, correction: String, details: [String]) {
        self.student = student
        self.computed = computed
        self.correction = correction
        self.details = details
    }
}

/// French spreadsheet CSV (UTF-8 BOM, semicolon, CRLF). Only the supplied rows
/// are exported. Quote multiline fields, and neutralize formulas before quoting.
public func assessmentCSV(sequence: String, records: [AssessmentExportRecord]) -> Data {
    func cell(_ text: String) -> String {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters))
        let candidate = cleaned.first.map { "=+-@".contains($0) } == true
        let controlPrefix = text.first.map { $0 == "\t" || $0 == "\r" || $0 == "\n" } == true
        let safe = candidate || controlPrefix ? "'" + text : text
        return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
    let columns = ["Séquence", "Élève", "Note calculée (sur 20)", "Correction (sur 20)", "Détail des critères"]
    let rows = records.map { [sequence, $0.student, $0.computed, $0.correction, $0.details.joined(separator: "\n")] }
    let content = ([columns] + rows).map { $0.map(cell).joined(separator: ";") }.joined(separator: "\r\n")
    return Data(("\u{FEFF}" + content + "\r\n").utf8)
}

/// A scale only follows a real number, never a placeholder. Used by the PDF
/// and preview; the CSV uses the same localized number without the suffix.
public func assessmentGradeText(_ value: Double?, missing: String, outOf20: Bool = false) -> String {
    guard let value, value.isFinite else { return missing }
    let text = value.formatted(.number.locale(Locale(identifier: "fr_FR")))
    return outOf20 ? text + " / 20" : text
}
