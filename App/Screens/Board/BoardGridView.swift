import SwiftUI

/// All the sessions side by side, between the names and the totals. The names
/// and the totals stay when the sessions scroll, the dates stay when the
/// students scroll. In the style `table` it is only read: a tap on a session
/// chooses it.
struct BoardGridView: View {
    let snapshot: BoardSnapshot
    let selectedIndex: Int
    let metrics: BoardMetrics
    let canEditStudents: Bool
    /// The student of the inspector, when it is open.
    let chosenStudentID: UUID?
    let actions: BoardActions

    @State private var scroll = BoardScroll()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Élève")
                    .padding(.leading, nameMargin)
                    .frame(width: metrics.nameWidth, alignment: .leading)
                BoardHeaderStrip(
                    sessions: snapshot.sessions, selectedIndex: selectedIndex, metrics: metrics,
                    scroll: scroll, select: actions.select)
                Text(metrics.showsTotals ? "Total" : "")
                    .padding(.leading, totalMargin)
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

    private var isTable: Bool { metrics.style == .table }
    private var nameMargin: CGFloat { isTable ? 12 : 16 }
    private var totalMargin: CGFloat { metrics.style == .regular ? 12 : 8 }

    private var names: some View {
        VStack(spacing: 0) {
            ForEach(snapshot.rows) { row in
                let isChosen = row.id == chosenStudentID
                StudentNameCell(
                    row: row, cell: row.cells[selectedIndex], canEdit: canEditStudents && !isTable,
                    isChosen: isChosen, isInTable: isTable, actions: actions
                )
                .equatable()
                .padding(.leading, nameMargin)
                .boardCell(width: metrics.nameWidth, height: metrics.rowHeight, alignment: .leading)
                .background(isChosen ? Theme.link.tint.color : .clear)
                .overlay(alignment: .leading) {
                    // With the bold name: never the colour alone.
                    if isChosen {
                        Image(systemName: "arrowtriangle.right.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.link.text.color)
                            .padding(.leading, 3)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                }
            }
        }
    }

    private var totals: some View {
        VStack(spacing: 0) {
            ForEach(snapshot.rows) { row in
                Group {
                    if metrics.showsTotals {
                        TotalsText(
                            row: row, isSmall: isTable,
                            // One for each part, in a narrow column.
                            lines: metrics.style == .tight ? 3 : 2)
                    } else {
                        Color.clear
                    }
                }
                .padding(.leading, totalMargin)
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
                                .frame(width: metrics.width(of: index, selected: selectedIndex))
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
            // Again once the first layout is done, and after each new width: the
            // inspector or the sidebar would otherwise cover the selected session.
            .task(id: metrics) { proxy.scrollTo(selectedID, anchor: .center) }
            .onChange(of: selectedID) { _, id in
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private var selectedID: UUID {
        snapshot.sessions[selectedIndex].id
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
                button(session, at: index)
            }
        }
        .offset(x: scroll.offset)
        .frame(width: metrics.sessionsWidth, alignment: .leading)
        .clipped()
    }

    private func button(_ session: BoardSnapshot.Session, at index: Int) -> some View {
        let isSelected = index == selectedIndex
        // The part scrolled away is only hidden: it must not take taps.
        let visible = metrics.visiblePart(of: index, selected: selectedIndex, offset: scroll.offset)
        let touchArea = CGRect(
            x: visible?.lowerBound ?? 0, y: 0,
            width: visible.map { $0.upperBound - $0.lowerBound } ?? 0, height: metrics.headerHeight)
        return Button {
            select(session.id)
        } label: {
            VStack(spacing: 2) {
                Text(session.day)
                    .font(isSelected ? .title2.bold() : .title3.weight(.medium))
                if session.isLate { LateBadge().font(.caption) }
                if session.isCancelled { CancelledBadge().font(.caption) }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(Color.primary)
            .padding(.horizontal, 2)
            .frame(
                width: metrics.width(of: index, selected: selectedIndex),
                height: metrics.headerHeight
            )
            .background(isSelected ? Color.accentColor.opacity(0.18) : .clear)
            .overlay(alignment: .bottom) {
                if isSelected { Color.accentColor.frame(height: 3) }
            }
            .contentShape(Path(touchArea))
        }
        .buttonStyle(.plain)
        .allowsHitTesting(visible != nil)
        .accessibilityLabel(
            "Séance du \(session.spokenDay)"
                + (session.isCancelled ? ", annulée" : session.isLate ? ", à valider" : session.isValidated ? ", validée" : ""))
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
                if index == selectedIndex && metrics.style != .table {
                    MarkButtons(
                        name: row.name, cell: row.cells[index], studentID: row.id, sessionID: session.id,
                        showsWords: metrics.showsWords, actions: actions
                    )
                    .padding(.horizontal, 8)
                    .boardCell(width: metrics.selectedWidth, height: metrics.rowHeight)
                    .background(Color.accentColor.opacity(0.08))
                } else {
                    MarkCell(cell: row.cells[index], name: row.name, session: session)
                        .accessibilityAction(named: "Choisir") { actions.choose(row.id, session.id) }
                        .padding(.horizontal, 2)
                        .boardCell(width: metrics.columnWidth, height: metrics.rowHeight)
                        .background(Color.accentColor.opacity(index == selectedIndex ? 0.08 : 0))
                }
            }
        }
        // One gesture for the row, not one for each of its cells: a sequence can have
        // 30 of them. The two buttons take their own taps.
        .contentShape(Rectangle())
        .onTapGesture { place in
            if let index = metrics.index(at: place.x, selected: selectedIndex) {
                actions.choose(row.id, sessions[index].id)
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
            // Not a divider, which is vertical inside a row.
            .overlay(alignment: .bottom) {
                Color(uiColor: .separator).frame(height: 0.5)
            }
    }
}
