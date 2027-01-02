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
    @State private var query = ""
    @State private var selected: FieldSession?

    private var sessions: [ClassSession] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return pages.compactMap { page -> ClassSession? in
            guard let session = page.session, !session.isGone, session.sequence != nil else { return nil }
            let date = session.day.start(in: .current).formatted(
                .dateTime.locale(Locale(identifier: "fr_FR")).day(.twoDigits).month(.twoDigits).year())
            let fields = [session.notebookTitle, session.notebookDate, date, page.text]
            return term.isEmpty || fields.contains { $0.localizedStandardContains(term) } ? session : nil
        }.sorted {
            if $0.day != $1.day { return $0.day > $1.day }
            if $0.startMinute != $1.startMinute { return ($0.startMinute ?? -1) > ($1.startMinute ?? -1) }
            return $0.id.uuidString < $1.id.uuidString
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
                    ContentUnavailableView.search(text: query)
                }
            }
            .searchable(text: $query, prompt: "Classe, activité, date ou texte")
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
