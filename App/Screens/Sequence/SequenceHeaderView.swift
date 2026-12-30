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
    @Environment(\.verticalSizeClass) private var verticalSizeClass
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

    /// Room for the photo, on iPad only.
    private var bannerHeight: CGFloat? {
        let isWide = sizeClass == .regular && verticalSizeClass == .regular
        return shown != nil && isWide && !typeSize.isAccessibilitySize ? 80 : nil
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
                    .bannerText()
                    .frame(maxWidth: .infinity, alignment: .leading)
                menu(shown: shown, others: sequences.filter { $0.id != shown.id })
                    .bannerControl(isBesideText: !typeSize.isAccessibilitySize)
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
        .padding(.horizontal, 10)
        .padding(.vertical, isLow ? 1 : 6)
        .frame(minHeight: bannerHeight)
        .bannerBackground(shown?.activity, cornerRadius: Theme.cardRadius)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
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
        VStack(alignment: .leading, spacing: isLow ? 0 : 2) {
            if isLow {
                // The title is beside the activity when it fits, to leave the room to
                // the students. Else it is under it, to be read.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        activity(of: sequence).lineLimit(1)
                        title(of: sequence).lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        activity(of: sequence).lineLimit(1)
                        title(of: sequence)
                    }
                }
            } else {
                activity(of: sequence)
                title(of: sequence)
            }
            Text(dates(of: sequence))
                .font(isLow ? .footnote : .subheadline)
                .lineLimit(isLow ? 1 : nil)
                // Very large on a phone, smaller rather than cut.
                .minimumScaleFactor(isLow || typeSize.isAccessibilitySize ? 0.8 : 1)
                .accessibilityIdentifier("sequence-dates")
        }
    }

    private func activity(of sequence: TeachingSequence) -> some View {
        Text(sequence.activity)
            .font(.headline)
            .accessibilityIdentifier("sequence-activity")
    }

    @ViewBuilder
    private func title(of sequence: TeachingSequence) -> some View {
        if !sequence.title.isEmpty && sequence.title != sequence.activity {
            Text(sequence.title)
                .font(.subheadline)
                .accessibilityIdentifier("sequence-title")
        }
    }

    /// "6 séances · du mar. 8 déc. au mar. 12 janv."
    private func dates(of sequence: TeachingSequence) -> String {
        let days = (sequence.sessions ?? []).map { $0.day.start(in: .current) }.sorted()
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
                // Filled: it reads on any photo.
                label
                    .foregroundStyle(Theme.link.text.color)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(minHeight: 48)
                    .background(Theme.link.tint.color, in: Capsule())
                    .contentShape(Capsule())
            }
            .accessibilityIdentifier("sequence-menu")
        }
    }

    @ViewBuilder
    private func actions(shown: TeachingSequence, others: [TeachingSequence]) -> some View {
        if !others.isEmpty {
            Section("Autres séquences") {
                ForEach(others) { other in
                    Button("\(other.activity) · \(dayText(other.startDay.start(in: .current)))") { pick(other.id) }
                }
            }
        }
        Section {
            Button("Évaluer", systemImage: "chart.bar") {
                pick(shown.id)
                open(.assessment(shown))
            }
            Button("Documents", systemImage: "doc.on.doc") {
                pick(shown.id)
                open(.sequenceDocuments(shown))
            }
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
