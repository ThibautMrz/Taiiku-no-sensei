import Foundation
import SwiftUI
import UIKit
import Testing

@testable import Sensei

struct DesignSystemTests {
    @Test func denseDataNeverUsesGlass() {
        for native in [true, false] {
            for transparency in [true, false] {
                for contrast in [true, false] {
                    for motion in [true, false] {
                        #expect(SenseiSurfaceTreatment.resolve(
                            role: .data, supportsNativeGlass: native,
                            reduceTransparency: transparency, increaseContrast: contrast,
                            reduceMotion: motion) == .opaque)
                    }
                }
            }
        }
    }

    @Test func accessibilityChoicesDisableTranslucency() {
        for role in [SenseiSurfaceRole.control, .panel, .data] {
            for native in [true, false] {
                for motion in [true, false] {
                    #expect(!SenseiSurfaceTreatment.resolve(
                        role: role, supportsNativeGlass: native,
                        reduceTransparency: true, increaseContrast: false,
                        reduceMotion: motion).usesTranslucency)
                    #expect(!SenseiSurfaceTreatment.resolve(
                        role: role, supportsNativeGlass: native,
                        reduceTransparency: false, increaseContrast: true,
                        reduceMotion: motion).usesTranslucency)
                }
            }
        }
    }

    @Test func glassNeverRequiresAnUnsupportedOSOrMotion() {
        #expect(SenseiSurfaceTreatment.resolve(
            role: .control, supportsNativeGlass: false, reduceTransparency: false,
            increaseContrast: false, reduceMotion: false) == .frosted)
        #expect(SenseiSurfaceTreatment.resolve(
            role: .control, supportsNativeGlass: true, reduceTransparency: false,
            increaseContrast: false, reduceMotion: false) == .nativeGlass(interactive: true))
        #expect(SenseiSurfaceTreatment.resolve(
            role: .control, supportsNativeGlass: true, reduceTransparency: false,
            increaseContrast: false, reduceMotion: true) == .nativeGlass(interactive: false))
        #expect(SenseiSurfaceTreatment.resolve(
            role: .panel, supportsNativeGlass: true, reduceTransparency: false,
            increaseContrast: false, reduceMotion: false) == .frosted)
        #expect(SenseiDesignPalette.minimumTarget >= 44)
    }

    @Test func textContrastRemainsReadableOnOpaqueAndGlassSurfaces() {
        for palette in [SenseiDesignPalette.light, .dark] {
            for text in [palette.text, palette.secondaryText] {
                #expect(contrast(text, palette.surface) >= 4.5)
                // Bound the glass scrim against the two extrema of any backdrop.
                for extreme: UInt32 in [0x000000, 0xFFFFFF] {
                    #expect(contrast(text, mixed(palette.surface, over: extreme, alpha: palette.scrimOpacity)) >= 4.5)
                    // Also bound linear-light compositing, which can differ from sRGB.
                    let background = palette.scrimOpacity * luminance(palette.surface)
                        + (1 - palette.scrimOpacity) * luminance(extreme)
                    #expect(ratio(luminance(text), background) >= 4.5)
                }
            }
            #expect(contrast(palette.accentText, palette.accent) >= 4.5)
            #expect(contrast(palette.accentText, palette.accentPressed) >= 4.5)
        }
    }

    @MainActor
    @Test func bothButtonStylesProvideAtLeastA44PointTarget() {
        for kind in [SenseiGlassButtonStyle.Kind.primary, .secondary] {
            let button = Button(action: {}) {
                Image(systemName: "circle.fill").font(.system(size: 2))
            }.buttonStyle(SenseiGlassButtonStyle(kind: kind))
            let host = UIHostingController(rootView: button)
            let actual = host.sizeThatFits(in: CGSize(width: 320, height: 320))
            #expect(actual.width >= 44)
            #expect(actual.height >= 44)
        }
    }

    private func mixed(_ color: UInt32, over background: UInt32, alpha: Double) -> UInt32 {
        var value: UInt32 = 0
        for shift: UInt32 in [16, 8, 0] {
            let a = Double(color >> shift & 0xFF)
            let b = Double(background >> shift & 0xFF)
            value |= UInt32((alpha * a + (1 - alpha) * b).rounded()) << shift
        }
        return value
    }

    private func luminance(_ color: UInt32) -> Double {
        func linear(_ shift: UInt32) -> Double {
            let v = Double(color >> shift & 0xFF) / 255
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        ratio(luminance(a), luminance(b))
    }

    private func ratio(_ l1: Double, _ l2: Double) -> Double {
        (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}
