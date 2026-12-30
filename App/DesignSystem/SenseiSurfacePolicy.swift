import Foundation

/// Content is intentionally not glass. Floating navigation and small controls
/// are the only places where native Liquid Glass improves the hierarchy.
enum SenseiSurfaceRole: Sendable {
    case control, panel, data
}

enum SenseiSurfaceTreatment: Equatable, Sendable {
    case nativeGlass(interactive: Bool)
    case frosted
    case opaque

    var usesTranslucency: Bool { self != .opaque }

    static func resolve(
        role: SenseiSurfaceRole, supportsNativeGlass: Bool,
        reduceTransparency: Bool, increaseContrast: Bool, reduceMotion: Bool
    ) -> Self {
        if reduceTransparency || increaseContrast { return .opaque }
        switch role {
        case .control:
            return supportsNativeGlass ? .nativeGlass(interactive: !reduceMotion) : .frosted
        case .panel:
            return .frosted
        case .data:
            return .opaque
        }
    }
}

/// A fixed, opaque color system shared by the glass and opaque paths.
/// These values do not depend on the app's model or a screen.
struct SenseiDesignPalette: Equatable, Sendable {
    let backdropStart: UInt32
    let backdropEnd: UInt32
    let surface: UInt32
    let text: UInt32
    let secondaryText: UInt32
    let outline: UInt32
    let accent: UInt32
    let accentPressed: UInt32
    let accentText: UInt32

    /// A bounded scrim keeps native and fallback glass legible even over a
    /// light photo or a dark image, while the glass remains visible at its edges.
    let scrimOpacity: Double
    static let minimumTarget = 44.0

    static let light = Self(
        backdropStart: 0xDCE8F7, backdropEnd: 0xEEF4FC,
        surface: 0xF7FAFF, text: 0x10233D, secondaryText: 0x32445B,
        outline: 0x71849D, accent: 0x0A55C4, accentPressed: 0x08469F, accentText: 0xFFFFFF, scrimOpacity: 0.80)

    static let dark = Self(
        backdropStart: 0x101C30, backdropEnd: 0x1C2D45,
        surface: 0x131E30, text: 0xF7FAFF, secondaryText: 0xC1CDE1,
        outline: 0x98A9C0, accent: 0x0A55C4, accentPressed: 0x08469F, accentText: 0xFFFFFF, scrimOpacity: 0.94)
}
