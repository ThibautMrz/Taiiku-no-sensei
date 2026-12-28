import SwiftUI

/// All the sessions side by side, between the names and the totals. The names
/// and the totals stay when the sessions scroll, the dates stay when the
/// students scroll.
struct BoardGridView: View {
    let snapshot: BoardSnapshot
    let selectedIndex: Int
    let metrics: BoardMetrics
    let canEditStudents: Bool
    let actions: BoardActions

    @State private var scroll = BoardScroll()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Élève")
                    .padding(.leading)
                    .frame(width: metrics.nameWidth, alignment: .leading)
                BoardHeaderStrip(
                    sessions: snapshot.sessions, selectedIndex: selectedIndex, metrics: metrics,
                    scroll: scroll, select: actions.select)
                Text("Total")
                    .padding(.leading, 12)
                    .frame(width: metrics.totalWidth, alignment: .leading)
            }
            .font(.headline)
            .frame(height: metrics.headerHeight)
            Divider()
            ScrollView(.vertical) {
                HStack(alignment: .top, spacing: 0) {
                    names
                    sessions
                    totals
                }
            }
        }
    }

    private var names: some View {
        VStack(spacing: 0) {
            ForEach(snapshot.rows) { row in
                StudentNameCell(
                    row: row, cell: row.cells[selectedIndex], canEdit: canEditStudents, actions: actions
                )
                .equatable()
                .padding(.leading)
                .boardCell(width: metrics.nameWidth, height: metrics.rowHeight, alignment: .leading)
            }
        }
    }

    private var totals: some View {
        VStack(spacing: 0) {
            ForEach(snapshot.rows) { row in
                TotalsText(row: row)
                    .padding(.leading, 12)
                    .boardCell(width: metrics.totalWidth, height: metrics.rowHeight, alignment: .leading)
            }
        }
    }

    private var sessions: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                ZStack(alignment: .topLeading) {
                    // One invisible column per session, to scroll to it.
                    HStack(spacing: 0) {
                        ForEach(Array(snapshot.sessions.enumerated()), id: \.element.id) { index, session in
                            Color.clear
                                .frame(width: width(of: index))
                                .id(session.id)
                        }
                    }
                    .frame(height: metrics.rowHeight * CGFloat(snapshot.rows.count))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    VStack(spacing: 0) {
                        ForEach(snapshot.rows) { row in
                            BoardMarksRow(
                                row: row, sessions: snapshot.sessions, selectedIndex: selectedIndex,
                                metrics: metrics, actions: actions
                            )
                            .equatable()
                        }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { geometry in
                    geometry.frame(in: .scrollView(axis: .horizontal)).minX
                } action: { offset in
                    scroll.offset = offset
                }
            }
            .frame(width: metrics.sessionsWidth)
            .onAppear { proxy.scrollTo(selectedID, anchor: .center) }
            // Again once the first layout is done.
            .task { proxy.scrollTo(selectedID, anchor: .center) }
            .onChange(of: selectedID) { _, id in
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private var selectedID: UUID {
        snapshot.sessions[selectedIndex].id
    }

    private func width(of index: Int) -> CGFloat {
        index == selectedIndex ? metrics.selectedWidth : metrics.columnWidth
    }
}

/// How far the sessions are scrolled. Read by the dates only, so that nothing
/// else is drawn again while scrolling.
@MainActor @Observable final class BoardScroll {
    var offset: CGFloat = 0
}

/// The dates, which follow the sessions below them.
private struct BoardHeaderStrip: View {
    let sessions: [BoardSnapshot.Session]
    let selectedIndex: Int
    let metrics: BoardMetrics
    let scroll: BoardScroll
    let select: @MainActor (UUID) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                button(session, isSelected: index == selectedIndex)
                    // The part scrolled away is only hidden: it must not take taps.
                    .allowsHitTesting(isVisible(index))
            }
        }
        .offset(x: scroll.offset)
        .frame(width: metrics.sessionsWidth, alignment: .leading)
        .clipped()
    }

    private func width(of index: Int) -> CGFloat {
        index == selectedIndex ? metrics.selectedWidth : metrics.columnWidth
    }

    private func isVisible(_ index: Int) -> Bool {
        let center =
            metrics.columnX(index, selected: selectedIndex) + width(of: index) / 2 + scroll.offset
        return center > 0 && center < metrics.sessionsWidth
    }

    private func button(_ session: BoardSnapshot.Session, isSelected: Bool) -> some View {
        Button {
            select(session.id)
        } label: {
            VStack(spacing: 2) {
                Text(session.day)
                    .font(isSelected ? .title2.bold() : .title3.weight(.medium))
                if session.isLate {
                    Text("À valider")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.3), in: Capsule())
                }
            }
            .lineLimit(1)
            .foregroundStyle(Color.primary)
            .frame(
                width: isSelected ? metrics.selectedWidth : metrics.columnWidth,
                height: metrics.headerHeight
            )
            .background(isSelected ? Color.accentColor.opacity(0.18) : .clear)
            .overlay(alignment: .bottom) {
                if isSelected { Color.accentColor.frame(height: 3) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            "Séance du \(session.spokenDay)"
                + (session.isLate ? ", à valider" : session.isValidated ? ", validée" : ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("board-session-\(session.number)")
    }
}

/// The marks of one student. Drawn again only when one of its values changes.
private struct BoardMarksRow: View, Equatable {
    let row: BoardSnapshot.Row
    let sessions: [BoardSnapshot.Session]
    let selectedIndex: Int
    let metrics: BoardMetrics
    let actions: BoardActions

    nonisolated static func == (one: Self, other: Self) -> Bool {
        one.row == other.row && one.sessions == other.sessions
            && one.selectedIndex == other.selectedIndex && one.metrics == other.metrics
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                if index == selectedIndex {
                    MarkButtons(
                        name: row.name, cell: row.cells[index], studentID: row.id, sessionID: session.id,
                        actions: actions
                    )
                    .padding(.horizontal, 8)
                    .boardCell(width: metrics.selectedWidth, height: metrics.rowHeight)
                    .background(Color.accentColor.opacity(0.08))
                } else {
                    MarkCell(cell: row.cells[index], name: row.name, session: session)
                        .boardCell(width: metrics.columnWidth, height: metrics.rowHeight)
                }
            }
        }
    }
}

extension View {
    /// The same size and line below for each part of a row, so that the names,
    /// the marks and the totals stay in line.
    fileprivate func boardCell(
        width: CGFloat, height: CGFloat, alignment: Alignment = .center
    ) -> some View {
        frame(width: width, height: height, alignment: alignment)
            .overlay(alignment: .bottom) { Divider() }
    }
}
