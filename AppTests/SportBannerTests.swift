import SenseiCore
import Testing
import UIKit

@testable import Sensei

/// The photos of the catalogue, and where they go in a banner.
struct SportBannerTests {
    @MainActor
    @Test(arguments: SportBanner.allCases)
    func everyBannerHasItsPhoto(_ banner: SportBanner) throws {
        let photo = try #require(UIImage(named: banner.rawValue))
        #expect(abs(photo.size.width / photo.size.height - SportPhotoLayout.ratio) < 0.001)
    }

    /// Home on iPad and iPhone, both headers, and very large text.
    @Test(arguments: [
        CGSize(width: 828, height: 150), CGSize(width: 370, height: 108), CGSize(width: 1364, height: 80),
        CGSize(width: 390, height: 46), CGSize(width: 370, height: 300), CGSize(width: 700, height: 70),
    ])
    func thePhotoFillsTheHeightAndEndsBeforeTheButton(_ size: CGSize) {
        for controlWidth: CGFloat in [0, 60] {
            let layout = SportPhotoLayout(size: size, controlWidth: controlWidth, focus: 0.55)

            #expect(abs(layout.photo.width / layout.photo.height - SportPhotoLayout.ratio) < 0.001)
            #expect(abs(layout.offset.width + layout.photo.width - (size.width - controlWidth)) < 0.001)
            #expect(layout.offset.height <= 0)
            #expect(layout.offset.height + layout.photo.height >= size.height - 0.001)
            // Either it reaches the leading edge, or it fades before.
            #expect(layout.offset.width <= 0 || layout.fadesLeading)
            #expect(layout.fadesTrailing == (controlWidth > 0))
            // Over half of its height shows.
            #expect(size.height / layout.photo.height > 0.5)
        }
    }
}
