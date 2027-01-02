import SenseiCore
import SwiftData
import SwiftUI

enum NotebookRoute: Hashable, Identifiable {
    case index, page(UUID)
    var id: Self { self }
}

struct NotebookIndexView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var pages: [NotebookPage]
    @State private var filter = NotebookFilter()
    @State private var selected: FieldSession?

    private var sessions: [ClassSession] {
        return pages.compactMap { page -> ClassSession? in
            guard let session = page.session, !session.isGone, session.sequence != nil else { return nil }
            let date = session.day.start(in: .current).formatted(
                .dateTime.locale(Locale(identifier: "fr_FR")).day(.twoDigits).month(.twoDigits).year())
            let fields = [session.notebookTitle, session.notebookDate, date, page.text]
            return filter.matches(
                owner: session.sequence?.owner?.id, activity: session.sequence?.activity, fields: fields
            ) ? session : nil
        }.sorted {
            if $0.day != $1.day { return $0.day > $1.day }
            if $0.startMinute != $1.startMinute { return ($0.startMinute ?? -1) > ($1.startMinute ?? -1) }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    private var owners: [SequenceOwner] {
        var byID: [UUID: SequenceOwner] = [:]
        for page in pages {
            if let owner = page.session?.sequence?.owner { byID[owner.id] = owner }
        }
        return byID.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var activities: [String] {
        Set(pages.compactMap { $0.session?.sequence?.activity }).sorted()
    }

    private var filters: some View {
        let classes = owners
        return VStack(alignment: .leading, spacing: 0) {
            Menu {
                Picker("Classe ou groupe", selection: $filter.ownerID) {
                    Text("Toutes les classes").tag(nil as UUID?)
                    ForEach(classes, id: \.id) { owner in
                        Text(owner.name).tag(Optional(owner.id))
                    }
                }
            } label: {
                Label(classes.first { $0.id == filter.ownerID }?.name ?? "Toutes les classes", systemImage: "person.2")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("notebook-class")
            Menu {
                Picker("Activité", selection: $filter.activity) {
                    Text("Toutes les activités").tag(nil as String?)
                    ForEach(activities, id: \.self) { activity in
                        Text(activity).tag(Optional(activity))
                    }
                }
            } label: {
                Label(filter.activity ?? "Toutes les activités", systemImage: "figure.run")
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("notebook-activity")
        }
        .padding(.horizontal)
        .background(.bar)
        .onChange(of: classes.map(\.id)) { _, ids in
            if let id = filter.ownerID, !ids.contains(id) { filter.ownerID = nil }
        }
        .onChange(of: activities) { _, names in
            if let value = filter.activity, !names.contains(value) { filter.activity = nil }
        }
    }

    var body: some View {
        NavigationStack {
            let results = sessions
            List(results, id: \.id) { session in
                Button { selected = FieldSession(id: session.id) } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(session.notebookTitle).font(.headline)
                        Text(session.notebookDate).font(.subheadline)
                        if let page = session.notebookPage {
                            if !page.text.isEmpty { Text(page.text).lineLimit(2) }
                            if page.drawing != nil {
                                Label("Schéma", systemImage: "scribble").font(.caption)
                            }
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("notebook-entry-\(session.id)")
            }
            .pageBackdrop()
            .overlay {
                if pages.isEmpty {
                    ContentUnavailableView(
                        "Ton carnet est vide", systemImage: "book.closed",
                        description: Text("Ouvre une séance dans Planning ou Activités, puis touche « Carnet de la séance ».")
                    )
                } else if results.isEmpty {
                    ContentUnavailableView("Aucune page", systemImage: "line.3.horizontal.decrease.circle",
                        description: Text("Vérifie la recherche et les filtres."))
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { if !pages.isEmpty { filters } }
            .searchable(text: $filter.query, prompt: "Classe, activité, date ou texte")
            .navigationTitle("Carnet")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Fermer") { dismiss() } }
            }
        }
        .fullScreenCover(item: $selected) { NotebookPageView(sessionID: $0.id) }
    }
}

extension ClassSession {
    var notebookTitle: String {
        [sequence?.owner?.name, sequence?.activity].compactMap { $0 }.joined(separator: " · ")
    }

    var notebookDate: String {
        var label = fullDayText(day.start(in: .current), calendar: .current)
        if let minute = startMinute { label += String(format: " · %02d:%02d", minute / 60, minute % 60) }
        if isCancelled { label += " · Annulée" }
        return label
    }
}

struct NotebookFilter {
    var query = ""
    var ownerID: UUID?
    var activity: String?

    func matches(owner: UUID?, activity: String?, fields: [String]) -> Bool {
        guard ownerID == nil || ownerID == owner, self.activity == nil || self.activity == activity else {
            return false
        }
        return query.split(whereSeparator: \.isWhitespace).allSatisfy { word in
            fields.contains { $0.localizedStandardContains(String(word)) }
        }
    }
}
