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

    @Test func formulaLikeTextIsNeutralized() {
        let record = AssessmentExportRecord(student: " =1+1", computed: "0", correction: "—", details: ["@note"])
        let text = String(decoding: assessmentCSV(sequence: "\t-texte", records: [record]), as: UTF8.self)
        #expect(text.contains("\"'\t-texte\";\"' =1+1\";"))
        #expect(text.contains("\"'@note\""))
    }
}
