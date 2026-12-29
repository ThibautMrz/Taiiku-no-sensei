import SwiftUI

/// One of the values of `ChoiceButtons`.
struct Choice<Value: Hashable> {
    let value: Value
    let title: String
    let id: String
}

/// A few values side by side, one of them chosen. The control of the system is
/// less than 44 points high and its text does not grow.
struct ChoiceButtons<Value: Hashable>: View {
    /// As the only thing of a section, whose round corners would cut the buttons.
    static var rowInsets: EdgeInsets { EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4) }

    let choices: [Choice<Value>]
    let selected: Value
    let choose: (Value) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    init(_ choices: [Choice<Value>], selected: Value, choose: @escaping (Value) -> Void) {
        self.choices = choices
        self.selected = selected
        self.choose = choose
    }

    var body: some View {
        // Very large, one under the other.
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 4))
        layout {
            ForEach(choices, id: \.value) { button($0) }
        }
        .padding(4)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14))
    }

    private func button(_ choice: Choice<Value>) -> some View {
        let isOn = choice.value == selected
        let shape = RoundedRectangle(cornerRadius: 10)
        return Button {
            choose(choice.value)
        } label: {
            Text(choice.title)
                .font(.body.weight(isOn ? .bold : .medium))
                .foregroundStyle(isOn ? Theme.link.text.color : Color.primary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? Theme.link.tint.color : .clear, in: shape)
                .overlay {
                    if isOn { shape.strokeBorder(Theme.link.text.color, lineWidth: 1.5) }
                }
                .contentShape(shape)
        }
        // Plain, so that a row of a list leaves each button its own taps.
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(choice.id)
    }
}
