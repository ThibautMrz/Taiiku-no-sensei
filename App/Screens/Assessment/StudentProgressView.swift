import Charts
import SenseiCore
import SwiftData
import SwiftUI

struct StudentProgressView: View {
    let student: Student
    @Environment(\.modelContext) private var context
    @State private var addingGrade = false

    private var sequences: [TeachingSequence] {
        guard !student.isGone else { return [] }
        let recorded = (student.results ?? []).filter { !$0.isGone }.compactMap { result -> TeachingSequence? in
            guard let assessment = result.assessment, !assessment.isGone else { return nil }
            return assessment.sequence
        } + (student.grades ?? []).filter { !$0.isGone }.compactMap(\.sequence)
        return Dictionary(recorded.filter { !$0.isGone }.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }).values.sorted {
            if $0.startDay != $1.startDay { return $0.startDay > $1.startDay }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    var body: some View {
        if student.isGone {
            AssessmentUnavailableView()
        } else {
            List {
                Section("Progression par séquence") {
                    if sequences.isEmpty {
                        Text("Aucun résultat ou note de séquence enregistré.")
                    }
                    ForEach(sequences) { sequence in
                        NavigationLink {
                            AssessmentProgressDetail(sequence: sequence, student: student)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(sequence.title.isEmpty ? sequence.activity : sequence.title).font(.headline)
                                let proposal = SenseiStore(context: context).gradeProposal(for: student, in: sequence)
                                Text(proposal.value.map { "Note calculée : \($0.formatted()) / 20" } ?? "Note incomplète")
                                    .foregroundStyle(.secondary)
                            }
                            .frame(minHeight: 44)
                        }
                    }
                }
                Section("Notes simples") {
                    let grades = (student.grades ?? []).filter { !$0.isGone && !$0.isCorrection }.sorted {
                        if $0.day != $1.day { return $0.day > $1.day }
                        return $0.id.uuidString < $1.id.uuidString
                    }
                    ForEach(grades) { grade in
                        NavigationLink {
                            SimpleGradeDetail(student: student, grade: grade)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(grade.title).font(.headline)
                                Text("\(grade.value.formatted()) / 20 · \(assessmentDayText(grade.day))")
                            }
                            .frame(minHeight: 44)
                        }
                    }
                    Button { addingGrade = true } label: { Label("Ajouter une note simple", systemImage: "plus.circle") }
                        .frame(minHeight: 44)
                }
            }
            .navigationTitle("Progression")
            .sheet(isPresented: $addingGrade) { AssessmentGradeEditor(student: student, mode: .simple(nil)) }
        }
    }
}

private struct AssessmentProgressDetail: View {
    let sequence: TeachingSequence
    let student: Student
    @Environment(\.modelContext) private var context

    var body: some View {
        if sequence.isGone || student.isGone {
            AssessmentUnavailableView()
        } else {
            let store = SenseiStore(context: context)
            let criteria = sequence.framework?.orderedAssessmentCriteria ?? []
            List {
                if let framework = sequence.framework, !framework.isGone {
                    Section("Moyenne des niveaux renseignés") {
                        let averages = AssessmentMoment.allCases.map { moment in
                            averageLevel(criteria.map {
                                store.entry(for: student, criterion: $0, sequence: sequence, moment: moment)
                            })
                        }
                        AssessmentProgressChart(values: averages, maximum: framework.levelCount)
                        Text("Les données non saisies et NE ne sont pas des zéros.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(criteria) { criterion in
                        Section(criterion.name) {
                            let entries = AssessmentMoment.allCases.map {
                                store.entry(for: student, criterion: criterion, sequence: sequence, moment: $0)
                            }
                            AssessmentProgressChart(values: entries.map { $0.rank.map(Double.init) },
                                                    maximum: framework.levelCount)
                            ForEach(Array(AssessmentMoment.allCases.enumerated()), id: \.offset) { index, moment in
                                LabeledContent(moment.assessmentLabel, value: entries[index].assessmentLabel)
                            }
                        }
                    }
                }
                Section {
                    NavigationLink("Note détaillée et correction") {
                        AssessmentGradeDetailView(sequence: sequence, student: student)
                    }
                }
            }
            .navigationTitle(sequence.title.isEmpty ? sequence.activity : sequence.title)
        }
    }
}

/// Segments break whenever a value is missing. Text provides the same
/// information to VoiceOver and at large text sizes.
private struct AssessmentProgressChart: View {
    let values: [Double?]
    let maximum: Int

    private struct Sample: Identifiable {
        let id: Int
        let value: Double
        let segment: Int
    }

    private var samples: [Sample] {
        var segment = 0
        return values.enumerated().compactMap { index, value in
            guard let value else { segment += 1; return nil }
            return Sample(id: index, value: value, segment: segment)
        }
    }

    var body: some View {
        if samples.isEmpty {
            Text("Aucun niveau renseigné.").foregroundStyle(.secondary)
        } else {
            Chart(samples) { sample in
                LineMark(x: .value("Moment", sample.id), y: .value("Niveau", sample.value),
                         series: .value("Série", sample.segment))
                PointMark(x: .value("Moment", sample.id), y: .value("Niveau", sample.value))
            }
            // Room at both ends, so that the three names of moments are shown.
            .chartXScale(domain: -0.4...2.4)
            .chartYScale(domain: 1...Double(max(2, min(6, maximum))))
            .chartXAxis {
                AxisMarks(values: [0, 1, 2]) { axis in
                    AxisGridLine()
                    AxisValueLabel(centered: false, anchor: .top) {
                        if let index = axis.as(Int.self), AssessmentMoment.allCases.indices.contains(index) {
                            Text(AssessmentMoment.allCases[index].assessmentLabel)
                        }
                    }
                }
            }
            .frame(height: 180)
            .accessibilityHidden(true)
        }
        ForEach(Array(AssessmentMoment.allCases.enumerated()), id: \.offset) { index, moment in
            Text("\(moment.assessmentLabel) : \(values[index].map { $0.formatted(.number.precision(.fractionLength(0...2))) } ?? "Pas de niveau")")
                .font(.subheadline)
        }
    }
}

struct AssessmentGradeListView: View {
    let sequence: TeachingSequence
    @Environment(\.modelContext) private var context

    var body: some View {
        if sequence.isGone {
            AssessmentUnavailableView()
        } else {
            let store = SenseiStore(context: context)
            List {
                ForEach(store.assessmentRows(for: sequence)) { student in
                    NavigationLink {
                        AssessmentGradeDetailView(sequence: sequence, student: student)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(student.fullName).font(.headline)
                            Text(store.gradeProposal(for: student, in: sequence).value.map {
                                "Calculée : \($0.formatted()) / 20"
                            } ?? "Note incomplète")
                            if let correction = store.correction(for: student, in: sequence) {
                                Text("Correction : \(correction.value.formatted()) / 20")
                            }
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
            .navigationTitle("Notes")
        }
    }
}

struct AssessmentGradeDetailView: View {
    let sequence: TeachingSequence
    let student: Student
    @Environment(\.modelContext) private var context
    @State private var editing = false
    @State private var removing = false
    @State private var failure: String?

    var body: some View {
        if sequence.isGone || student.isGone {
            AssessmentUnavailableView()
        } else {
            let store = SenseiStore(context: context)
            let proposal = store.gradeProposal(for: student, in: sequence)
            let correction = store.correction(for: student, in: sequence)
            List {
                Section("Note calculée") {
                    Text(proposal.value.map { "\($0.formatted()) / 20" } ?? "Note incomplète")
                        .font(.title2.bold())
                        .accessibilityIdentifier("assessment-computed-grade")
                    Text("Points obtenus ÷ points possibles × 20, arrondi au demi-point.")
                        .foregroundStyle(.secondary)
                    if proposal.value == nil && proposal.components.allSatisfy({ $0.issues.isEmpty }) {
                        Text("Aucun critère évalué avec des points possibles.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Provenance des points") {
                    ForEach(sequence.framework?.orderedAssessmentCriteria ?? []) { criterion in
                        if let component = proposal.components.first(where: { $0.criterionID == criterion.id }) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(criterion.name).font(.headline)
                                Text("\(component.moment.assessmentLabel) · \(component.entry.assessmentLabel)")
                                Text("\(component.earned?.formatted() ?? "—") / \(component.maximum?.formatted() ?? "—") points")
                                if !component.included { Text("Facultatif : exclu du calcul").foregroundStyle(.secondary) }
                                ForEach(Array(component.issues.enumerated()), id: \.offset) { _, issue in
                                    Label(issue.assessmentIssueLabel, systemImage: "exclamationmark.triangle")
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                }
                Section {
                    if let correction {
                        LabeledContent("Correction saisie", value: "\(correction.value.formatted()) / 20")
                        Text("Le \(assessmentDayText(correction.day))").foregroundStyle(.secondary)
                    } else { Text("Aucune correction saisie.") }
                    Button(correction == nil ? "Saisir une correction" : "Modifier la correction") { editing = true }
                        .frame(minHeight: 44)
                    if correction != nil {
                        Button("Supprimer la correction", role: .destructive) { removing = true }
                            .frame(minHeight: 44)
                    }
                } header: {
                    Text("Correction manuelle")
                } footer: {
                    Text("La correction reste distincte de la proposition calculée. Le report dans Pronote reste manuel.")
                }
            }
            .navigationTitle(student.fullName)
            .sheet(isPresented: $editing) { AssessmentGradeEditor(student: student, mode: .correction(sequence)) }
            .confirmationDialog("Supprimer cette correction ?", isPresented: $removing, titleVisibility: .visible) {
                Button("Supprimer la correction", role: .destructive) {
                    guard let correction, !correction.isGone else { return }
                    do { try store.deleteGrade(correction) } catch { failure = assessmentErrorMessage(error) }
                }
            }
            .assessmentAlert($failure)
        }
    }
}

private struct SimpleGradeDetail: View {
    let student: Student
    let grade: Grade
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var removing = false
    @State private var failure: String?

    var body: some View {
        if grade.isGone || student.isGone {
            AssessmentUnavailableView()
        } else {
            Form {
                LabeledContent("Note", value: "\(grade.value.formatted()) / 20")
                LabeledContent("Jour", value: assessmentDayText(grade.day))
                Button("Modifier") { editing = true }.frame(minHeight: 44)
                Button("Supprimer", role: .destructive) { removing = true }.frame(minHeight: 44)
            }
            .navigationTitle(grade.title)
            .sheet(isPresented: $editing) { AssessmentGradeEditor(student: student, mode: .simple(grade)) }
            .confirmationDialog("Supprimer cette note ?", isPresented: $removing, titleVisibility: .visible) {
                Button("Supprimer", role: .destructive) {
                    do {
                        guard !grade.isGone else { dismiss(); return }
                        try SenseiStore(context: context).deleteGrade(grade)
                        dismiss()
                    } catch { failure = assessmentErrorMessage(error) }
                }
            }
            .assessmentAlert($failure)
        }
    }
}

private struct AssessmentGradeEditor: View {
    enum Mode {
        case correction(TeachingSequence)
        case simple(Grade?)
    }

    let student: Student
    let mode: Mode
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var value = ""
    @State private var date = AppClock.now
    @State private var failure: String?

    private var unavailable: Bool {
        guard !student.isGone else { return true }
        switch mode {
        case .correction(let sequence): return sequence.isGone
        case .simple(let grade): return grade?.isGone == true
        }
    }

    private var isCorrection: Bool {
        if case .correction = mode { return true }
        return false
    }

    private var number: Double? {
        guard let number = Double(value.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")),
              number.isFinite && (0...20).contains(number)
        else { return nil }
        return number
    }

    var body: some View {
        if unavailable {
            AssessmentUnavailableView()
        } else {
            NavigationStack {
                Form {
                    Text(student.fullName).font(.headline)
                    if !isCorrection { TextField("Titre", text: $title) }
                    TextField("Note sur 20", text: $value).keyboardType(.decimalPad)
                        .accessibilityIdentifier("assessment-grade-value")
                    DatePicker("Jour", selection: $date, displayedComponents: .date).frenchDates()
                    if number == nil && !value.isEmpty { Text("Entre 0 et 20.").foregroundStyle(.secondary) }
                }
                .navigationTitle(isCorrection ? "Correction" : "Note simple")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Enregistrer", action: save)
                            .disabled(number == nil || (!isCorrection && title.trimmed.isEmpty))
                    }
                }
                .onAppear {
                    let store = SenseiStore(context: context)
                    let grade: Grade? = switch mode {
                    case .correction(let sequence): store.correction(for: student, in: sequence)
                    case .simple(let grade): grade
                    }
                    if let grade, !grade.isGone {
                        title = grade.title
                        value = String(grade.value).replacingOccurrences(of: ".", with: ",")
                        date = grade.day.start(in: .current)
                    }
                }
            }
            .assessmentAlert($failure)
        }
    }

    private func save() {
        guard !unavailable, let number else { return }
        let store = SenseiStore(context: context)
        let day = store.day(date)
        do {
            switch mode {
            case .correction(let sequence):
                try store.setCorrection(number, for: student, in: sequence, day: day)
            case .simple(let grade):
                if let grade { try store.updateSimpleGrade(grade, title: title, value: number, day: day) }
                else { try store.addSimpleGrade(title: title, value: number, for: student, day: day) }
            }
            dismiss()
        } catch { failure = assessmentErrorMessage(error) }
    }
}
