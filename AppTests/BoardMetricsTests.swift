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

    // MARK: Beside the inspector or the sidebar

    private let sidebar: CGFloat = 290

    /// The board in what the sidebar and the inspector leave of a window.
    private func board(
        _ window: CGFloat, scale: CGFloat = 1, sidebar hasSidebar: Bool = false,
        inspector hasInspector: Bool = false, sessions: Int = 6
    ) -> BoardMetrics? {
        let width = window - (hasSidebar ? sidebar : 0)
        return .board(
            scale: scale, width: hasInspector ? width - BoardInspectorRoom.width(scale: scale) : width,
            sessionCount: sessions)
    }

    private func expectReadable(_ metrics: BoardMetrics, _ comment: Comment) {
        // The two buttons, the space between them and around them.
        #expect(metrics.selectedWidth >= 2 * 44 + 24, comment)
        #expect(metrics.rowHeight >= 44, comment)
        #expect(metrics.columnWidth >= 44, comment)
        // The selected session and one more at least.
        #expect(metrics.sessionsWidth >= metrics.selectedWidth + metrics.columnWidth, comment)
        #expect(
            abs(metrics.nameWidth + metrics.sessionsWidth + metrics.totalWidth - metrics.width) < 0.01,
            comment)
    }

    @Test(arguments: [1024.0, 1194, 1366], [1.0, 1.25])
    func theBoardFitsAloneOrBesideOneOfTheTwo(window: Double, scale: Double) throws {
        for sessions in [2, 6, 30] {
            for (hasSidebar, hasInspector) in [(false, false), (true, false), (false, true)] {
                let comment: Comment = "\(window) \(scale) \(sessions) \(hasSidebar) \(hasInspector)"
                let metrics = try #require(
                    board(
                        window, scale: scale, sidebar: hasSidebar, inspector: hasInspector,
                        sessions: sessions), comment)
                expectReadable(metrics, comment)
            }
        }
    }

    /// With the sidebar and the inspector at once, only a wide window has room.
    @Test func theInspectorGivesWayToTheSidebarWhenTheBoardNoLongerFits() {
        func fits(_ window: CGFloat, _ scale: CGFloat) -> Bool {
            BoardInspectorRoom.fits(beside: window - sidebar, scale: scale, sessionCount: 6)
        }

        #expect(!fits(1024, 1))
        #expect(fits(1194, 1))
        #expect(fits(1366, 1))
        #expect(!fits(1024, 1.25))
        #expect(!fits(1194, 1.25))
        #expect(fits(1366, 1.25))
        #expect(board(1366, sidebar: true, inspector: true)?.style == .tight)
    }

    @Test func theTightModeShowsAShortSequenceWithoutScrolling() throws {
        #expect(board(1194)?.style == .regular)
        let beside = try #require(board(1194, inspector: true))
        #expect(beside.style == .tight)
        #expect(beside.sessionsWidth == beside.contentWidth)
        // Room enough for the words of the two buttons.
        #expect(beside.showsWords)

        let small = try #require(board(1024, inspector: true))
        #expect(small.style == .tight)
        #expect(small.sessionsWidth == small.contentWidth)
        #expect(!small.showsWords)
        // A long sequence scrolls anyway: the large buttons stay when they fit.
        #expect(board(1366, inspector: true, sessions: 30)?.style == .regular)
    }

    @Test func aPhoneHasNoBoardOfTwoButtons() {
        #expect(board(390) == nil)
        #expect(board(440) == nil)
    }

    @Test func theInspectorIsOpenAtFirstOnAWideIPadInLandscape() {
        #expect(BoardInspectorRoom.isOpenAtFirst(in: CGSize(width: 1194, height: 834)))
        #expect(BoardInspectorRoom.isOpenAtFirst(in: CGSize(width: 1376, height: 1032)))
        #expect(!BoardInspectorRoom.isOpenAtFirst(in: CGSize(width: 1024, height: 768)))
        #expect(!BoardInspectorRoom.isOpenAtFirst(in: CGSize(width: 1032, height: 1376)))
        #expect(!BoardInspectorRoom.isOpenAtFirst(in: CGSize(width: 1210, height: 1300)))
    }

    // MARK: The full table

    @Test(arguments: [375.0, 390, 402, 440], [1.0, 1.25])
    func aPhoneShowsThreeSessionsAtLeast(width: Double, scale: Double) {
        for sessions in [1, 6, 30] {
            let metrics = BoardMetrics(scale: scale, width: width, sessionCount: sessions, style: .table)

            #expect(metrics.columnWidth >= 44)
            #expect(metrics.selectedWidth == metrics.columnWidth)
            // Whole columns: none is cut at the edge when the table opens.
            let shown = metrics.sessionsWidth / metrics.columnWidth
            #expect(shown > CGFloat(min(sessions, 3)) - 0.001)
            #expect(abs(shown - shown.rounded()) < 0.001)
            #expect(
                abs(metrics.nameWidth + metrics.sessionsWidth + metrics.totalWidth - width) < 0.01)
        }
    }

    @Test func theTableKeepsTheTotalsWhileTheyFit() {
        #expect(BoardMetrics(scale: 1, width: 390, sessionCount: 6, style: .table).showsTotals)
        #expect(!BoardMetrics(scale: 1.25, width: 390, sessionCount: 6, style: .table).showsTotals)
        #expect(BoardMetrics(scale: 1.25, width: 844, sessionCount: 6, style: .table).showsTotals)
    }

    @Test func aTapIsThatOfTheColumnUnderIt() {
        let metrics = BoardMetrics(scale: 1, width: 1180, sessionCount: 6)

        #expect(metrics.index(at: 0, selected: 1) == 0)
        #expect(metrics.index(at: metrics.columnWidth + 1, selected: 1) == 1)
        #expect(metrics.index(at: metrics.columnWidth + metrics.selectedWidth - 1, selected: 1) == 1)
        #expect(metrics.index(at: metrics.columnWidth + metrics.selectedWidth + 1, selected: 1) == 2)
        #expect(metrics.index(at: metrics.contentWidth - 1, selected: 1) == 5)
        #expect(metrics.index(at: metrics.contentWidth + 1, selected: 1) == nil)
        #expect(metrics.index(at: -1, selected: 1) == nil)
    }
}
