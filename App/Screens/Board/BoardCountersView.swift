import SenseiCore
import SwiftUI

/// How many students are present, absent and exempt in one session. The place of
/// "dont 1 oubli" is always kept, so that nothing moves below while marking: under
/// the number, or beside it in the one line above the list of a phone.
struct BoardCountersView: View {
    let counts: BoardSnapshot.Counts
    /// The number beside its word, above the list of a phone.
    var isCompact = false

    @Environment(\.dynamicTypeSize) private var typeSize
    /// Of the counters without a note, when all is in one line.
    @ScaledMetric private var absentWidth: CGFloat = 86
    @ScaledMetric private var exemptWidth: CGFloat = 104

    /// Larger, the note goes under the number.
    private var isOneLine: Bool { isCompact && typeSize < .xLarge }

    var body: some View {
        // Very large, one under the other.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            tile(
                counts.present, word(counts.present, "Présent"), Theme.present,
                note: presentKitsText(counts.forgottenKits) ?? "", id: "count-present")
            tile(counts.absent, word(counts.absent, "Absent"), Theme.absent, id: "count-absent")
                .frame(width: isOneLine ? absentWidth : nil)
            tile(counts.exempt, word(counts.exempt, "Dispensé"), Theme.exempt, id: "count-exempt")
                .frame(width: isOneLine ? exemptWidth : nil)
        }
        // The same height for the three.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// `note` is nil where there is never one.
    private func tile(
        _ count: Int, _ word: String, _ colors: Theme.Pair, note: String? = nil, id: String
    ) -> some View {
        ZStack {
            // Only for its height.
            if note != nil && !isOneLine { texts(count, word, colors, note: " ").hidden() }
            texts(count, word, colors, note: note ?? "")
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 4)
        .padding(.vertical, isCompact ? 4 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(colors.tint.color, in: RoundedRectangle(cornerRadius: isCompact ? 10 : 14))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            "\(count) \(word.lowercased())" + ((note ?? "").isEmpty ? "" : ", \(note ?? "")"))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier(id)
    }

    private func texts(_ count: Int, _ word: String, _ colors: Theme.Pair, note: String) -> some View {
        let layout =
            isCompact
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 4))
            : AnyLayout(VStackLayout(spacing: 2))
        let outer =
            isOneLine
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 4))
            : AnyLayout(VStackLayout(spacing: 0))
        return outer {
            layout {
                Text("\(count)")
                    .font((isCompact ? Font.headline : .title2).weight(.bold))
                    .foregroundStyle(colors.text.color)
                Text(word)
                    .font((isCompact ? Font.subheadline : .footnote).weight(.semibold))
                    .foregroundStyle(Color.primary)
            }
            if !note.isEmpty {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(colors.text.color)
            }
        }
    }

    /// In French, none is singular.
    private func word(_ count: Int, _ one: String) -> String {
        count > 1 ? one + "s" : one
    }
}
