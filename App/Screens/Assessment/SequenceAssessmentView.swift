import SenseiCore
import SwiftData
import SwiftUI

struct SequenceAssessmentView: View {
    let sequence: TeachingSequence
    @Environment(\.modelContext) private var context
    @Query(sort: \AssessmentFramework.name) private var frameworks: [AssessmentFramework]
    @State private var moment: AssessmentMoment = .diagnostic
    @State private var choosingFramework = false
    @State private var dateEditor = false
    @State private var exportEditor = false
    @State private var failure: String?
    @State private var entryMode = 0

    private var store: SenseiStore { SenseiStore(context: context) }

    var body: some View {
        if sequence.isGone {
            AssessmentUnavailableView()
        } else {
            List {
                Section("Référentiel") {
                    if let framework = sequence.framework, !framework.isGone {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(framework.name).font(.headline)
                            Text("\(framework.orderedAssessmentCriteria.count) critères · \(framework.levelCount) niveaux")
                                .foregroundStyle(.secondary)
                            if sequence.hasAssessmentResults {
                                Label("Référentiel verrouillé", systemImage: "lock")
                            }
                        }
                    } else {
                        Text("Aucun référentiel associé.")
                    }
                    if !sequence.hasAssessmentResults {
                        Button(sequence.framework == nil ? "Choisir un référentiel" : "Changer de référentiel") {
                            choosingFramework = true
                        }
                        .frame(minHeight: 44)
                        .accessibilityIdentifier("assessment-choose-framework")
                    }
                    NavigationLink("Gérer les référentiels") { FrameworkListView() }
                        .frame(minHeight: 44)
                }
                if let framework = sequence.framework, !framework.isGone {
                    assessmentSections(framework)
                }
            }
            .navigationTitle("Évaluation")
            .sheet(isPresented: $choosingFramework) { frameworkChooser }
            .sheet(isPresented: $dateEditor) {
                AssessmentDateEditor(sequence: sequence, moment: moment)
            }
            .sheet(isPresented: $exportEditor) {
                AssessmentExportView(sequence: sequence)
            }
            .assessmentAlert($failure)
        }
    }

    @ViewBuilder
    private func assessmentSections(_ framework: AssessmentFramework) -> some View {
        let students = store.assessmentRows(for: sequence)
        Section("Saisie") {
            Picker("Moment", selection: $moment) {
                ForEach(AssessmentMoment.allCases, id: \.self) { Text($0.assessmentLabel).tag($0) }
            }
            .accessibilityIdentifier("assessment-moment")
            Button {
                dateEditor = true
            } label: {
                let scheduledDay = store.assessment(for: sequence, moment: moment)?.day
                LabeledContent("Date", value: scheduledDay.map { assessmentDayText($0, calendar: store.calendar) } ?? "À préciser")
            }
            .frame(minHeight: 44)
            Picker("Organisation", selection: $entryMode) {
                Text("Par élève").tag(0)
                Text("Par critère").tag(1)
            }
        }
        if students.isEmpty {
            Text("Aucun élève dans cette séquence.")
        } else if entryMode == 0 {
            Section("Élèves") {
                ForEach(students) { student in
                    NavigationLink {
                        AssessmentStudentEntryView(sequence: sequence, student: student, moment: moment)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(student.fullName).font(.headline)
                            let entries = framework.orderedAssessmentCriteria.map {
                                store.entry(for: student, criterion: $0, sequence: sequence, moment: moment)
                            }
                            Text("\(entries.filter { $0 != .missing }.count)/\(entries.count) renseignés")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        } else {
            Section("Critères") {
                ForEach(framework.orderedAssessmentCriteria) { criterion in
                    NavigationLink {
                        AssessmentCriterionEntryView(sequence: sequence, criterion: criterion, moment: moment)
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(criterion.name).font(.headline)
                            let entered = students.filter {
                                store.entry(for: $0, criterion: criterion, sequence: sequence, moment: moment) != .missing
                            }.count
                            Text("\(entered)/\(students.count) renseignés").foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
        }
        Section("Distribution de classe · \(moment.assessmentLabel)") {
            ForEach(framework.orderedAssessmentCriteria) { criterion in
                AssessmentDistributionRow(criterion: criterion, entries: students.map {
                    store.entry(for: $0, criterion: criterion, sequence: sequence, moment: moment)
                })
            }
        }
        Section("Notes et export") {
            NavigationLink("Notes calculées et corrections") {
                AssessmentGradeListView(sequence: sequence)
            }
            .frame(minHeight: 44)
            Button { exportEditor = true } label: {
                Label("Exporter une sélection", systemImage: "square.and.arrow.up")
            }
            .frame(minHeight: 44)
            .disabled(students.isEmpty)
        }
    }

    private var frameworkChooser: some View {
        NavigationStack {
            List {
                Button("Aucun référentiel") { select(nil) }.frame(minHeight: 44)
                ForEach(frameworks.filter { !$0.isGone && !$0.isArchived }) { framework in
                    Button { select(framework) } label: {
                        VStack(alignment: .leading) {
                            Text(framework.name).font(.headline)
                            Text([framework.activity, framework.level?.label, framework.track?.label]
                                .compactMap { $0 }.joined(separator: " · "))
                                .foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 44, alignment: .leading)
                    }
                }
            }
            .navigationTitle("Choisir un référentiel")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuler") { choosingFramework = false } } }
        }
        .assessmentAlert($failure)
    }

    private func select(_ framework: AssessmentFramework?) {
        do {
            try store.setFramework(framework, for: sequence)
            choosingFramework = false
        } catch { failure = assessmentErrorMessage(error) }
    }
}

private struct AssessmentDateEditor: View {
    let sequence: TeachingSequence
    let moment: AssessmentMoment
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var hasDate = false
    @State private var date = AppClock.now
    @State private var failure: String?

    var body: some View {
        if sequence.isGone {
            AssessmentUnavailableView()
        } else {
            NavigationStack {
                Form {
                    Toggle("Date renseignée", isOn: $hasDate)
                    if hasDate { DatePicker("Jour", selection: $date, displayedComponents: .date).frenchDates() }
                }
                .navigationTitle(moment.assessmentLabel)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Enregistrer") {
                            let store = SenseiStore(context: context)
                            do {
                                try store.setAssessmentDay(hasDate ? store.day(date) : nil, for: sequence, moment: moment)
                                dismiss()
                            } catch { failure = assessmentErrorMessage(error) }
                        }
                    }
                }
                .onAppear {
                    if let day = SenseiStore(context: context).assessment(for: sequence, moment: moment)?.day {
                        hasDate = true
                        date = day.start(in: .current)
                    }
                }
            }
            .assessmentAlert($failure)
        }
    }
}

private struct AssessmentStudentEntryView: View {
    let sequence: TeachingSequence
    let student: Student
    let moment: AssessmentMoment

    var body: some View {
        if sequence.isGone || student.isGone {
            AssessmentUnavailableView()
        } else {
            List {
                Section(moment.assessmentLabel) {
                    ForEach(sequence.framework?.orderedAssessmentCriteria ?? []) { criterion in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(criterion.name).font(.headline)
                            if !criterion.details.isEmpty { Text(criterion.details) }
                            AssessmentEntryMenu(sequence: sequence, student: student, criterion: criterion, moment: moment)
                        }
                    }
                }
                Section {
                    NavigationLink("Voir la note détaillée") {
                        AssessmentGradeDetailView(sequence: sequence, student: student)
                    }
                    NavigationLink("Voir la progression") { StudentProgressView(student: student) }
                }
            }
            .navigationTitle(student.fullName)
        }
    }
}

private struct AssessmentCriterionEntryView: View {
    let sequence: TeachingSequence
    let criterion: FrameworkCriterion
    let moment: AssessmentMoment
    @Environment(\.modelContext) private var context

    var body: some View {
        if sequence.isGone || criterion.isGone {
            AssessmentUnavailableView()
        } else {
            let store = SenseiStore(context: context)
            let students = store.assessmentRows(for: sequence)
            List {
                Section(moment.assessmentLabel) {
                    if !criterion.details.isEmpty { Text(criterion.details) }
                    ForEach((criterion.levels ?? []).filter { !$0.isGone }.sorted { $0.rank < $1.rank }) { level in
                        VStack(alignment: .leading) {
                            Text("Niveau \(level.rank) · \(level.points.formatted()) points").font(.headline)
                            if !level.details.isEmpty { Text(level.details) }
                        }
                    }
                }
                Section("Élèves") {
                    ForEach(students) { student in
                        VStack(alignment: .leading) {
                            Text(student.fullName).font(.headline)
                            AssessmentEntryMenu(sequence: sequence, student: student, criterion: criterion, moment: moment)
                        }
                    }
                }
                Section("Distribution") {
                    AssessmentDistributionRow(criterion: criterion, entries: students.map {
                        store.entry(for: $0, criterion: criterion, sequence: sequence, moment: moment)
                    })
                }
            }
            .navigationTitle(criterion.name)
        }
    }
}

private struct AssessmentEntryMenu: View {
    let sequence: TeachingSequence
    let student: Student
    let criterion: FrameworkCriterion
    let moment: AssessmentMoment
    @Environment(\.modelContext) private var context
    @State private var failure: String?

    var body: some View {
        if sequence.isGone || student.isGone || criterion.isGone {
            AssessmentUnavailableView()
        } else {
            let entry = SenseiStore(context: context).entry(for: student, criterion: criterion,
                                                           sequence: sequence, moment: moment)
            Menu {
                choice(.missing, title: "Non saisi (effacer)", current: entry)
                choice(.notAssessed, title: "NE · Non évalué", current: entry)
                ForEach((criterion.levels ?? []).filter { !$0.isGone }.sorted { $0.rank < $1.rank }) { level in
                    choice(.level(level.rank),
                           title: "Niveau \(level.rank) · \(level.points.formatted()) points"
                           + (level.details.isEmpty ? "" : " · \(level.details)"), current: entry)
                }
            } label: {
                Label(entry.assessmentLabel, systemImage: "chevron.up.chevron.down")
                    .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityLabel("\(student.fullName), \(criterion.name), \(entry.assessmentLabel)")
            .accessibilityHint("Choisir un niveau, non évalué ou effacer la saisie.")
            .assessmentAlert($failure)
        }
    }

    private func choice(_ option: EvaluationEntry, title: String, current: EvaluationEntry) -> some View {
        Button {
            do {
                try SenseiStore(context: context).setEntry(option, for: student, criterion: criterion,
                                                           sequence: sequence, moment: moment)
            } catch { failure = assessmentErrorMessage(error) }
        } label: {
            if current == option { Label(title, systemImage: "checkmark") }
            else { Text(title) }
        }
    }
}

private struct AssessmentDistributionRow: View {
    let criterion: FrameworkCriterion
    let entries: [EvaluationEntry]

    var body: some View {
        if criterion.isGone {
            AssessmentUnavailableView()
        } else {
            let distribution = LevelDistribution(entries)
            VStack(alignment: .leading, spacing: 6) {
                Text(criterion.name).font(.headline)
                ForEach((criterion.levels ?? []).filter { !$0.isGone }.sorted { $0.rank < $1.rank }) { level in
                    let count = distribution.counts[level.rank, default: 0]
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Niveau \(level.rank) : \(count)")
                            .font(.subheadline)
                        if !entries.isEmpty {
                            ProgressView(value: Double(count), total: Double(entries.count))
                                .accessibilityHidden(true)
                        }
                    }
                }
                Text("NE : \(distribution.notAssessed) · Non saisis : \(distribution.missing)")
                    .font(.subheadline)
                if let average = averageLevel(entries) {
                    Text("Moyenne des niveaux : \(average.formatted(.number.precision(.fractionLength(0...2))))")
                        .font(.subheadline)
                }
            }
        }
    }
}
