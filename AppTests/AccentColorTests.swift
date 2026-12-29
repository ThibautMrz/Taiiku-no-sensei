import Testing
import UIKit

@testable import Sensei

/// The colour of the buttons and links that the system draws.
@MainActor
struct AccentColorTests {
    private func luminance(_ color: UIColor) -> Double {
        var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        color.getRed(&red, green: &green, blue: &blue, alpha: nil)
        func linear(_ part: CGFloat) -> Double {
            let part = Double(part)
            return part <= 0.04045 ? part / 12.92 : pow((part + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }

    @Test(arguments: [UIUserInterfaceStyle.light, .dark])
    func theAccentReadsOnCards(_ style: UIUserInterfaceStyle) throws {
        // In dark mode, a sheet is lighter than the screen below it.
        let traits = UITraitCollection {
            $0.userInterfaceStyle = style
            $0.userInterfaceLevel = .elevated
        }
        let accent = luminance(try #require(UIColor(named: "AccentColor")).resolvedColor(with: traits))
        for background in [UIColor.secondarySystemGroupedBackground, .systemGroupedBackground, .systemBackground]
        {
            let behind = luminance(background.resolvedColor(with: traits))
            #expect((max(accent, behind) + 0.05) / (min(accent, behind) + 0.05) >= 4.5)
        }
    }
}
