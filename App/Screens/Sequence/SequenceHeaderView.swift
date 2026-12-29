import SwiftData
import SwiftUI

/// The sequence shown for the selected class or group, above its students, with
/// the menu to pick, create, edit and delete one.
struct SequenceHeaderView: View {
    let owner: SequenceOwner
    /// From the earliest to the latest.
    let sequences: [TeachingSequence]
    let shown: TeachingSequence?
    /// Called with the sequence picked by hand.
    let pick: (UUID) -> Void
    let open: (RosterSheet) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var deletion: Deletion?
    @State private var isConfirmingDeletion = false
    @State private var saveFailed = false

    /// The name is copied, as the model cannot be read once deleted.
    private struct Deletion {
        let sequence: TeachingSequence
        let name: String
    }

    /// On a phone, two lines of text beside a small button: the students need the room.
    private var isLow: Bool {
        sizeClass == .compact && !typeSize.isAccessibilitySize
    }

    var body: some View {
        // With large text, the button goes under the texts.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            if let shown {
                summary(of: shown)
                    .frame(maxWidth: .infinity, alignment: .leading)
                menu(shown: shown, others: sequences.filter { $0.id != shown.id })
            } else {
                Text("Aucune séquence")
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityIdentifier("no-sequence")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button {
                    open(.newSequence(owner))
                } label: {
                    Label("Nouvelle séquence", systemImage: "plus")
                        .frame(minHeight: 30)
                        // Never split over two lines beside "Aucune séquence".
                        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
                }
                .buttonStyle(.bordered)
                .tint(Theme.link.text.color)
                .controlSize(.large)
                .accessibilityIdentifier("new-sequence")
            }
        }
        .padding(.horizontal)
        .padding(.vertical, isLow ? 3 : 8)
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
        // The title is beside the activity on a phone, else under it.
        let names =
            isLow
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
        return VStack(alignment: .leading, spacing: isLow ? 0 : 2) {
            names {
                Text(sequence.activity)
                    .font(.headline)
                    .layoutPriority(1)
                    .accessibilityIdentifier("sequence-activity")
                if !sequence.title.isEmpty && sequence.title != sequence.activity {
                    Text(sequence.title)
                        .font(.subheadline)
                        .accessibilityIdentifier("sequence-title")
                }
            }
            Text(dates(of: sequence))
                .font(isLow ? .footnote : .subheadline)
                .foregroundStyle(Theme.quietText.color)
                .minimumScaleFactor(isLow ? 0.8 : 1)
                .accessibilityIdentifier("sequence-dates")
        }
        .lineLimit(isLow ? 1 : nil)
    }

    /// "6 séances · du mar. 8 déc. au mar. 12 janv."
    private func dates(of sequence: TeachingSequence) -> String {
        let days = (sequence.sessions ?? []).map(\.date).sorted()
        guard let first = days.first, let last = days.last else { return "" }
        let span = days.count == 1 ? dayText(first) : "du \(dayText(first)) au \(dayText(last))"
        return "\(sessionCountText(days.count)) · \(span)"
    }

    @ViewBuilder
    private func menu(shown: TeachingSequence, others: [TeachingSequence]) -> some View {
        let label = Label("Séquence", systemImage: "chevron.down.circle")
        if isLow {
            Menu {
                actions(shown: shown, others: others)
            } label: {
                label
                    .labelStyle(.iconOnly)
                    .font(.title3)
                    .foregroundStyle(Theme.link.text.color)
                    .frame(width: 44, height: 44)
                    .background(Theme.link.tint.color, in: Circle())
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("sequence-menu")
        } else {
            Menu {
                actions(shown: shown, others: others)
            } label: {
                label.frame(minHeight: 30)
            }
            .buttonStyle(.bordered)
            .tint(Theme.link.text.color)
            .controlSize(.large)
            .accessibilityIdentifier("sequence-menu")
        }
    }

    @ViewBuilder
    private func actions(shown: TeachingSequence, others: [TeachingSequence]) -> some View {
        if !others.isEmpty {
            Section("Autres séquences") {
                ForEach(others) { other in
                    Button("\(other.activity) · \(dayText(other.startDate))") { pick(other.id) }
                }
            }
        }
        Section {
            Button("Nouvelle séquence", systemImage: "plus") { open(.newSequence(owner)) }
            Button("Modifier la séquence", systemImage: "pencil") {
                // Kept on screen, even if new dates make another one current.
                pick(shown.id)
                open(.editSequence(shown))
            }
            Button("Supprimer la séquence", systemImage: "trash", role: .destructive) {
                deletion = Deletion(sequence: shown, name: shown.activity)
                isConfirmingDeletion = true
            }
        }
    }
}
