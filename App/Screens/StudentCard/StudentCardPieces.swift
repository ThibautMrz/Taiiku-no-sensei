import SenseiCore
import SwiftUI

// What the card of a student and the editor of an exemption are made of.

/// The first letters of a name.
struct InitialsCircle: View {
    let name: String
    let colors: Theme.Pair

    var body: some View {
        Text(name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined())
            .font(.subheadline.weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(colors.text.color)
            .frame(width: 44, height: 44)
            .background(colors.tint.color, in: Circle())
            .accessibilityHidden(true)
    }
}

/// One word on the tint of its state.
struct StateChip: View {
    let word: String
    let colors: Theme.Pair

    var body: some View {
        Text(word)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(colors.text.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(colors.tint.color, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// Absences, forgotten kits and exempt sessions, side by side.
struct StudentTotalsTiles: View {
    let totals: AttendanceTotals
    /// The start of the identifiers: "year" or "sequence".
    let idPrefix: String

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // Very large, one under the other.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        layout {
            tile(totals.absences, "Absence", "Absences", Theme.absent, id: "absences")
            tile(totals.forgottenKits, "Oubli", "Oublis de matériel", Theme.forgottenKit, id: "kits")
            tile(totals.exemptions, "Dispense", "Séances dispensées", Theme.exempt, id: "exemptions")
        }
        // The same height for the three.
        .fixedSize(horizontal: false, vertical: true)
    }

    /// In French, none is singular. `words` are those read aloud.
    private func tile(
        _ count: Int, _ word: String, _ words: String, _ colors: Theme.Pair, id: String
    ) -> some View {
        VStack(spacing: 4) {
            Text("\(count)")
                .font(.title.weight(.bold))
                .foregroundStyle(colors.text.color)
            Text(count > 1 ? word + "s" : word)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.primary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 6)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(colors.tint.color, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
        .spoken("\(words) : \(count)", id: "\(idPrefix)-\(id)")
    }
}

/// A title and its lines on a card.
struct TitledCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CardBackground())
        }
    }
}

struct CardBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.cardRadius)
            .fill(Color(uiColor: .secondarySystemGroupedBackground))
    }
}

extension View {
    /// Read as one sentence by VoiceOver.
    func spoken(_ words: String, id: String) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityLabel(words)
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier(id)
    }
}
