import SwiftUI
import UIKit

/// The colours, corners and margins shared by the screens. A colour never comes
/// alone: a letter, a word or a symbol always tells the same thing.
enum Theme {
    /// A text or symbol, and the background made for it.
    struct Pair: Sendable {
        let text: ThemeColor
        let tint: ThemeColor
    }

    static let present = Pair(
        text: ThemeColor(light: 0x0B6B42, dark: 0x7BE0AE), tint: ThemeColor(light: 0xDCF5E7, dark: 0x12382A))
    static let absent = Pair(
        text: ThemeColor(light: 0xA81B3B, dark: 0xFF9DB0), tint: ThemeColor(light: 0xFFE3E9, dark: 0x4A1A26))
    static let forgottenKit = Pair(
        text: ThemeColor(light: 0x8A4300, dark: 0xFFB866), tint: ThemeColor(light: 0xFFEFD9, dark: 0x44290C))
    static let exempt = Pair(
        text: ThemeColor(light: 0x5B2BC9, dark: 0xC4AEFF), tint: ThemeColor(light: 0xECE6FF, dark: 0x2E2259))
    /// What can be opened.
    static let link = Pair(
        text: ThemeColor(light: 0x0A55C4, dark: 0x8FBCFF), tint: ThemeColor(light: 0xE1ECFF, dark: 0x14305C))

    /// The secondary colour of the system is too light on white.
    static let quietText = ThemeColor(light: 0x565B66, dark: 0xAEB3BD)
    /// Under white letters.
    static let absentButton = ThemeColor(light: 0xB3203F, dark: 0xC22749)
    /// The main action of a screen, under white letters: the accent of the system
    /// is too light for them.
    static let filledButton = ThemeColor(light: 0x0A55C4, dark: 0x1F66DB)
    /// Under black letters.
    static let kitButton = ThemeColor(light: 0xFF9500, dark: 0xFF9F0A)

    /// Under white letters, from top to bottom. The banners are the same in dark mode.
    static let banner = [
        ThemeColor(light: 0x16233F, dark: 0x16233F), ThemeColor(light: 0x2F4C7D, dark: 0x2F4C7D),
    ]
    static let bannerFloor = [
        ThemeColor(light: 0x24406E, dark: 0x24406E), ThemeColor(light: 0x16233F, dark: 0x16233F),
    ]
    /// How much of the navy, the first of `banner`, covers a photo under white
    /// letters. They read even where the photo is white.
    static let bannerShade = 0.72

    static let margin: CGFloat = 16
    static let cardRadius: CGFloat = 16
    static let tileRadius: CGFloat = 18
}

extension View {
    /// The quiet canvas behind a page or a list. The data stays on its opaque cards.
    func pageBackdrop() -> some View {
        scrollContentBackground(.hidden).background { SenseiBackdrop().ignoresSafeArea() }
    }
}

/// A colour in light and in dark mode, as 0xRRGGBB.
struct ThemeColor: Equatable, Sendable {
    let light: UInt32
    let dark: UInt32

    var color: Color {
        // The system can ask from any thread: the closure belongs to none, and
        // holds only numbers.
        Color(uiColor: UIColor { [light, dark] traits in
            Self.uiColor(traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        func part(_ shift: UInt32) -> CGFloat { CGFloat(hex >> shift & 0xFF) / 255 }
        return UIColor(red: part(16), green: part(8), blue: part(0), alpha: 1)
    }
}
