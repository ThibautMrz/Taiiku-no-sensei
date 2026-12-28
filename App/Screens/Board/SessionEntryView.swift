import SwiftUI

/// One session at a time, for a narrow screen or very large text. Each student
/// has the marks of the 4 sessions before, the totals and the two buttons.
struct SessionEntryView: View {
    let snapshot: BoardSnapshot
    let selectedIndex: Int
    let canEditStudents: Bool
    let actions: BoardActions

    @Environment(\.dynamicTypeSize) private var typeSize

    /// The sessions whose marks are shown beside each student.
    private var previous: [BoardSnapshot.Session] {
        Array(snapshot.sessions[snapshot.previousIndices(before: selectedIndex)])
    }

    var body: some View {
        let previous = self.previous
        VStack(spacing: 0) {
            if !typeSize.isAccessibilitySize { header }
            ScrollView {
                VStack(spacing: 0) {
                    // Very large, it would leave no room for the students.
                    if typeSize.isAccessibilitySize { header }
                    ForEach(snapshot.rows) { row in
                        SessionEntryRow(
                            row: row, previous: previous, session: snapshot.sessions[selectedIndex],
                            canEdit: canEditStudents, actions: actions
                        )
                        .equatable()
                        Divider().padding(.leading)
                    }
                }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 0) {
            sessionPicker
            if !previous.isEmpty {
                Text("Séances précédentes : \(previous.map(\.day).joined(separator: " · "))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 6)
                    .padding(.horizontal)
                    .accessibilityHidden(true)
            }
            Divider()
        }
    }

    private var sessionPicker: some View {
        HStack(spacing: 0) {
            step(-1, label: "Séance précédente", image: "chevron.left", id: "previous-session")
            sessionMenu
                .frame(maxWidth: .infinity)
            step(1, label: "Séance suivante", image: "chevron.right", id: "next-session")
        }
        .padding(.horizontal, 8)
    }

    private func step(_ move: Int, label: String, image: String, id: String) -> some View {
        let target = selectedIndex + move
        let exists = snapshot.sessions.indices.contains(target)
        return Button {
            if exists { actions.select(snapshot.sessions[target].id) }
        } label: {
            Image(systemName: image)
                .font(.title3.weight(.semibold))
                .frame(width: 52, height: 52)
                .contentShape(Rectangle())
        }
        .disabled(!exists)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id)
    }

    private var sessionMenu: some View {
        let session = snapshot.sessions[selectedIndex]
        return Menu {
            ForEach(snapshot.sessions) { other in
                Button {
                    actions.select(other.id)
                } label: {
                    let title = "\(other.fullDay)\(state(of: other).map { " · \($0)" } ?? "")"
                    if other.id == session.id {
                        Label(title, systemImage: "checkmark")
                    } else {
                        Text(title)
                    }
                }
            }
        } label: {
            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Text(session.fullDay).font(.title3.weight(.semibold))
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold))
                }
                // One under the other when large text needs it.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { place(of: session) }
                    VStack(spacing: 2) { place(of: session) }
                }
                .font(.footnote)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(
            "Séance du \(session.spokenDay), \(session.number) sur \(snapshot.sessions.count)"
                + (state(of: session).map { ", \($0)" } ?? ""))
        .accessibilityHint("Choisir une autre séance")
        .accessibilityIdentifier("session-menu")
    }

    @ViewBuilder
    private func place(of session: BoardSnapshot.Session) -> some View {
        Text("Séance \(session.number) sur \(snapshot.sessions.count)")
            .foregroundStyle(Color.secondary)
        if session.isLate { LateBadge() }
    }

    private func state(of session: BoardSnapshot.Session) -> String? {
        if session.isValidated { return "validée" }
        return session.isLate ? "à valider" : nil
    }
}

/// One student. Drawn again only when one of its values changes.
private struct SessionEntryRow: View, Equatable {
    let row: BoardSnapshot.Row
    /// The sessions before the selected one.
    let previous: [BoardSnapshot.Session]
    let session: BoardSnapshot.Session
    let canEdit: Bool
    let actions: BoardActions

    @Environment(\.dynamicTypeSize) private var typeSize

    init(
        row: BoardSnapshot.Row, previous: [BoardSnapshot.Session], session: BoardSnapshot.Session,
        canEdit: Bool, actions: BoardActions
    ) {
        self.row = row
        self.previous = previous
        self.session = session
        self.canEdit = canEdit
        self.actions = actions
    }

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.row == other.row && one.previous == other.previous && one.session == other.session
            && one.canEdit == other.canEdit
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    name
                    history
                    total
                    buttons
                }
            } else if typeSize >= .xLarge {
                // The buttons no longer fit beside the marks.
                VStack(alignment: .leading, spacing: 4) {
                    name
                    HStack(spacing: 12) {
                        history
                        total
                    }
                    buttons
                }
            } else {
                HStack(spacing: 4) {
                    VStack(alignment: .leading, spacing: 3) {
                        StudentNameText(row: row, cell: cell, isTight: true, open: actions.openCard)
                        // To read only: the taps on them go to the name just above.
                        Group {
                            history
                            total
                        }
                        .allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if canEdit { StudentMenu(row: row, actions: actions) }
                    buttons.frame(width: 160)
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    private var cell: BoardSnapshot.Cell {
        // The number of a session is its place from 1.
        row.cells[session.number - 1]
    }

    private var name: some View {
        StudentNameCell(row: row, cell: cell, canEdit: canEdit, actions: actions)
            .equatable()
    }

    @ViewBuilder
    private var history: some View {
        if !previous.isEmpty {
            HStack(spacing: 4) {
                ForEach(previous) { session in
                    MarkCell(
                        cell: row.cells[session.number - 1], name: row.name, session: session,
                        isSmall: true)
                }
            }
        }
    }

    @ViewBuilder
    private var total: some View {
        if !row.totals.isEmpty { TotalsText(row: row) }
    }

    private var buttons: some View {
        MarkButtons(
            name: row.name, cell: cell, studentID: row.id, sessionID: session.id, actions: actions)
    }
}
