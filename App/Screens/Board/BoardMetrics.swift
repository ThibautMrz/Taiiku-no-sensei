import CoreGraphics

/// The sizes of the board when it shows all the sessions. The names and the
/// totals keep their width, the sessions share the rest, or scroll.
struct BoardMetrics: Equatable {
    /// Follows the size of the text chosen on the device, 1 by default.
    let scale: CGFloat
    let width: CGFloat
    let sessionCount: Int

    var nameWidth: CGFloat { 230 * scale }
    var selectedWidth: CGFloat { 210 * scale }
    var headerHeight: CGFloat { 58 * scale }
    var rowHeight: CGFloat { 56 * scale }

    private var minTotalWidth: CGFloat { 160 * scale }
    private var minColumnWidth: CGFloat { 78 * scale }
    private var availableWidth: CGFloat { width - nameWidth - minTotalWidth }

    /// Whether there is room for the selected session and two others.
    var fits: Bool {
        availableWidth >= selectedWidth + 2 * minColumnWidth
    }

    /// The width of a session that is not selected.
    var columnWidth: CGFloat {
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
