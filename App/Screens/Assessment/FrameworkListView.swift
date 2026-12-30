import SenseiCore
import SwiftData
import SwiftUI

struct FrameworkListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \AssessmentFramework.name) private var frameworks: [AssessmentFramework]
    @State private var search = ""
    @State private var creating = false

    private var filtered: [AssessmentFramework] {
        frameworks.filter {
            search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)
                || $0.activity.localizedCaseInsensitiveContains(search)
                || ($0.level?.label.localizedCaseInsensitiveContains(search) ?? false)
                || ($0.track?.label.localizedCaseInsensitiveContains(search) ?? false)
        }
    }

    var body: some View {
        List {
            if filtered.isEmpty {
                ContentUnavailableView("Aucun référentiel", systemImage: "list.bullet.clipboard",
                                       description: Text("Crée tes critères et ton propre barème."))
            }
            if filtered.contains(where: { !$0.isArchived }) {
                Section("Référentiels personnels") {
                    ForEach(filtered.filter { !$0.isArchived }) { framework in
                        NavigationLink { AssessmentFrameworkDetail(framework: framework) } label: {
                            frameworkRow(framework)
                        }
                    }
                }
            }
            if filtered.contains(where: \.isArchived) {
                Section("Archivés") {
                    ForEach(filtered.filter(\.isArchived)) { framework in
                        NavigationLink { AssessmentFrameworkDetail(framework: framework) } label: {
                            frameworkRow(framework)
                        }
                    }
                }
            }
        }
        .navigationTitle("Référentiels")
        .searchable(text: $search, prompt: "Nom, activité, niveau ou voie")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { creating = true } label: {
                    Label("Nouveau référentiel", systemImage: "plus")
                }
                .accessibilityIdentifier("assessment-create-framework")
            }
        }
        .sheet(isPresented: $creating) { AssessmentFrameworkEditor(framework: nil) }
    }

    private func frameworkRow(_ framework: AssessmentFramework) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(framework.name).font(.headline)
            Text([framework.activity, framework.level?.label, framework.track?.label]
                .compactMap { $0 }.joined(separator: " · "))
                .font(.subheadline).foregroundStyle(.secondary)
            Text("\(framework.orderedAssessmentCriteria.count) critères · \(framework.levelCount) niveaux")
                .font(.subheadline)
            if framework.hasAssessmentResults {
                Label("Verrouillé après évaluation", systemImage: "lock")
                    .font(.footnote)
            }
        }
        .frame(minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct AssessmentFrameworkDetail: View {
    let framework: AssessmentFramework
    @Environment(\.modelContext) private var context
    @State private var editing = false
    @State private var failure: String?
    @State private var copied: AssessmentFramework?

    var body: some View {
        List {
            Section {
                LabeledContent("Activité", value: framework.activity)
                LabeledContent("Niveau", value: framework.level?.label ?? "Tous")
                LabeledContent("Voie", value: framework.track?.label ?? "Toutes")
                LabeledContent("Niveaux", value: "\(framework.levelCount)")
                if framework.hasAssessmentResults {
                    Label("Référentiel verrouillé. Duplique-le pour le modifier.", systemImage: "lock")
                }
            }
            ForEach(framework.orderedAssessmentCriteria) { criterion in
                Section(criterion.name) {
                    if !criterion.details.isEmpty { Text(criterion.details) }
                    Text("Note : \(criterion.gradeMoment.assessmentLabel) · \(criterion.isRequired ? "Obligatoire" : "Facultatif")")
                        .foregroundStyle(.secondary)
                    ForEach((criterion.levels ?? []).sorted { $0.rank < $1.rank }) { level in
                        VStack(alignment: .leading) {
                            Text("Niveau \(level.rank) · \(level.points.formatted()) points").font(.headline)
                            if !level.details.isEmpty { Text(level.details) }
                        }
                    }
                }
            }
            Section {
                if !framework.hasAssessmentResults {
                    Button("Modifier le référentiel") { editing = true }
                        .frame(minHeight: 44)
                }
                Button {
                    run { copied = try SenseiStore(context: context).duplicateFramework(framework) }
                } label: { Label("Dupliquer et modifier", systemImage: "plus.square.on.square") }
                    .frame(minHeight: 44)
                Button(framework.isArchived ? "Réactiver" : "Archiver") {
                    run { try SenseiStore(context: context).archiveFramework(framework, archived: !framework.isArchived) }
                }
                .frame(minHeight: 44)
            } footer: {
                Text("Les évaluations existantes restent liées au référentiel d'origine. Aucun barème officiel n'est fourni.")
            }
        }
        .navigationTitle(framework.name)
        .sheet(isPresented: $editing) { AssessmentFrameworkEditor(framework: framework) }
        .sheet(item: $copied) { copy in AssessmentFrameworkEditor(framework: copy) }
        .assessmentAlert($failure)
    }

    private func run(_ action: () throws -> Void) {
        do { try action() } catch { failure = assessmentErrorMessage(error) }
    }
}

private struct AssessmentFrameworkEditor: View {
    let framework: AssessmentFramework?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft: AssessmentFrameworkDraft
    @State private var failure: String?

    init(framework: AssessmentFramework?) {
        self.framework = framework
        _draft = State(initialValue: framework.map(AssessmentFrameworkDraft.init) ?? AssessmentFrameworkDraft())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Référentiel personnel") {
                    TextField("Nom", text: $draft.name)
                        .accessibilityIdentifier("assessment-framework-name")
                    TextField("Activité", text: $draft.activity)
                    Picker("Niveau", selection: $draft.level) {
                        Text("Tous").tag(nil as SchoolLevel?)
                        ForEach(SchoolLevel.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                    }
                    Picker("Voie", selection: $draft.track) {
                        Text("Toutes").tag(nil as SchoolTrack?)
                        ForEach(SchoolTrack.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                    }
                    Stepper("Niveaux : \(draft.levelCount)", value: Binding(
                        get: { draft.levelCount }, set: { draft.resize(to: $0) }), in: 2...6)
                }
                ForEach($draft.criteria) { $criterion in
                    Section {
                        TextField("Nom du critère", text: $criterion.name)
                        TextField("Description", text: $criterion.details, axis: .vertical)
                        Toggle("Obligatoire pour la note", isOn: $criterion.required)
                        Picker("Moment de référence", selection: $criterion.moment) {
                            ForEach(AssessmentMoment.allCases, id: \.self) { Text($0.assessmentLabel).tag($0) }
                        }
                        ForEach($criterion.levels) { $level in
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Niveau \(level.rank)").font(.headline)
                                TextField("Description du niveau", text: $level.details, axis: .vertical)
                                HStack {
                                    Text("Points")
                                    TextField("Points", value: $level.points, format: .number)
                                        .multilineTextAlignment(.trailing)
                                        .keyboardType(.decimalPad)
                                        .accessibilityLabel("Points du niveau \(level.rank)")
                                }
                            }
                        }
                        if draft.criteria.count > 1 {
                            Button("Retirer ce critère", role: .destructive) {
                                let id = criterion.id
                                draft.criteria.removeAll { $0.id == id }
                            }
                            .frame(minHeight: 44)
                        }
                    } header: {
                        Text(criterion.name.trimmed.isEmpty ? "Critère" : criterion.name)
                    }
                }
                Section {
                    Button {
                        draft.criteria.append(AssessmentCriterionDraft(levelCount: draft.levelCount))
                    } label: { Label("Ajouter un critère", systemImage: "plus.circle") }
                        .frame(minHeight: 44)
                } footer: {
                    Text("Définis toi-même les points de chaque niveau. Le maximum d'un critère est son plus grand nombre de points.")
                }
            }
            .navigationTitle(framework == nil ? "Nouveau référentiel" : "Modifier le référentiel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Enregistrer", action: save)
                        .disabled(!draft.isValid)
                        .accessibilityIdentifier("assessment-save-framework")
                }
            }
        }
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .assessmentAlert($failure)
    }

    private func save() {
        let store = SenseiStore(context: context)
        do {
            if let framework {
                try store.updateFramework(framework, draft: draft)
            } else {
                try store.createFramework(draft)
            }
            dismiss()
        } catch { failure = assessmentErrorMessage(error) }
    }
}

extension AssessmentMoment {
    var assessmentLabel: String {
        switch self {
        case .diagnostic: "Diagnostic"
        case .formative: "Formative"
        case .final: "Finale"
        }
    }
}

extension EvaluationEntry {
    var assessmentLabel: String {
        switch self {
        case .missing: "Non saisi"
        case .notAssessed: "NE · Non évalué"
        case .level(let rank): "Niveau \(rank)"
        }
    }
}

func assessmentErrorMessage(_ error: Error) -> String {
    if let refusal = error as? AssessmentRefusal { return refusal.localizedDescription }
    logFailure("Assessment save", error)
    return "L'enregistrement a échoué. Réessaie."
}

extension View {
    func assessmentAlert(_ failure: Binding<String?>) -> some View {
        alert("Impossible de continuer", isPresented: Binding(
            get: { failure.wrappedValue != nil },
            set: { if !$0 { failure.wrappedValue = nil } })) {
                Button("OK", role: .cancel) { failure.wrappedValue = nil }
            } message: { Text(failure.wrappedValue ?? "") }
    }
}
