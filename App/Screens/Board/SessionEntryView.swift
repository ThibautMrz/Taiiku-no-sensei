import SwiftUI

/// One session at a time, for a narrow screen or very large text. Each student
/// has the marks of the 4 sessions before, the totals and the two buttons.
struct SessionEntryView<Top: View>: View {
    let snapshot: BoardSnapshot
    let selectedIndex: Int
    let canEditStudents: Bool
    /// Brought on screen at first, when coming back from the full table.
    let firstStudentID: UUID?
    /// Called once that is done.
    let onShown: () -> Void
    let actions: BoardActions
    /// Above the session, and scrolls away with it.
    @ViewBuilder let top: Top

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scrollsBoardTop) private var scrollsBoardTop
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// The sessions whose marks are shown beside each student.
    private var previous: [BoardSnapshot.Session] {
        Array(snapshot.sessions[snapshot.previousIndices(before: selectedIndex)])
    }

    var body: some View {
        let previous = self.previous
        VStack(spacing: 0) {
            if !scrollsHeader { header }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        // It would leave no room for the students.
                        if scrollsHeader {
                            top
                            header
                        }
                        ForEach(snapshot.rows) { row in
                            SessionEntryRow(
                                row: row, previous: previous, session: snapshot.sessions[selectedIndex],
                                canEdit: canEditStudents, actions: actions
                            )
                            .equatable()
                            Divider().padding(.leading)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(
                    WholeRows(isOn: verticalSizeClass == .compact && !typeSize.isAccessibilitySize))
                .onAppear { show(firstStudentID, proxy) }
                // Again once the first layout is done.
                .task {
                    show(firstStudentID, proxy)
                    if firstStudentID != nil { onShown() }
                }
            }
        }
    }

    private func show(_ studentID: UUID?, _ proxy: ScrollViewProxy) {
        if let studentID { proxy.scrollTo(studentID, anchor: .center) }
    }

    private var scrollsHeader: Bool { typeSize.isAccessibilitySize || scrollsBoardTop }

    private var header: some View {
        // On a phone on its side, the counters are beside the session.
        let isOneLine = verticalSizeClass == .compact && !typeSize.isAccessibilitySize
        let layout = isOneLine ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 3))
        return VStack(spacing: 0) {
            layout {
                sessionPicker
                BoardCountersView(counts: snapshot.counts(at: selectedIndex), isCompact: true)
                    .padding(.horizontal)
                    .frame(maxWidth: isOneLine ? 420 : nil)
            }
            .padding(.bottom, 4)
            if !previous.isEmpty {
                Text("Séances précédentes : \(previous.map(\.day).joined(separator: " · "))")
                    .font(.footnote)
                    .foregroundStyle(Theme.quietText.color)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 4)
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
                .frame(width: 52, height: 44)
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
            VStack(spacing: 0) {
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
            .frame(maxWidth: .infinity, minHeight: 44)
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
            .foregroundStyle(Theme.quietText.color)
        if session.isLate { LateBadge() }
        if session.isCancelled { CancelledBadge() }
    }

    private func state(of session: BoardSnapshot.Session) -> String? {
        if session.isCancelled { return "annulée" }
        if session.isValidated { return "validée" }
        return session.isLate ? "à valider" : nil
    }
}

/// A scroll ends at the top of a student: on a phone on its side, only two are whole,
/// and one would be with the first cut in half.
private struct WholeRows: ScrollTargetBehavior {
    let isOn: Bool

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        // No limit: by default, a phone would go on by a few students only at each swipe.
        if isOn {
            ViewAlignedScrollTargetBehavior(limitBehavior: .never).updateTarget(&target, context: context)
        }
    }
}

/// One student. Drawn again only when one of its values changes. The place of the
/// totals is kept while there are none: they come with the validation, which must
/// not move the students below.
private struct SessionEntryRow: View, Equatable {
    let row: BoardSnapshot.Row
    /// The sessions before the selected one.
    let previous: [BoardSnapshot.Session]
    let session: BoardSnapshot.Session
    let canEdit: Bool
    let actions: BoardActions

    @Environment(\.dynamicTypeSize) private var typeSize
    /// That of a small mark.
    @ScaledMetric private var marksHeight: CGFloat = 26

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
                    ZStack(alignment: .leading) {
                        Text(" ").font(.body.weight(.semibold)).accessibilityHidden(true)
                        if !row.totals.isEmpty { TotalsText(row: row, lines: 1) }
                    }
                    buttons
                }
            } else if typeSize >= .xLarge {
                // The buttons no longer fit beside the marks.
                VStack(alignment: .leading, spacing: 4) {
                    name
                    marks
                    buttons
                }
            } else {
                HStack(spacing: 4) {
                    VStack(alignment: .leading, spacing: 1) {
                        StudentNameText(row: row, cell: cell, isTight: true, open: actions.openCard)
                        // To read only: the taps on them go to the name just above.
                        marks.allowsHitTesting(false)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if canEdit { StudentMenu(row: row, actions: actions) }
                    buttons.frame(width: 140)
                }
            }
        }
        .padding(.horizontal)
        .padding(.vertical, typeSize >= .xLarge ? 6 : 4)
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
            HStack(spacing: 3) {
                ForEach(previous) { session in
                    MarkCell(
                        cell: row.cells[session.number - 1], name: row.name, session: session,
                        isSmall: true)
                }
            }
        }
    }

    /// The sessions before, and the totals beside them.
    private var marks: some View {
        HStack(spacing: 6) {
            history.layoutPriority(1)
            if !row.totals.isEmpty {
                ShortTotalsText(row: row, isNarrow: previous.count > 2 && typeSize < .xLarge)
            }
        }
        .frame(minHeight: marksHeight, alignment: .leading)
    }

    private var buttons: some View {
        MarkButtons(
            name: row.name, cell: cell, studentID: row.id, sessionID: session.id, actions: actions)
    }
}
