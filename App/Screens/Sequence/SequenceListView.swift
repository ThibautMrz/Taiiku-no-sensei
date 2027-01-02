import SenseiCore
import SwiftData
import SwiftUI

/// The sequences of all the classes and groups: those under way, to come and over.
struct SequenceListView: View {
    let selection: AppSelection
    /// Given again when the day changes.
    let today: Date
    let open: (RosterSheet) -> Void

    @Query private var classes: [SchoolClass]
    @Query private var groups: [StudentGroup]
    @Query private var allSequences: [TeachingSequence]
    // Only counted, so that the screen follows what is added and deleted elsewhere.
    @Query private var allSessions: [ClassSession]

    init(selection: AppSelection, today: Date, open: @escaping (RosterSheet) -> Void) {
        self.selection = selection
        self.today = today
        self.open = open
    }

    private var todayDay: SchoolDay { SchoolDay(today, calendar: .current) }

    var body: some View {
        let _ = allSessions.count
        let sections = SequenceListSnapshot(classes: classes, groups: groups, today: todayDay).sections(for: selection.activityFilter)
        List {
            Section {
                ChoiceButtons(
                    [
                        Choice(value: .current, title: "En cours", id: "sequences-current"),
                        Choice(value: .coming, title: "À venir", id: "sequences-coming"),
                        Choice(value: .finished, title: "Terminées", id: "sequences-finished"),
                    ], selected: selection.activityFilter
                ) { selection.activityFilter = $0 }
                .listRowInsets(ChoiceButtons<SequenceListSnapshot.State>.rowInsets)
            }
            if sections.isEmpty {
                Text(emptyText)
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityIdentifier("no-sequence")
            }
            ForEach(sections) { group in
                Section {
                    ownerButton(group)
                    if !selection.foldedActivityOwners.contains(group.id) {
                        ForEach(group.sequences) { item in
                            header(item)
                            ForEach(item.sessions) { session in row(session, of: item) }
                        }
                    }
                }
            }
        }
        .pageBackdrop()
        .navigationTitle("Séquences")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: lessonDestination) { id in
            SessionPlanView(sessionID: id, selection: selection, today: today, open: open)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                let owners = activeOwners(classes: classes, groups: groups)
                Menu {
                    ForEach(owners, id: \.id) { owner in
                        Button(owner.name) { open(.newSequence(owner)) }
                    }
                } label: {
                    Label("Nouvelle séquence", systemImage: "plus")
                }
                .disabled(owners.isEmpty)
                .accessibilityIdentifier("add-sequence")
            }
        }
    }

    // A discarded stack can send a late pop after switching to the board.
    private var lessonDestination: Binding<UUID?> {
        Binding(
            get: { selection.activityLessonID },
            set: { id in
                if selection.section == .activities { selection.activityLessonID = id }
            })
    }

    private func ownerButton(_ group: SequenceListSnapshot.OwnerSection) -> some View {
        let folded = selection.foldedActivityOwners.contains(group.id)
        return Button {
            if folded {
                selection.foldedActivityOwners.remove(group.id)
            } else {
                selection.foldedActivityOwners.insert(group.id)
            }
        } label: {
            HStack {
                Text(group.title).font(.headline).foregroundStyle(Color.primary)
                Spacer()
                Image(systemName: folded ? "chevron.right" : "chevron.down")
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(group.title)
        .accessibilityValue(folded ? "Replié" : "Déplié")
        .accessibilityHint(folded ? "Afficher les séquences" : "Masquer les séquences")
        .accessibilityIdentifier("fold-owner-\(group.id)")
    }

    private var emptyText: String {
        switch selection.activityFilter {
        case .current: "Aucune séquence en cours."
        case .coming: "Aucune séquence à venir."
        case .finished: "Aucune séquence terminée."
        }
    }

    private func header(_ item: SequenceListSnapshot.Item) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.headline)
                    if !item.subtitle.isEmpty { Text(item.subtitle).font(.subheadline) }
                    Text(item.days).font(.subheadline).foregroundStyle(Theme.quietText.color)
                }
                Spacer(minLength: 0)
                Badge(text: "\(item.doneCount)/\(item.sessions.count)", colors: Theme.exempt)
                    .accessibilityLabel("\(item.doneCount) séances passées sur \(item.sessions.count)")
            }
            ProgressView(value: item.progress)
                .tint(Theme.link.text.color)
                .accessibilityHidden(true)
            HStack(spacing: 20) {
                if let sequence = allSequences.first(where: { !$0.isGone && $0.id == item.id }) {
                    Button("Modifier") { open(.editSequence(sequence)) }
                        .accessibilityLabel("Modifier \(item.title)")
                        .accessibilityIdentifier("edit-sequence-\(item.title)")
                    Button("Copier") { open(.copySequence(sequence)) }
                        .accessibilityLabel("Copier \(item.title)")
                        .accessibilityIdentifier("copy-sequence-\(item.title)")
                }
            }
            .foregroundStyle(Theme.link.text.color)
            .frame(minHeight: 44)
            // Two buttons in one row: each one takes its own taps only.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }

    private func row(_ session: SequenceListSnapshot.Session, of item: SequenceListSnapshot.Item) -> some View {
        let (word, colors) = status(session)
        return Button {
            selection.activityLessonID = session.id
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title == "Séance \(session.number)" ? session.title : "Séance \(session.number) · \(session.title)")
                        .foregroundStyle(Color.primary).lineLimit(2)
                    Text(dayText(session.day.start(in: .current)))
                        .font(.subheadline)
                        .foregroundStyle(Theme.quietText.color)
                }
                Spacer(minLength: 0)
                Badge(text: word, colors: colors)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .accessibilityHint("Ouvrir la préparation")
        .accessibilityIdentifier("sequence-session-\(item.ownerID)-\(item.id)-\(session.number)")
    }

    private func status(_ session: SequenceListSnapshot.Session) -> (String, Theme.Pair) {
        if session.isCancelled { return ("Annulée", Theme.absent) }
        if session.isValidated { return ("Validée", Theme.present) }
        if session.day == todayDay { return ("Aujourd’hui", Theme.link) }
        return session.day < todayDay ? ("À valider", Theme.forgottenKit) : ("Prévue", Theme.exempt)
    }
}
