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

    @Test func columnsStartWhereTheOneBeforeEnds() {
        let metrics = BoardMetrics(scale: 1, width: 1180, sessionCount: 30)

        #expect(metrics.columnX(0, selected: 1) == 0)
        #expect(metrics.columnX(1, selected: 1) == metrics.columnWidth)
        #expect(metrics.columnX(2, selected: 1) == metrics.columnWidth + metrics.selectedWidth)
        #expect(metrics.columnX(29, selected: 29) + metrics.selectedWidth == metrics.contentWidth)
    }
}
