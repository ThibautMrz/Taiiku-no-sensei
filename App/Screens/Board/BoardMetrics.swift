import CoreGraphics

/// The sizes of the board when it shows all the sessions. The names and the
/// totals keep their width, the sessions share the rest, or scroll.
struct BoardMetrics: Equatable {
    enum Style {
        case regular
        /// Beside the inspector or the sidebar: narrower columns, and buttons with
        /// one letter when their words do not fit.
        case tight
        /// All the sessions alike, to read only, down to the width of a phone.
        case table
    }

    /// Follows the size of the text chosen on the device, 1 by default.
    let scale: CGFloat
    let width: CGFloat
    let sessionCount: Int
    var style = Style.regular

    /// The board with its two buttons in this width, or nil when there is no room.
    /// Tight when all the sessions then fit, or when nothing else does.
    static func board(scale: CGFloat, width: CGFloat, sessionCount: Int) -> BoardMetrics? {
        let regular = BoardMetrics(scale: scale, width: width, sessionCount: sessionCount)
        let tight = BoardMetrics(
            scale: scale, width: width, sessionCount: sessionCount, style: .tight)
        if regular.fits && regular.showsAllSessions { return regular }
        if tight.fits && tight.showsAllSessions { return tight }
        return regular.fits ? regular : tight.fits ? tight : nil
    }

    var nameWidth: CGFloat {
        switch style {
        case .regular: 230 * scale
        case .tight: 176 * scale
        case .table: 116 * scale
        }
    }

    var selectedWidth: CGFloat {
        switch style {
        case .regular: 210 * scale
        case .tight:
            // Wider as long as no other session has to give up its place.
            min(max(availableWidth - CGFloat(sessionCount - 1) * minColumnWidth, minSelectedWidth),
                wordsWidth)
        case .table: columnWidth
        }
    }

    var headerHeight: CGFloat { 58 * scale }
    var rowHeight: CGFloat { 56 * scale }

    private var minTotalWidth: CGFloat {
        switch style {
        case .regular: 160 * scale
        case .tight: 96 * scale
        case .table: 88 * scale
        }
    }

    private var minColumnWidth: CGFloat {
        switch style {
        case .regular: 78 * scale
        case .tight: 64 * scale
        // Small text or not, a finger has to find it.
        case .table: max(44, 56 * scale)
        }
    }

    /// Two buttons of 44 points, the space between them and around them.
    private var minSelectedWidth: CGFloat {
        style == .regular ? 210 * scale : max(112, 112 * scale)
    }

    /// Of the selected session in tight mode, with "Absent" and "Oubli" in full.
    private var wordsWidth: CGFloat { max(160, 160 * scale) }

    private var availableWidth: CGFloat {
        width - nameWidth - (showsTotals ? minTotalWidth : 0)
    }

    /// Whether there is room for the selected session and two others.
    var fits: Bool {
        availableWidth >= minSelectedWidth + 2 * minColumnWidth
    }

    /// Always, except in a table whose totals would hide the third session.
    var showsTotals: Bool {
        style != .table || width - nameWidth - minTotalWidth >= 3 * minColumnWidth
    }

    /// Whether the buttons say "Absent" and "Oubli", or "A" and "O".
    var showsWords: Bool {
        style == .regular || selectedWidth >= wordsWidth
    }

    private var showsAllSessions: Bool {
        contentWidth <= sessionsWidth
    }

    /// The width of a session that is not selected.
    var columnWidth: CGFloat {
        if style == .table {
            // As many whole columns as there is room for.
            let shown = min(CGFloat(max(sessionCount, 1)), (availableWidth / minColumnWidth).rounded(.down))
            return min(availableWidth / max(shown, 1), 120 * scale)
        }
        let others = CGFloat(max(sessionCount - 1, 1))
        return min(max((availableWidth - selectedWidth) / others, minColumnWidth), 120 * scale)
    }

    /// All the sessions side by side.
    var contentWidth: CGFloat {
        CGFloat(sessionCount - 1) * columnWidth + selectedWidth
    }

    /// The part of the sessions on screen.
    var sessionsWidth: CGFloat {
        max(0, min(contentWidth, availableWidth))
    }

    var totalWidth: CGFloat {
        max(0, width - nameWidth - sessionsWidth)
    }

    func width(of index: Int, selected: Int) -> CGFloat {
        index == selected ? selectedWidth : columnWidth
    }

    /// The session at this distance from the left edge of the first one.
    func index(at x: CGFloat, selected: Int) -> Int? {
        (0..<sessionCount).first { index in
            let left = columnX(index, selected: selected)
            return x >= left && x < left + width(of: index, selected: selected)
        }
    }

    /// The part of a session on screen, from its own left edge, or nil when it
    /// is scrolled away. `offset` is negative once the sessions are scrolled.
    func visiblePart(of index: Int, selected: Int, offset: CGFloat) -> Range<CGFloat>? {
        let left = columnX(index, selected: selected) + offset
        let start = max(0, -left)
        let end = min(width(of: index, selected: selected), sessionsWidth - left)
        return start < end ? start..<end : nil
    }

    /// The left edge of a session, from the first one.
    func columnX(_ index: Int, selected: Int) -> CGFloat {
        CGFloat(index) * columnWidth + (index > selected ? selectedWidth - columnWidth : 0)
    }
}

/// The place of the inspector, on the right of the board.
enum BoardInspectorRoom {
    /// Where the choice of the teacher is kept.
    static let key = "boardInspectorIsOpen"

    static func width(scale: CGFloat) -> CGFloat {
        min(max(300, 300 * scale), 375)
    }

    /// Whether the board still fits beside the inspector, in a screen of this width.
    static func fits(beside width: CGFloat, scale: CGFloat, sessionCount: Int) -> Bool {
        let rest = width - Self.width(scale: scale)
        return BoardMetrics.board(scale: scale, width: rest, sessionCount: sessionCount) != nil
    }

    /// Until the teacher opens or closes it: on a wide iPad in landscape.
    static func isOpenAtFirst(in window: CGSize) -> Bool {
        window.width > window.height && window.width >= 1100
    }
}
