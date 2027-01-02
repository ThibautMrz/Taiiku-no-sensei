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
    @State private var preview: TeachingSequence?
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
        Group {
            if let shown, sequences.count > 1 {
                cards(shown: shown)
            } else {
                singleHeader(layout)
            }
        }
        .sheet(item: $preview) { sequence in
            ClassLessonOverview(sequence: sequence) {
                preview = nil
                pick(sequence.id)
            }
        }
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

    private func singleHeader(_ layout: AnyLayout) -> some View {
        layout {
            if let shown {
                summary(of: shown)
                    .bannerText()
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .overlay { openLessons(shown, index: 0) }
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

    }

    /// Keep a window of three around the selected sequence. The existing
    /// menu still reaches every sequence, including those outside the window.
    private func cards(shown: TeachingSequence) -> some View {
        let index = sequences.firstIndex { $0.id == shown.id } ?? 0
        let first = min(max(0, index - 1), max(0, sequences.count - 3))
        let visible = sequences.dropFirst(first).prefix(3)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 6))
        return layout {
            ForEach(visible) { sequence in
                let selected = sequence.id == shown.id
                let position = sequences.firstIndex { $0.id == sequence.id } ?? 0
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 3) {
                        if selected {
                            Image(systemName: "checkmark.circle.fill").accessibilityHidden(true)
                        }
                        Text(sequence.activity)
                            .font(isLow ? .caption.bold() : .headline)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .accessibilityIdentifier(selected ? "sequence-activity" : "other-activity-\(position)")
                    }
                    if !sequence.title.isEmpty && sequence.title != sequence.activity {
                        Text(sequence.title)
                            .font(.caption)
                            .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                            .accessibilityIdentifier(selected ? "sequence-title" : "other-title-\(position)")
                    }
                    Text(span(sequence))
                        .font(.caption.monospacedDigit())
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(selected ? "sequence-dates" : "other-dates-\(position)")
                }
                .foregroundStyle(.white)
                .padding(6)
                .frame(maxWidth: .infinity, minHeight: isLow ? 54 : 80, alignment: .leading)
                .background {
                    SportBannerBackground(activity: sequence.activity, textEnd: nil)
                        .overlay(Color.black.opacity(0.58))
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: Theme.cardRadius)
                            .strokeBorder(Theme.link.text.color, lineWidth: 3)
                    }
                    openLessons(sequence, index: position)
                }
            }
            menu(shown: shown, others: sequences.filter { $0.id != shown.id })
                .fixedSize()
        }
        .padding(6)
    }

    private func span(_ sequence: TeachingSequence) -> String {
        let lessons = (sequence.sessions ?? []).filter { !$0.isGone }.inOrder()
        guard let first = lessons.first, let last = lessons.last else { return "Sans date" }
        let style = Date.FormatStyle(locale: Locale(identifier: "fr_FR"), calendar: Calendar(identifier: .gregorian))
            .day(.twoDigits).month(.twoDigits)
        let start = first.day.start(in: .current)
        let end = last.day.start(in: .current)
        let format = Calendar.current.isDate(start, equalTo: end, toGranularity: .year)
            ? style : style.year(.twoDigits)
        return start == end ? start.formatted(format) : "\(start.formatted(format)) – \(end.formatted(format))"
    }

    private func openLessons(_ sequence: TeachingSequence, index: Int) -> some View {
        Button {
            preview = sequence
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Déroulé des leçons, \(sequence.activity), \(sequence.title), \(dates(of: sequence))")
        .accessibilityAddTraits(sequence.id == shown?.id ? .isSelected : [])
        .accessibilityIdentifier("class-lessons-\(index)")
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
        let days = (sequence.sessions ?? []).filter { !$0.isGone }.map { $0.day.start(in: .current) }.sorted()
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
                // The scrim of the glass keeps it readable on any photo.
                label
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(minHeight: 48)
                    .senseiSurface(.control, radius: 24)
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
                let pages = erasedNotebookText([shown])
                deletion = Deletion(
                    sequence: shown, name: [shown.activity, pages].compactMap { $0 }.joined(separator: "\n"))
                isConfirmingDeletion = true
            }
        }
    }
}
