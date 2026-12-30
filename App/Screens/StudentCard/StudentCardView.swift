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
    @State private var scope = Scope.year
    /// Nil for the current sequence.
    @State private var chosenSequenceID: UUID?
    @State private var sheet: CardSheet?
    @State private var deletion: StudentCardSnapshot.ExemptionPeriod?
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false

    private let noSessionText = "Aucune séance validée."

    private enum Scope {
        case year
        case sequence
    }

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
                    let card = StudentCardSnapshot(student: student, store: store, today: AppClock.now)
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
                ExemptionEditorView(student: student, mode: .add) { revision += 1 }
            case .editExemption(let exemption):
                ExemptionEditorView(
                    student: student, mode: .edit(id: exemption.id, range: exemption.range)
                ) {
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
            Text("\(exemption.text)\nLes corrections faites à la main sont conservées.")
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func content(_ card: StudentCardSnapshot) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                identity(card)
                progressLink
                scopeControl
                switch scope {
                case .year:
                    StudentTotalsTiles(totals: card.year, idPrefix: "year")
                    exemptions(card.exemptions)
                    events(card.events, emptyText: noEventText)
                    sequences(card.sequences)
                    if !card.pastYears.isEmpty { pastYears(card.pastYears) }
                case .sequence:
                    sequence(card)
                }
            }
            .padding(Theme.margin)
        }
        .background(Color(uiColor: .systemGroupedBackground))
    }

    // MARK: Identity

    private func identity(_ card: StudentCardSnapshot) -> some View {
        HStack(alignment: .top, spacing: 12) {
            if !typeSize.isAccessibilitySize {
                InitialsCircle(name: card.name, colors: Theme.link)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(card.name)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("card-name")
                if card.isArchived {
                    Text("Archivé")
                        .fontWeight(.semibold)
                        .foregroundStyle(Theme.quietText.color)
                        .accessibilityIdentifier("card-archived")
                }
                if let className = card.className {
                    Text(className)
                        .font(.headline)
                        .spoken("Classe : \(className)", id: "card-class")
                }
                if !card.groupNames.isEmpty {
                    let title = card.groupNames.count > 1 ? "Groupes" : "Groupe"
                    let names = card.groupNames.joined(separator: ", ")
                    Text(names)
                        .spoken("\(title) : \(names)", id: "card-groups")
                }
                Text("Année \(card.schoolYear)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityIdentifier("card-year")
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.margin)
        .background(CardBackground())
    }

    private var progressLink: some View {
        NavigationLink {
            StudentProgressView(student: student)
        } label: {
            HStack(spacing: 12) {
                SymbolCircle(systemName: "chart.line.uptrend.xyaxis", colors: Theme.link)
                Text("Évaluations et notes").fontWeight(.semibold).foregroundStyle(Color.primary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityHidden(true)
            }
            .padding(Theme.margin)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(CardBackground())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("card-progress")
    }

    // MARK: Year or sequence

    private var scopeControl: some View {
        HStack(spacing: 4) {
            scopeButton("Année", .year, id: "scope-year")
            scopeButton("Séquence", .sequence, id: "scope-sequence")
        }
        .padding(4)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14))
    }

    /// The control of the system is less than 44 points high.
    private func scopeButton(_ title: String, _ value: Scope, id: String) -> some View {
        let isOn = scope == value
        let shape = RoundedRectangle(cornerRadius: 10)
        return Button {
            scope = value
        } label: {
            Text(title)
                .font(.body.weight(isOn ? .bold : .medium))
                .foregroundStyle(isOn ? Theme.link.text.color : Color.primary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? Theme.link.tint.color : .clear, in: shape)
                .overlay {
                    if isOn { shape.strokeBorder(Theme.link.text.color, lineWidth: 1.5) }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private func sequence(_ card: StudentCardSnapshot) -> some View {
        if let shown = card.sequence(chosen: chosenSequenceID) {
            sequenceChoice(shown, among: card.followed)
            StudentTotalsTiles(totals: shown.totals, idPrefix: "sequence")
            events(
                shown.events, emptyText: shown.hasValidatedSession ? noEventText : noSessionText)
        } else {
            empty(noSessionText, id: "no-sequence")
                .padding(.horizontal, Theme.margin)
                .background(CardBackground())
        }
    }

    /// A menu, except when there is only one sequence.
    @ViewBuilder
    private func sequenceChoice(
        _ shown: StudentCardSnapshot.FollowedSequence,
        among followed: [StudentCardSnapshot.FollowedSequence]
    ) -> some View {
        if followed.count > 1 {
            Menu {
                ForEach(followed) { sequence in
                    Button {
                        chosenSequenceID = sequence.id
                    } label: {
                        Text(sequence.activity)
                        Text(sequence.details)
                        if sequence.id == shown.id { Image(systemName: "checkmark") }
                    }
                }
            } label: {
                sequenceName(shown, isMenu: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Séquence : \(shown.words)")
            .accessibilityHint("Choisir une autre séquence")
            .accessibilityIdentifier("card-sequence-menu")
        } else {
            sequenceName(shown, isMenu: false)
                .spoken("Séquence : \(shown.words)", id: "card-sequence-shown")
        }
    }

    private func sequenceName(
        _ sequence: StudentCardSnapshot.FollowedSequence, isMenu: Bool
    ) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(sequence.activity)
                    .font(.headline)
                    .foregroundStyle(Color.primary)
                Text(sequence.details)
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 0)
            if isMenu {
                Image(systemName: "chevron.up.chevron.down")
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.link.text.color)
            }
        }
        .padding(.horizontal, Theme.margin)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 60)
        .background(CardBackground())
        .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
    }

    // MARK: Totals

    private func sequences(_ sequences: [StudentCardSnapshot.SequenceTotals]) -> some View {
        TitledCard(title: "Par séquence") {
            if sequences.isEmpty {
                empty(noSessionText, id: "no-sequence-totals")
            }
            ForEach(Array(sequences.enumerated()), id: \.element.id) { index, sequence in
                if index > 0 { Divider() }
                VStack(alignment: .leading, spacing: 2) {
                    Text(sequence.activity)
                        .fontWeight(.semibold)
                    Text(sequence.details)
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                    Text(sequence.totals)
                }
                .padding(.vertical, 8)
                .spoken(sequence.words, id: "card-sequence-\(index + 1)")
            }
        }
    }

    private func pastYears(_ years: [StudentCardSnapshot.PastYear]) -> some View {
        TitledCard(title: "Années précédentes") {
            ForEach(Array(years.enumerated()), id: \.element.id) { index, year in
                if index > 0 { Divider() }
                VStack(alignment: .leading, spacing: 2) {
                    Text(year.title)
                        .fontWeight(.semibold)
                    Text(year.totals)
                }
                .padding(.vertical, 8)
                .spoken(year.words, id: "past-year-\(index + 1)")
            }
        }
    }

    // MARK: Absences and forgotten kits

    private func events(_ events: [StudentCardSnapshot.Event], emptyText: String) -> some View {
        TitledCard(title: "Absences et oublis") {
            if events.isEmpty {
                empty(emptyText, id: "no-event")
            }
            ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                if index > 0 { Divider() }
                row(event)
                    .spoken(
                        "\(event.text), \(event.activity), \(event.spokenDay)", id: "event-\(index + 1)")
            }
        }
    }

    private func row(_ event: StudentCardSnapshot.Event) -> some View {
        // Very large, the state no longer fits on the right.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(event.day)
                    .fontWeight(.semibold)
                Text(event.place)
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            StateChip(
                word: event.isAbsence ? "Absence" : "Oubli",
                colors: event.isAbsence ? Theme.absent : Theme.forgottenKit)
        }
        .padding(.vertical, 8)
    }

    // MARK: Exemptions

    private func exemptions(_ exemptions: [StudentCardSnapshot.ExemptionPeriod]) -> some View {
        TitledCard(title: "Dispenses") {
            if exemptions.isEmpty {
                empty("Aucune dispense.", id: "no-exemption")
            }
            ForEach(Array(exemptions.enumerated()), id: \.element.id) { index, exemption in
                if index > 0 { Divider() }
                row(exemption, number: index + 1)
            }
            Divider()
            Button {
                sheet = .addExemption
            } label: {
                Label("Ajouter une dispense", systemImage: "plus")
                    .foregroundStyle(Theme.link.text.color)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("add-exemption")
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
                    Spacer(minLength: 8)
                    Image(systemName: "calendar")
                        .foregroundStyle(Theme.link.text.color)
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
                    .foregroundStyle(Theme.absent.text.color)
                    .frame(minWidth: 48, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Supprimer la dispense \(exemption.words)")
            .accessibilityIdentifier("delete-exemption-\(number)")
        }
        .buttonStyle(.plain)
    }

    private func empty(_ sentence: String, id: String) -> some View {
        Text(sentence)
            .foregroundStyle(Theme.quietText.color)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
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
