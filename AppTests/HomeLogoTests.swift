import Testing
import UIKit

@testable import Sensei

@MainActor
struct HomeLogoTests {
    @Test func previewIsBoundedAndKeepsTheAspectRatio() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 512), format: format)
        let source = image.pngData { context in
            UIColor.blue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1024, height: 512))
        }
        let result = try LogoFile.thumbnail(source)
        let preview = try #require(UIImage(data: result))
        #expect(preview.size == CGSize(width: 512, height: 256))
    }

    @Test func badFileRefused() {
        #expect(throws: (any Error).self) { try LogoFile.thumbnail(Data([1, 2, 3])) }
    }
}
