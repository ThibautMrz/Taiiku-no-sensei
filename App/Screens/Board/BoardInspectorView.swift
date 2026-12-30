import SenseiCore
import SwiftUI

/// On the right of the board: the session, the student chosen by a tap, and the
/// validation, which is only here while the inspector is open.
struct BoardInspectorView<Validation: View>: View {
    let snapshot: BoardSnapshot
    let selectedIndex: Int
    /// Nil until a student is chosen.
    let row: BoardSnapshot.Row?
    let actions: BoardActions
    @ViewBuilder let validation: Validation

    private var session: BoardSnapshot.Session { snapshot.sessions[selectedIndex] }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    BoardCountersView(counts: snapshot.counts(at: selectedIndex))
                    if let row {
                        title("Modifier le suivi")
                        student(row)
                        states(row)
                        kit(row)
                        history(row)
                    } else {
                        Text("Touche une case, « Absent » ou « Oubli » pour choisir un élève.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.quietText.color)
                            .accessibilityIdentifier("inspector-empty")
                    }
                }
                .padding(Theme.margin)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            validation
                .padding(.horizontal, Theme.margin)
                .padding(.vertical, 8)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .overlay(alignment: .leading) {
            Color(uiColor: .separator).frame(width: 0.5).ignoresSafeArea()
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(session.spokenDay)
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("inspector-day")
            Spacer(minLength: 8)
            Text("\(session.number)/\(snapshot.sessions.count)")
                .font(.headline)
                .foregroundStyle(Theme.link.text.color)
                .accessibilityLabel("Séance \(session.number) sur \(snapshot.sessions.count)")
                .accessibilityIdentifier("inspector-place")
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(.headline)
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: The student

    /// A tap opens the card, as on the name in the board.
    private func student(_ row: BoardSnapshot.Row) -> some View {
        Button {
            actions.openCard(row.id)
        } label: {
            HStack(spacing: 12) {
                Text(initials(of: row.name))
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .foregroundStyle(Theme.exempt.text.color)
                    .frame(width: 40, height: 40)
                    .background(Theme.exempt.tint.color, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                        .multilineTextAlignment(.leading)
                    if let details = details(of: row) {
                        Text(details)
                            .font(.subheadline)
                            .foregroundStyle(Theme.quietText.color)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.quietText.color)
                    .accessibilityHidden(true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(card)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
        }
        .buttonStyle(.plain)
        .accessibilityLabel([row.name, details(of: row)].compactMap { $0 }.joined(separator: ", "))
        .accessibilityHint("Ouvrir la fiche")
        .accessibilityIdentifier("inspector-student")
    }

    /// "2de 4 · Non inscrit"
    private func details(of row: BoardSnapshot.Row) -> String? {
        let parts = [
            row.className, row.isArchived ? "Archivé" : nil,
            row.cells[selectedIndex].mark == nil ? "Non inscrit" : nil,
        ].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private func initials(of name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined()
    }

    // MARK: The mark

    /// The same three states as the long press on the board, written the same way.
    private func states(_ row: BoardSnapshot.Row) -> some View {
        HStack(spacing: 4) {
            state("Présent", .present, Theme.present, row: row, id: "state-present")
            state("Absent", .absent, Theme.absent, row: row, id: "state-absent")
            state("Dispensé", .exempt, Theme.exempt, row: row, id: "state-exempt")
        }
        .padding(4)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14))
    }

    private func state(
        _ title: String, _ status: AttendanceStatus, _ colors: Theme.Pair, row: BoardSnapshot.Row,
        id: String
    ) -> some View {
        let isOn = row.cells[selectedIndex].mark?.status == status
        let shape = RoundedRectangle(cornerRadius: 10)
        return Button {
            if !isOn { actions.setStatus(status, row.id, session.id) }
        } label: {
            Text(title)
                .font(.subheadline.weight(isOn ? .bold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isOn ? colors.text.color : Color.primary)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(isOn ? colors.tint.color : .clear, in: shape)
                .overlay {
                    if isOn { shape.strokeBorder(colors.text.color, lineWidth: 1.5) }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(row.name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func kit(_ row: BoardSnapshot.Row) -> some View {
        let cell = row.cells[selectedIndex]
        let (toggle, studentID, sessionID) = (actions.toggleKit, row.id, session.id)
        let isOn = Binding(
            get: { cell.forgotKit },
            set: { if $0 != cell.forgotKit { toggle(studentID, sessionID) } })
        return Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Oubli de matériel").font(.subheadline.weight(.semibold))
                if cell.isAbsent {
                    Text("Indisponible si absent")
                        .font(.footnote)
                        .foregroundStyle(Theme.quietText.color)
                }
            }
        }
        .tint(Theme.kitButton.color)
        .disabled(cell.isAbsent)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(minHeight: 60)
        .background(card)
        .accessibilityIdentifier("inspector-kit")
    }

    // MARK: The other sessions

    @ViewBuilder
    private func history(_ row: BoardSnapshot.Row) -> some View {
        let history = snapshot.history(of: row, except: selectedIndex)
        title("Historique")
        VStack(spacing: 0) {
            if history.isEmpty {
                Text("Rien de noté dans les autres séances.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.quietText.color)
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            ForEach(history) { past in
                if past.id != history.first?.id { Divider() }
                line(past)
            }
        }
        .padding(.horizontal, 12)
        .background(card)
    }

    private func line(_ past: BoardSnapshot.Past) -> some View {
        let colors = past.cell.colors
        return HStack(spacing: 8) {
            Text(past.session.spokenDay).font(.subheadline.weight(.semibold))
            if past.session.isCancelled { CancelledBadge().font(.caption) }
            Spacer(minLength: 0)
            Text(past.word)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle((colors?.text ?? Theme.quietText).color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background {
                    // As in the board: outlined while the session is not validated.
                    let shape = RoundedRectangle(cornerRadius: 7)
                    if let colors, past.cell.isValidated {
                        shape.fill(colors.tint.color)
                    } else if let colors {
                        shape.strokeBorder(
                            colors.text.color, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                    }
                }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(past.session.spokenDay), \(past.cell.words)")
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier("history-\(past.session.number)")
    }

    private var card: some View {
        RoundedRectangle(cornerRadius: Theme.cardRadius)
            .fill(Color(uiColor: .secondarySystemGroupedBackground))
    }
}
