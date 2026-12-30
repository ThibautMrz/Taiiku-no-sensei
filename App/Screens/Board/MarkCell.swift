import SenseiCore
import SwiftUI

/// The mark of one student in one session, to read only. The letter tells
/// everything, the colour helps to find it. A mark of a session that is not
/// validated, or that is cancelled, is outlined.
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
        _minWidth = ScaledMetric(wrappedValue: isSmall ? 24 : 44)
        _minHeight = ScaledMetric(wrappedValue: isSmall ? 26 : 38)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 7)
        let colors = cell.colors
        // Two marks in one small cell: narrower, to leave its place to the totals.
        let isDouble = isSmall && cell.text.count > 1
        Text(isDouble ? cell.text.replacingOccurrences(of: " ", with: "") : cell.text)
            .font((isDouble ? Font.caption : isSmall ? .subheadline : .title3).weight(.bold))
            .foregroundStyle((colors?.text ?? Theme.quietText).color)
            .lineLimit(1)
            // In a narrow column, "D + O" gets smaller letters.
            .minimumScaleFactor(0.6)
            .fixedSize(horizontal: isSmall, vertical: true)
            .padding(.horizontal, isDouble ? 2 : 4)
            .frame(minWidth: minWidth, minHeight: minHeight)
            .background {
                if let colors, cell.isValidated {
                    shape.fill(colors.tint.color)
                } else if let colors {
                    shape.strokeBorder(colors.text.color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(name), \(session.spokenDay), \(cell.words)")
            .accessibilityAddTraits(.isStaticText)
            .accessibilityIdentifier("mark-\(name)-\(session.number)")
    }
}

extension BoardSnapshot.Cell {
    /// Nil for a student who was not in the session, and for a presence that is
    /// not validated: it has no letter either.
    var colors: Theme.Pair? {
        guard mark != nil else { return nil }
        if isAbsent { return Theme.absent }
        if isExempt { return Theme.exempt }
        if forgotKit { return Theme.forgottenKit }
        return isValidated ? Theme.present : nil
    }
}

/// The two buttons of a student in the selected session. A long press offers
/// the three states.
struct MarkButtons: View {
    let name: String
    let cell: BoardSnapshot.Cell
    let studentID: UUID
    let sessionID: UUID
    /// "Absent" and "Oubli", or "A" and "O" in a tight board.
    var showsWords = true
    let actions: BoardActions

    var body: some View {
        HStack(spacing: 8) {
            button("Absent", isOn: cell.isAbsent, fill: Theme.absentButton.color, onText: .white) {
                actions.toggleAbsence(studentID, sessionID)
            }
            .accessibilityIdentifier("absent-\(name)")
            button("Oubli", isOn: cell.forgotKit, fill: Theme.kitButton.color, onText: .black) {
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
            Text(showsWords ? title : String(title.prefix(1)))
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
            .background(Theme.kitButton.color, in: Capsule())
    }
}

/// In the header of a cancelled session.
struct CancelledBadge: View {
    var body: some View {
        Text("Annulée")
            .fontWeight(.semibold)
            .foregroundStyle(Theme.absent.text.color)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(Theme.absent.tint.color, in: Capsule())
    }
}

/// "2 abs. · 1 oubli" in one line beside the marks of a phone.
struct ShortTotalsText: View {
    let row: BoardSnapshot.Row
    /// "2 A · 1 O" when there are several parts and too many marks beside them. One
    /// part alone always keeps its word.
    let isNarrow: Bool

    var body: some View {
        let words = row.totals.replacingOccurrences(of: "dispense", with: "disp.")
        Text(isNarrow && words.contains(" · ") ? row.totalsLetters : words)
            .font(.caption.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .accessibilityLabel("\(row.name), total : \(row.totalsWords)")
            .accessibilityIdentifier("total-\(row.name)")
    }
}

/// "2 abs. · 1 oubli", cut between two parts only when it needs several lines.
struct TotalsText: View {
    let row: BoardSnapshot.Row
    /// In a small place, with "disp." for "dispense".
    var isSmall = false
    var lines = 2

    var body: some View {
        if !row.totals.isEmpty {
            Text(text)
                .font((isSmall ? Font.caption : .body).weight(.semibold))
                .lineLimit(lines)
                .minimumScaleFactor(isSmall ? 0.7 : 0.8)
                .accessibilityLabel("\(row.name), total : \(row.totalsWords)")
                .accessibilityIdentifier("total-\(row.name)")
        } else {
            Color.clear.accessibilityHidden(true)
        }
    }

    private var text: String {
        row.totals
            .replacingOccurrences(of: "dispense", with: isSmall ? "disp." : "dispense")
            .components(separatedBy: " · ")
            .map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }
            .joined(separator: " · ")
    }
}
