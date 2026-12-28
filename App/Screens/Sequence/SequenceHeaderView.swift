import SwiftData
import SwiftUI

/// The sequence of the selected class or group, above its students. A sequence
/// picked by hand stays until this view is made again, for another class.
struct SequenceHeaderView: View {
    let owner: SequenceOwner

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    // A query, so that the header follows the sequences created and deleted.
    @Query private var allSequences: [TeachingSequence]
    @State private var pickedID: UUID?
    @State private var sheet: Sheet?
    @State private var deletion: Deletion?
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false

    init(owner: SequenceOwner) {
        self.owner = owner
    }

    private enum Sheet: Identifiable {
        case create
        case edit(TeachingSequence)

        var id: String {
            switch self {
            case .create: "create"
            case .edit(let sequence): "edit-\(sequence.id)"
            }
        }
    }

    /// The name is copied, as the model cannot be read once deleted.
    private struct Deletion {
        let sequence: TeachingSequence
        let name: String
    }

    private var sequences: [TeachingSequence] {
        allSequences.filter { $0.owner?.id == owner.id }.sortedByStart()
    }

    var body: some View {
        let listed = sequences
        let shown =
            listed.first { $0.id == pickedID } ?? listed.current(on: .now, calendar: .current)
        // With large text, the button goes under the texts.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            if let shown {
                summary(of: shown)
                    .frame(maxWidth: .infinity, alignment: .leading)
                menu(shown: shown, others: listed.filter { $0.id != shown.id })
            } else {
                Text("Aucune séquence")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("no-sequence")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    sheet = .create
                } label: {
                    Label("Nouvelle séquence", systemImage: "plus")
                        .frame(minHeight: 30)
                        // Never split over two lines beside "Aucune séquence".
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .accessibilityIdentifier("new-sequence")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .sheet(item: $sheet) { sheetContent($0) }
        .alert(
            "Supprimer la séquence et son suivi ?", isPresented: $isConfirmingDeletion,
            presenting: deletion
        ) { deletion in
            Button("Supprimer", role: .destructive) {
                attemptFromAlert($saveFailed) {
                    try SenseiStore(context: context).delete(deletion.sequence)
                }
            }
            Button("Annuler", role: .cancel) {}
        } message: { deletion in
            Text(deletion.name)
        }
        .storeErrorAlert(isPresented: $saveFailed)
    }

    private func summary(of sequence: TeachingSequence) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(sequence.activity)
                .font(.headline)
                .accessibilityIdentifier("sequence-activity")
            if !sequence.title.isEmpty && sequence.title != sequence.activity {
                Text(sequence.title)
                    .font(.subheadline)
                    .accessibilityIdentifier("sequence-title")
            }
            Text(dates(of: sequence))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("sequence-dates")
        }
    }

    /// "6 séances · du mar. 8 déc. au mar. 12 janv."
    private func dates(of sequence: TeachingSequence) -> String {
        let days = (sequence.sessions ?? []).map(\.date).sorted()
        guard let first = days.first, let last = days.last else { return "" }
        let span = days.count == 1 ? dayText(first) : "du \(dayText(first)) au \(dayText(last))"
        return "\(sessionCountText(days.count)) · \(span)"
    }

    private func menu(shown: TeachingSequence, others: [TeachingSequence]) -> some View {
        Menu {
            if !others.isEmpty {
                Section("Autres séquences") {
                    ForEach(others) { other in
                        Button("\(other.activity) · \(dayText(other.startDate))") { pickedID = other.id }
                    }
                }
            }
            Section {
                Button("Nouvelle séquence", systemImage: "plus") { sheet = .create }
                Button("Modifier la séquence", systemImage: "pencil") {
                    // Kept on screen, even if new dates make another one current.
                    pickedID = shown.id
                    sheet = .edit(shown)
                }
                Button("Supprimer la séquence", systemImage: "trash", role: .destructive) {
                    deletion = Deletion(sequence: shown, name: shown.activity)
                    isConfirmingDeletion = true
                }
            }
        } label: {
            Label("Séquence", systemImage: "chevron.down.circle")
                .frame(minHeight: 30)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .accessibilityIdentifier("sequence-menu")
    }

    @ViewBuilder
    private func sheetContent(_ sheet: Sheet) -> some View {
        switch sheet {
        case .create: SequenceEditorView(mode: .create(owner)) { pickedID = $0 }
        case .edit(let sequence): SequenceEditorView(mode: .edit(sequence))
        }
    }
}
