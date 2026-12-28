import SenseiCore
import SwiftData
import SwiftUI

/// The card of a student, in a sheet: who they are, what they missed and their
/// exemptions.
struct StudentCardView: View {
    let student: Student

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    /// Changes when the snapshot has to be made again.
    @State private var revision = 0
    @State private var sheet: CardSheet?
    @State private var deletion: StudentCardSnapshot.ExemptionPeriod?
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false

    private enum CardSheet: Identifiable {
        case rename
        case addExemption
        case editExemption(StudentCardSnapshot.ExemptionPeriod)

        var id: String {
            switch self {
            case .rename: "rename"
            case .addExemption: "addExemption"
            case .editExemption(let exemption): "editExemption-\(exemption.id)"
            }
        }
    }

    init(student: Student) {
        self.student = student
    }

    var body: some View {
        let _ = revision
        NavigationStack {
            Group {
                if student.isGone {
                    Color.clear
                } else {
                    let card = StudentCardSnapshot(student: student, store: store, today: .now)
                    content(card)
                        .toolbar { actionsMenu(isArchived: card.isArchived) }
                }
            }
            .navigationTitle("Fiche de l'élève")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fermer") { dismiss() }
                        .accessibilityIdentifier("close-card")
                }
            }
        }
        .sheet(item: $sheet, onDismiss: { revision += 1 }) { sheet in
            switch sheet {
            case .rename:
                StudentEditorView(mode: .rename(student))
            case .addExemption:
                ExemptionEditorView(mode: .add(student)) { revision += 1 }
            case .editExemption(let exemption):
                ExemptionEditorView(mode: .edit(id: exemption.id, range: exemption.range)) {
                    revision += 1
                }
            }
        }
        .alert(
            "Supprimer cette dispense ?", isPresented: $isConfirmingDeletion, presenting: deletion
        ) { exemption in
            Button("Supprimer", role: .destructive) { delete(exemption.id) }
            Button("Annuler", role: .cancel) {}
        } message: { exemption in
            Text(exemption.text)
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func content(_ card: StudentCardSnapshot) -> some View {
        List {
            identity(card)
            yearTotals(card.year)
            sequences(card.sequences)
            events(card.events)
            exemptions(card.exemptions)
        }
    }

    // MARK: Sections

    private func identity(_ card: StudentCardSnapshot) -> some View {
        Section {
            VStack(alignment: .leading, spacing: 4) {
                Text(card.name)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("card-name")
                if card.isArchived {
                    Text("Archivé")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("card-archived")
                }
            }
            if let className = card.className {
                LabeledContent("Classe", value: className)
                    .spoken("Classe : \(className)", id: "card-class")
            }
            if !card.groupNames.isEmpty {
                let title = card.groupNames.count > 1 ? "Groupes" : "Groupe"
                let names = card.groupNames.joined(separator: ", ")
                LabeledContent(title, value: names)
                    .spoken("\(title) : \(names)", id: "card-groups")
            }
        }
    }

    private func yearTotals(_ totals: AttendanceTotals) -> some View {
        Section {
            total("Absences", totals.absences, id: "year-absences")
            total("Oublis de matériel", totals.forgottenKits, id: "year-kits")
            total("Séances dispensées", totals.exemptions, id: "year-exemptions")
        } header: {
            header("Cette année")
        }
    }

    private func total(_ title: String, _ count: Int, id: String) -> some View {
        LabeledContent {
            Text("\(count)")
                .fontWeight(.semibold)
                .foregroundStyle(count > 0 ? Color.primary : Color.secondary)
        } label: {
            Text(title)
        }
        .spoken("\(title) : \(count)", id: id)
    }

    private func sequences(_ sequences: [StudentCardSnapshot.SequenceTotals]) -> some View {
        Section {
            if sequences.isEmpty {
                empty("Aucune séance validée.", id: "no-sequence-totals")
            }
            ForEach(Array(sequences.enumerated()), id: \.element.id) { index, sequence in
                VStack(alignment: .leading, spacing: 2) {
                    Text(sequence.activity)
                        .fontWeight(.medium)
                    Text(sequence.details)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(sequence.totals)
                }
                .spoken(sequence.words, id: "card-sequence-\(index + 1)")
            }
        } header: {
            header("Par séquence")
        }
    }

    private func events(_ events: [StudentCardSnapshot.Event]) -> some View {
        Section {
            if events.isEmpty {
                empty(noEventText, id: "no-event")
            }
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                // Side by side, or one under the other with very large text.
                let layout =
                    typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    HStack(spacing: 12) {
                        Image(systemName: "circle.fill")
                            .imageScale(.small)
                            .foregroundStyle(event.isAbsence ? Color.red : Color.orange)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.text)
                                .fontWeight(.medium)
                            Text(event.activity)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Text(event.day)
                        .foregroundStyle(.secondary)
                }
                .spoken("\(event.text), \(event.activity), \(event.spokenDay)", id: "event-\(index + 1)")
            }
        } header: {
            header("Absences et oublis")
        }
    }

    private func exemptions(_ exemptions: [StudentCardSnapshot.ExemptionPeriod]) -> some View {
        Section {
            if exemptions.isEmpty {
                empty("Aucune dispense.", id: "no-exemption")
            }
            ForEach(Array(exemptions.enumerated()), id: \.element.id) { index, exemption in
                row(exemption, number: index + 1)
            }
            Button {
                sheet = .addExemption
            } label: {
                Label("Ajouter une dispense", systemImage: "plus")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("add-exemption")
        } header: {
            header("Dispenses")
        }
    }

    private func row(_ exemption: StudentCardSnapshot.ExemptionPeriod, number: Int) -> some View {
        HStack(spacing: 12) {
            Button {
                sheet = .editExemption(exemption)
            } label: {
                HStack {
                    Text(exemption.text)
                        .foregroundStyle(Color.primary)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Image(systemName: "calendar")
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Dispense \(exemption.words)")
            .accessibilityHint("Changer les dates")
            .accessibilityIdentifier("exemption-\(number)")

            Button(role: .destructive) {
                deletion = exemption
                isConfirmingDeletion = true
            } label: {
                Image(systemName: "trash")
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Supprimer la dispense \(exemption.words)")
            .accessibilityIdentifier("delete-exemption-\(number)")
        }
        // Two buttons in one row: each one takes its own taps only.
        .buttonStyle(.borderless)
    }

    private func header(_ title: String) -> some View {
        Text(title).textCase(nil)
    }

    private func empty(_ sentence: String, id: String) -> some View {
        Text(sentence)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier(id)
    }

    // MARK: Actions

    private func actionsMenu(isArchived: Bool) -> some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Button("Renommer", systemImage: "pencil") { sheet = .rename }
                if isArchived {
                    Button("Restaurer", systemImage: "tray.and.arrow.up") { setArchived(false) }
                } else {
                    Button("Archiver", systemImage: "archivebox") { setArchived(true) }
                }
            } label: {
                Label("Actions", systemImage: "ellipsis.circle")
            }
            .accessibilityIdentifier("card-menu")
        }
    }

    private var store: SenseiStore {
        SenseiStore(context: context)
    }

    private func setArchived(_ isArchived: Bool) {
        attempt($saveFailed) {
            try store.setArchived(isArchived, for: student)
        }
        // After a failure too, to show what is really saved.
        revision += 1
    }

    private func delete(_ exemptionID: UUID) {
        attemptFromAlert($saveFailed) {
            guard let exemption = try store.exemption(exemptionID) else { return }
            try store.delete(exemption)
        }
        revision += 1
    }
}

extension View {
    /// Read as one sentence by VoiceOver.
    fileprivate func spoken(_ words: String, id: String) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(words)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier(id)
    }
}
