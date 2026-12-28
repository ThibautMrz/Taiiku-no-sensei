import CoreGraphics
import Testing

@testable import Sensei

struct BoardMetricsTests {
    @Test func wideIPadShowsAShortSequenceWithoutScrolling() {
        let metrics = BoardMetrics(scale: 1, width: 1376, sessionCount: 6)

        #expect(metrics.fits)
        #expect(metrics.sessionsWidth == metrics.contentWidth)
        #expect(metrics.nameWidth + metrics.sessionsWidth + metrics.totalWidth == 1376)
    }

    @Test func aLongSequenceScrolls() {
        let metrics = BoardMetrics(scale: 1, width: 1180, sessionCount: 30)

        #expect(metrics.fits)
        #expect(metrics.sessionsWidth < metrics.contentWidth)
        #expect(metrics.nameWidth + metrics.sessionsWidth + metrics.totalWidth == 1180)
    }

    @Test func aPhoneOrLargeTextHasNoRoom() {
        #expect(!BoardMetrics(scale: 1, width: 402, sessionCount: 6).fits)
        #expect(!BoardMetrics(scale: 1.4, width: 820, sessionCount: 6).fits)
    }

    /// Why the classes open without the sidebar, 280 points wide.
    @Test func theSidebarTakesTheRoomOfTheBoard() {
        let alone = BoardMetrics(scale: 1, width: 1194, sessionCount: 6)
        let beside = BoardMetrics(scale: 1, width: 1194 - 280, sessionCount: 6)

        #expect(alone.fits && alone.sessionsWidth == alone.contentWidth)
        // The dates have to be scrolled.
        #expect(beside.fits && beside.sessionsWidth < beside.contentWidth)
        // A smaller iPad, then larger text.
        #expect(!BoardMetrics(scale: 1, width: 1024 - 280, sessionCount: 6).fits)
        #expect(!BoardMetrics(scale: 1.25, width: 1194 - 280, sessionCount: 6).fits)
        #expect(BoardMetrics(scale: 1.25, width: 1194, sessionCount: 6).fits)
    }

    @Test func columnsStartWhereTheOneBeforeEnds() {
        let metrics = BoardMetrics(scale: 1, width: 1180, sessionCount: 30)

        #expect(metrics.columnX(0, selected: 1) == 0)
        #expect(metrics.columnX(1, selected: 1) == metrics.columnWidth)
        #expect(metrics.columnX(2, selected: 1) == metrics.columnWidth + metrics.selectedWidth)
        #expect(metrics.columnX(29, selected: 29) + metrics.selectedWidth == metrics.contentWidth)
    }

    @Test func aHeaderTakesTapsOnItsVisiblePartOnly() {
        // Columns of 78 points, on 790 points of screen.
        let metrics = BoardMetrics(scale: 1, width: 1180, sessionCount: 30)
        func part(_ index: Int, offset: CGFloat) -> Range<CGFloat>? {
            metrics.visiblePart(of: index, selected: 29, offset: offset)
        }

        #expect(part(0, offset: 0) == 0..<78)
        // Mostly hidden on the left, then entirely.
        #expect(part(0, offset: -60) == 60..<78)
        #expect(part(0, offset: -78) == nil)
        // The eleventh starts at 780.
        #expect(part(10, offset: 0) == 0..<10)
        #expect(part(11, offset: 0) == nil)
    }
}
