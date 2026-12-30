import SenseiCore
import SwiftData
import SwiftUI

/// A document can be attached to a whole sequence or to one session, without
/// duplicating the file. The two initializers are integration points for Claude.
struct LibraryLinksView: View {
    let destination: LibraryDestination
    @Query private var uses: [LibraryUse]
    @Environment(\.modelContext) private var context
    @State private var picking = false
    @State private var notice: LibraryNotice?

    init(sequence: TeachingSequence) { destination = .sequence(sequence) }
    init(session: ClassSession) { destination = .session(session) }

    private var attached: [LibraryUse] {
        uses.filter { use in
            guard destination.matches(use), let item = use.item else { return false }
            return !item.isGone
        }.sorted { ($0.item?.title ?? "").localizedStandardCompare($1.item?.title ?? "") == .orderedAscending }
    }

    var body: some View {
        if destination.isGone {
            ContentUnavailableView("Séquence ou séance indisponible", systemImage: "doc")
        } else {
            List {
                Section {
                    if attached.isEmpty {
                        Text("Aucun document associé. Choisis une ressource de la bibliothèque.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(attached) { use in
                        if !use.isGone, let item = use.item, !item.isGone {
                            NavigationLink { LibraryItemDetail(item: item) } label: { LibraryRow(item: item) }
                                .swipeActions {
                                    Button(role: .destructive) {
                                        detach(use)
                                    } label: { Label("Retirer le lien", systemImage: "link.badge.minus") }
                                }
                            Button {
                                detach(use)
                            } label: {
                                Label("Retirer le lien vers \(item.title)", systemImage: "link.badge.minus")
                                    .font(.subheadline)
                                    .frame(minHeight: 44)
                            }
                        }
                    }
                    Button { picking = true } label: {
                        Label("Associer une ressource", systemImage: "link.badge.plus").frame(minHeight: 44)
                    }
                    NavigationLink("Gérer la bibliothèque") { LibraryView() }.frame(minHeight: 44)
                } header: {
                    Text("Documents associés")
                } footer: {
                    Text("Retirer un lien ne supprime pas la ressource ni ses autres liens.")
                }
            }
            .navigationTitle("Documents")
            .sheet(isPresented: $picking) { LibraryAttachPicker(destination: destination) }
            .libraryNotice($notice)
        }
    }

    private func detach(_ use: LibraryUse) {
        do { try SenseiStore(context: context).detachLibraryUse(use) }
        catch { notice = LibraryNotice(error) }
    }
}

private struct LibraryAttachPicker: View {
    let destination: LibraryDestination
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [LibraryItem]
    @State private var search = ""
    @State private var notice: LibraryNotice?

    private var shown: [LibraryItem] {
        items.filter {
            !$0.isGone && !$0.isArchived && !($0.uses ?? []).contains(where: destination.matches)
                && (search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) ||
                    $0.activity.localizedCaseInsensitiveContains(search))
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            Group {
                if destination.isGone {
                    ContentUnavailableView("Séance indisponible", systemImage: "doc")
                } else {
                    List {
                        if shown.isEmpty {
                            Text("Aucune autre ressource disponible. Ajoute-la dans la bibliothèque.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(shown) { item in
                            Button {
                                attach(item)
                            } label: { LibraryRow(item: item) }
                        }
                    }
                    .searchable(text: $search, prompt: "Titre ou activité")
                }
            }
            .navigationTitle("Associer un document")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Annuler") { dismiss() } }
            }
            .libraryNotice($notice)
        }
    }

    private func attach(_ item: LibraryItem) {
        do {
            try SenseiStore(context: context).attachLibraryItem(item, to: destination)
            dismiss()
        } catch { notice = LibraryNotice(error) }
    }
}
