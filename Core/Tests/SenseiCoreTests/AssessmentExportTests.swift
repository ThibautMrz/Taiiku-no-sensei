import Foundation
import SenseiCore
import Testing

struct AssessmentExportTests {
    @Test func selectionAndQuoting() {
        let record = AssessmentExportRecord(student: "Élève A", computed: "16", correction: "17",
                                            details: ["Service; « court »", "Placement \"précis\""])
        let text = String(decoding: assessmentCSV(sequence: "Badminton", records: [record]), as: UTF8.self)
        #expect(text.hasPrefix("\u{FEFF}\"Séquence\";"))
        #expect(text.contains("\"Badminton\";\"Élève A\";\"16\";\"17\";"))
        #expect(text.contains("\"Service; « court »\nPlacement \"\"précis\"\"\""))
        #expect(!text.contains("Élève B"))
    }

    @Test func numericScaleNeverFollowsMissingGrade() {
        #expect(assessmentGradeText(nil, missing: "Note incomplète", outOf20: true) == "Note incomplète")
        #expect(assessmentGradeText(nil, missing: "—", outOf20: true) == "—")
        #expect(assessmentGradeText(17.5, missing: "—", outOf20: true) == "17,5 / 20")
        #expect(assessmentGradeText(0, missing: "—", outOf20: true) == "0 / 20")
    }

    @Test func formulaLikeTextIsNeutralized() {
        let record = AssessmentExportRecord(student: " =1+1", computed: "0", correction: "—", details: ["@note"])
        let text = String(decoding: assessmentCSV(sequence: "\t-texte", records: [record]), as: UTF8.self)
        #expect(text.contains("\"'\t-texte\";\"' =1+1\";"))
        #expect(text.contains("\"'@note\""))
    }
}
