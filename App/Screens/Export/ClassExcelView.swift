import SenseiCore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ClassExcelView: View {
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SchoolClass.name) private var classes: [SchoolClass]

    var body: some View {
        NavigationStack {
            List {
                let active = classes.filter { !$0.isGone && !$0.isArchived }
                Section("Choisis une classe") {
                    if active.isEmpty { Text("Aucune classe active.") }
                    ForEach(active) { schoolClass in
                        NavigationLink {
                            ClassExcelPreview(schoolClass: schoolClass)
                        } label: {
                            LabeledContent(schoolClass.name, value: schoolClass.schoolYear)
                                .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("excel-class-\(schoolClass.name)")
                    }
                }
                Section {
                    Text("Pour les notes calculées et les corrections, ouvre la séquence puis Évaluer › Exporter une sélection.")
                }
            }
            .navigationTitle("Exporter en Excel")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } }
            }
        }
    }
}

private struct ClassExcelPreview: View {
    let schoolClass: SchoolClass
    @State private var simpleGrades = false
    @State private var document: AssessmentExportDocument?
    @State private var exporting = false
    @State private var exported = false
    @State private var failed = false

    private var students: [Student] {
        guard !schoolClass.isGone, !schoolClass.isArchived else { return [] }
        return (schoolClass.students ?? []).filter { !$0.isGone && !$0.isArchived }.sortedByName()
    }

    private func grades(for pupils: [Student]) -> [ExcelExport.SimpleGrade] {
        pupils.flatMap { student in
            (student.grades ?? []).filter { !$0.isGone && !$0.isCorrection }
                .sorted { $0.day < $1.day }
                .map { grade in
                    let day = grade.day.start(in: .current).formatted(date: .numeric, time: .omitted)
                    return ExcelExport.SimpleGrade(student: student.fullName, day: day,
                                                    title: grade.title, value: grade.value)
                }
        }
    }

    var body: some View {
        let pupils = students
        let records = simpleGrades ? grades(for: pupils) : []
        List {
            Section {
                Picker("Contenu", selection: $simpleGrades) {
                    Text("Liste des élèves").tag(false)
                    Text("Notes simples").tag(true)
                }
                .onChange(of: simpleGrades) { exported = false }
                Text("Élèves actifs uniquement. Le classeur contient des noms et n’est pas chiffré. Choisis un emplacement autorisé.")
                    .foregroundStyle(.secondary)
                Button("Enregistrer dans Fichiers (.xlsx)") {
                    save(pupils: pupils, records: records)
                }
                .disabled(simpleGrades ? records.isEmpty : pupils.isEmpty)
                .frame(minHeight: 44)
                .accessibilityIdentifier("excel-save")
                if exported { Label("Fichier enregistré", systemImage: "checkmark.circle") }
            }
            if simpleGrades {
                Section("Aperçu · \(records.count) note(s)") {
                    if records.isEmpty { Text("Aucune note simple.") }
                    ForEach(Array(records.enumerated()), id: \.offset) { _, grade in
                        VStack(alignment: .leading) {
                            Text(grade.student).font(.headline)
                            Text("\(grade.day) · \(grade.title) · \(grade.value.formatted()) / 20")
                        }
                    }
                }
            } else {
                Section("Aperçu · \(pupils.count) élève(s)") {
                    if pupils.isEmpty { Text("Aucun élève actif.") }
                    ForEach(Array(pupils.enumerated()), id: \.element.id) { index, student in
                        Text("\(index + 1). \(student.fullName)")
                    }
                }
            }
        }
        .navigationTitle(schoolClass.isGone ? "Aperçu" : "\(schoolClass.name) · \(schoolClass.schoolYear)")
        .fileExporter(isPresented: $exporting, document: document, contentType: .senseiWorkbook,
                      defaultFilename: simpleGrades ? "Taiiku-notes" : "Taiiku-eleves") { result in
            switch result {
            case .success: exported = true
            case .failure: failed = true
            }
        }
        .alert("Le classeur n’a pas pu être enregistré.", isPresented: $failed) {
            Button("Fermer", role: .cancel) {}
        }
    }

    private func save(pupils: [Student], records: [ExcelExport.SimpleGrade]) {
        guard !schoolClass.isGone, !schoolClass.isArchived else { return }
        exported = false
        do {
            let data: Data
            if simpleGrades {
                data = try ExcelExport.grades(className: schoolClass.name, records: records)
            } else {
                data = try ExcelExport.roster(className: schoolClass.name, year: schoolClass.schoolYear,
                                              students: pupils.map(\.fullName))
            }
            document = AssessmentExportDocument(data: data)
            exporting = true
        } catch { failed = true }
    }
}
