import SenseiCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import UIKit

private enum AssessmentExportFormat: String, CaseIterable {
    case excel = "Excel (.xlsx)"
    case csv = "CSV"
    case pdf = "PDF"

    var contentType: UTType {
        switch self {
        case .excel: .senseiWorkbook
        case .csv: .commaSeparatedText
        case .pdf: .pdf
        }
    }
}

extension UTType {
    static let senseiWorkbook = UTType(filenameExtension: "xlsx")
        ?? UTType(importedAs: "org.openxmlformats.spreadsheetml.sheet", conformingTo: .spreadsheet)
}

struct AssessmentExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.commaSeparatedText, .pdf, .senseiWorkbook]
    static let writableContentTypes: [UTType] = [.commaSeparatedText, .pdf, .senseiWorkbook]
    let data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// A detached, explicit selection. Only after review and confirmation is a
/// file created; it is never sent anywhere or uploaded automatically.
private struct AssessmentExportRow: Identifiable {
    let id: UUID
    let student: String
    let computedGrade: Double?
    let correctionGrade: Double?
    let details: [String]
    let absences: Int

    var computed: String { assessmentGradeText(computedGrade, missing: "Note incomplète") }
    var correction: String { assessmentGradeText(correctionGrade, missing: "—") }
    var computedOutOf20: String { assessmentGradeText(computedGrade, missing: "Note incomplète", outOf20: true) }
    var correctionOutOf20: String { assessmentGradeText(correctionGrade, missing: "—", outOf20: true) }
}

struct AssessmentExportView: View {
    let sequence: TeachingSequence
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var selection = Set<UUID>()
    @State private var format = AssessmentExportFormat.excel
    @State private var preview = false
    @State private var document: AssessmentExportDocument?
    @State private var exporting = false
    @State private var failure: String?
    @State private var exported = false

    private var store: SenseiStore { SenseiStore(context: context) }

    private var selectedRows: [AssessmentExportRow] {
        guard !sequence.isGone else { return [] }
        return store.assessmentRows(for: sequence).filter { selection.contains($0.id) }.map { student in
            let proposal = store.gradeProposal(for: student, in: sequence)
            let details = (sequence.framework?.orderedAssessmentCriteria ?? []).compactMap { criterion -> String? in
                guard let component = proposal.components.first(where: { $0.criterionID == criterion.id }) else { return nil }
                return "\(criterion.name) · \(component.moment.assessmentLabel) · \(component.entry.assessmentLabel) · "
                    + "\(component.earned?.formatted() ?? "—")/\(component.maximum?.formatted() ?? "—") points"
                    + (component.included ? "" : " · Facultatif, exclu")
            }
            let missed = Set((student.attendances ?? []).compactMap { attendance -> UUID? in
                guard !attendance.isGone, attendance.mark.status == .absent,
                      let session = attendance.session, !session.isGone, !session.isCancelled,
                      session.isValidated, session.sequence?.id == sequence.id else { return nil }
                return session.id
            })
            return AssessmentExportRow(
                id: student.id, student: student.fullName,
                computedGrade: proposal.value,
                correctionGrade: store.correction(for: student, in: sequence)?.value, details: details, absences: missed.count)
        }
    }

    var body: some View {
        if sequence.isGone {
            AssessmentUnavailableView()
        } else {
            NavigationStack {
                List {
                    if preview {
                        let rows = selectedRows
                        Section {
                            Text("\(rows.count) élève(s) · \(format.rawValue)")
                            Text("Le fichier contient des noms et des résultats. Choisis un emplacement autorisé. Aucun envoi automatique.")
                                .foregroundStyle(.secondary)
                        }
                        Section {
                            Button("Confirmer et enregistrer \(format.rawValue)", action: createFile)
                                .disabled(rows.isEmpty)
                                .frame(minHeight: 44)
                                .accessibilityIdentifier("assessment-confirm-export")
                            if exported { Label("Fichier enregistré", systemImage: "checkmark.circle") }
                        }
                        ForEach(rows) { row in
                            Section(row.student) {
                                Text("Calculée : \(row.computedOutOf20) · Correction : \(row.correctionOutOf20)")
                                if format == .excel { Text("Absences (appels validés) : \(row.absences)") }
                                ForEach(Array(row.details.enumerated()), id: \.offset) { _, detail in Text(detail) }
                            }
                        }

                    } else {
                        Section("Format") {
                            Picker("Format", selection: $format) {
                                ForEach(AssessmentExportFormat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                            }
                        }
                        Section {
                            Button("Aperçu de la sélection") { preview = true }
                                .disabled(selection.isEmpty)
                                .frame(minHeight: 44)
                            Button("Tout sélectionner") { selection = Set(store.assessmentRows(for: sequence).map(\.id)) }
                                .frame(minHeight: 44)
                            Button("Tout désélectionner") { selection.removeAll() }.frame(minHeight: 44)
                            ForEach(store.assessmentRows(for: sequence)) { student in
                                Button {
                                    if selection.contains(student.id) { selection.remove(student.id) }
                                    else { selection.insert(student.id) }
                                } label: {
                                    Label(student.fullName, systemImage: selection.contains(student.id) ? "checkmark.circle.fill" : "circle")
                                        .frame(minHeight: 44)
                                }
                                .accessibilityValue(selection.contains(student.id) ? "Sélectionné" : "Non sélectionné")
                            }
                        } header: {
                            Text("Élèves à inclure")
                        }

                    }
                }
                .navigationTitle(preview ? "Aperçu de l'export" : "Exporter les notes")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(preview ? "Modifier" : "Fermer") {
                            if preview { preview = false; exported = false }
                            else { dismiss() }
                        }
                    }
                }
            }
            .fileExporter(isPresented: $exporting, document: document, contentType: format.contentType,
                          defaultFilename: "Taiiku-evaluation") { result in
                switch result {
                case .success: exported = true
                case .failure(let error):
                    logFailure("Assessment export", error)
                    failure = "Le fichier n'a pas été enregistré. Réessaie."
                }
            }
            .assessmentAlert($failure)
        }
    }

    private func createFile() {
        let rows = selectedRows
        guard !sequence.isGone, !rows.isEmpty else { return }
        let title = sequence.title.isEmpty ? sequence.activity : sequence.title
        exported = false
        let data: Data
        switch format {
        case .csv: data = csv(title: title, rows: rows)
        case .pdf: data = pdf(title: title, rows: rows)
        case .excel:
            do {
                data = try ExcelExport.results(sequence: title, records: rows.map {
                    .init(student: $0.student, calculated: $0.computedGrade, correction: $0.correctionGrade,
                          absences: $0.absences, details: $0.details.joined(separator: "\n"))
                })
            } catch {
                failure = "Impossible de créer le classeur. Vérifie les notes et la taille des textes."
                return
            }
        }
        document = AssessmentExportDocument(data: data)
        exporting = true
    }

    private func csv(title: String, rows: [AssessmentExportRow]) -> Data {
        assessmentCSV(sequence: title, records: rows.map {
            AssessmentExportRecord(student: $0.student, computed: $0.computed,
                                   correction: $0.correction, details: $0.details)
        })
    }

    /// The renderer uses text layout and new pages rather than clipping long names
    /// or descriptions. No file is written until the system exporter is confirmed.
    private func pdf(title: String, rows: [AssessmentExportRow]) -> Data {
        let bounds = CGRect(x: 0, y: 0, width: 595, height: 842)
        let margin: CGFloat = 40
        let contentWidth = bounds.width - 2 * margin
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { renderer in
            var y: CGFloat = margin
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineBreakMode = .byCharWrapping
            func newPage() {
                renderer.beginPage()
                y = margin
            }
            func add(_ text: String, size: CGFloat = 11, bold: Bool = false) {
                let font = bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size)
                let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.black, .paragraphStyle: paragraph]
                // Split very long text into bounded fragments with natural
                // wrapping so even one pathological criterion cannot overflow a page.
                let characters = Array(text)
                let blockSize = 160
                let slices = stride(from: 0, to: max(1, characters.count), by: blockSize)
                for start in slices {
                    let end = min(start + blockSize, characters.count)
                    let fragment = String(characters[start..<end]) as NSString
                    let height = ceil(fragment.boundingRect(
                        with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil).height) + 6
                    if y + height > bounds.height - margin { newPage() }
                    fragment.draw(with: CGRect(x: margin, y: y, width: contentWidth, height: height),
                                  options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: attrs, context: nil)
                    y += height
                }
            }
            newPage()
            add("Taiiku no Sensei — Évaluation", size: 18, bold: true)
            add(title, size: 14, bold: true)
            add("Note calculée et correction distinctes. Report manuel dans Pronote.")
            for row in rows {
                if y + 100 > bounds.height - margin { newPage() }
                y += 12
                add(row.student, size: 14, bold: true)
                add("Calculée : \(row.computedOutOf20) · Correction : \(row.correctionOutOf20)")
                for detail in row.details { add(detail) }
            }
        }
    }
}
