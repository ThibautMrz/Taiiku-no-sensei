import SenseiCore
import SwiftUI

/// The mark of one student in one session, to read only. The letter tells
/// everything, the colour helps to find it. A mark of a session that is not
/// validated is outlined and lighter.
struct MarkCell: View {
    let cell: BoardSnapshot.Cell
    let name: String
    let session: BoardSnapshot.Session
    let isSmall: Bool

    @ScaledMetric private var minWidth: CGFloat
    @ScaledMetric private var minHeight: CGFloat

    init(
        cell: BoardSnapshot.Cell, name: String, session: BoardSnapshot.Session, isSmall: Bool = false
    ) {
        self.cell = cell
        self.name = name
        self.session = session
        self.isSmall = isSmall
        _minWidth = ScaledMetric(wrappedValue: isSmall ? 28 : 44)
        _minHeight = ScaledMetric(wrappedValue: isSmall ? 26 : 38)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        Text(cell.text)
            .font(isSmall ? .subheadline.weight(.bold) : .title3.weight(.bold))
            .foregroundStyle(isStrong ? Color.primary : Color.secondary)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, isSmall ? 4 : 8)
            .frame(minWidth: minWidth, minHeight: minHeight)
            .background {
                if let color, cell.isValidated {
                    shape.fill(color.opacity(0.3))
                } else if let color {
                    shape.strokeBorder(color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(name), \(session.spokenDay), \(cell.words)")
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("mark-\(name)-\(session.number)")
    }

    private var isStrong: Bool {
        color != nil && cell.isValidated
    }

    /// Nil for a presence and for a student who was not in the session.
    private var color: Color? {
        if cell.isAbsent { return .red }
        if cell.isExempt { return .indigo }
        return cell.forgotKit ? .orange : nil
    }
}

/// The two buttons of a student in the selected session. A long press offers
/// the three states.
struct MarkButtons: View {
    let name: String
    let cell: BoardSnapshot.Cell
    let studentID: UUID
    let sessionID: UUID
    let actions: BoardActions

    // Dark enough for white letters.
    private let absentColor = Color(red: 0.76, green: 0.09, blue: 0.13)

    var body: some View {
        HStack(spacing: 8) {
            button("Absent", isOn: cell.isAbsent, fill: absentColor, onText: .white) {
                actions.toggleAbsence(studentID, sessionID)
            }
            .accessibilityIdentifier("absent-\(name)")
            button("Oubli", isOn: cell.forgotKit, fill: .orange, onText: .black) {
                actions.toggleKit(studentID, sessionID)
            }
            .disabled(cell.isAbsent)
            .opacity(cell.isAbsent ? 0.35 : 1)
            .accessibilityIdentifier("kit-\(name)")
        }
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 10))
        .contextMenu {
            status("Présent", .present)
            status("Absent", .absent)
            status("Dispensé", .exempt)
        }
    }

    private func button(
        _ title: String, isOn: Bool, fill: Color, onText: Color, action: @escaping () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        return Button(action: action) {
            Text(title)
                .font(.body.weight(isOn ? .bold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(isOn ? onText : Color.primary)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? fill : Color(uiColor: .tertiarySystemFill), in: shape)
                .contentShape(shape)
        }
        .buttonStyle(MarkButtonStyle())
        .accessibilityLabel("\(title), \(name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func status(_ title: String, _ status: AttendanceStatus) -> some View {
        Button {
            actions.setStatus(status, studentID, sessionID)
        } label: {
            if cell.mark?.status == status {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }
}

/// Shows the new state at once: the standard styles fade to it, which is slow
/// when marking one student after the other.
private struct MarkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .transaction { $0.animation = nil }
    }
}

/// In the header of a past session that is not validated.
struct LateBadge: View {
    var body: some View {
        Text("À valider")
            .fontWeight(.semibold)
            .foregroundStyle(.black)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(.orange, in: Capsule())
    }
}

/// "2 abs. · 1 oubli", cut between two parts only when it needs two lines.
struct TotalsText: View {
    let row: BoardSnapshot.Row

    var body: some View {
        if !row.totals.isEmpty {
            Text(text)
                .font(.body.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .accessibilityLabel("\(row.name), total : \(row.totalsWords)")
                .accessibilityIdentifier("total-\(row.name)")
        } else {
            Color.clear.accessibilityHidden(true)
        }
    }

    private var text: String {
        row.totals.components(separatedBy: " · ")
            .map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }
            .joined(separator: " · ")
    }
}
