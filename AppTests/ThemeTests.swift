import Foundation
import Testing

@testable import Sensei

/// Every text of the theme reads at 4.5 to 1 at least, light and dark.
struct ThemeTests {
    private let minimum = 4.5
    /// Of the system, light then dark: the board, a card, the grouped page.
    private let backgrounds = [
        ThemeColor(light: 0xFFFFFF, dark: 0x000000), ThemeColor(light: 0xFFFFFF, dark: 0x1C1C1E),
        ThemeColor(light: 0xF2F2F7, dark: 0x000000),
        // The same page and card, lighter in a dark sheet.
        ThemeColor(light: 0xF2F2F7, dark: 0x1C1C1E), ThemeColor(light: 0xFFFFFF, dark: 0x2C2C2E),
    ]

    private func luminance(_ hex: UInt32) -> Double {
        func linear(_ shift: UInt32) -> Double {
            let value = Double(hex >> shift & 0xFF) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }

    private func contrast(_ one: UInt32, _ other: UInt32) -> Double {
        let (a, b) = (luminance(one), luminance(other))
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// The lower of the two appearances.
    private func contrast(_ one: ThemeColor, _ other: ThemeColor) -> Double {
        min(contrast(one.light, other.light), contrast(one.dark, other.dark))
    }

    @Test func theRatioIsThatOfTheStandard() {
        #expect(abs(contrast(0x000000, 0xFFFFFF) - 21) < 0.001)
        #expect(abs(contrast(0x777777, 0xFFFFFF) - 4.48) < 0.01)
    }

    @Test func statesReadOnTheirTintAndOnTheScreen() {
        for state in [Theme.present, Theme.absent, Theme.forgottenKit, Theme.exempt, Theme.link] {
            for background in [state.tint] + backgrounds {
                #expect(contrast(state.text, background) >= minimum)
            }
        }
    }

    @Test func quietTextReadsEverywhere() {
        for background in backgrounds {
            #expect(contrast(Theme.quietText, background) >= minimum)
        }
    }

    /// The unselected tabs and "Séquence", on what the system
    /// makes of their tint, as captured, and on its grey.
    @Test(arguments: [ThemeColor(light: 0xD3E0F4, dark: 0x242F40), ThemeColor(light: 0xE9E9EB, dark: 0x3A3A3C)])
    func linksReadOnAButtonOfTheSystem(_ background: ThemeColor) {
        #expect(contrast(Theme.link.text, background) >= minimum)
    }

    @Test func buttonsAndBannerRead() {
        let white = ThemeColor(light: 0xFFFFFF, dark: 0xFFFFFF)
        let black = ThemeColor(light: 0x000000, dark: 0x000000)

        #expect(contrast(white, Theme.absentButton) >= minimum)
        #expect(contrast(white, Theme.filledButton) >= minimum)
        #expect(contrast(black, Theme.kitButton) >= minimum)
        for color in Theme.banner + Theme.bannerFloor {
            #expect(contrast(white, color) >= minimum)
        }
    }

    /// A white photo is the worst there can be, whatever the crop and the text size.
    @Test func whiteReadsOnAnyPhotoUnderTheShade() {
        let navy = Theme.banner[0]
        #expect(navy.light == navy.dark)
        var mixed: UInt32 = 0
        for shift: UInt32 in [16, 8, 0] {
            let part = Double(navy.light >> shift & 0xFF) * Theme.bannerShade + 255 * (1 - Theme.bannerShade)
            mixed |= UInt32(part.rounded()) << shift
        }
        #expect(contrast(0xFFFFFF, mixed) >= minimum)
    }

    @Test func everyColourHasItsDarkVersion() {
        for state in [Theme.present, Theme.absent, Theme.forgottenKit, Theme.exempt, Theme.link] {
            #expect(state.text.light != state.text.dark)
            #expect(state.tint.light != state.tint.dark)
        }
    }
}
