import SwiftUI

private extension UInt32 {
    var senseiColor: Color {
        Color(
            red: Double(self >> 16 & 0xFF) / 255,
            green: Double(self >> 8 & 0xFF) / 255,
            blue: Double(self & 0xFF) / 255)
    }
}

/// Static, unobtrusive canvas for navigation and overview screens. The data
/// layer always has its own solid surface, regardless of the backdrop.
struct SenseiBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let palette = colorScheme == .dark ? SenseiDesignPalette.dark : .light
        if reduceTransparency || contrast == .increased {
            palette.surface.senseiColor
        } else {
            LinearGradient(
                colors: [palette.backdropStart.senseiColor, palette.backdropEnd.senseiColor],
                startPoint: .topTrailing, endPoint: .bottomLeading)
        }
    }
}

/// Keep content in SwiftUI's native accessibility tree. The material and
/// borders are visual decoration, not additional accessible controls.
private struct SenseiSurfaceModifier: ViewModifier {
    let role: SenseiSurfaceRole
    let radius: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var palette: SenseiDesignPalette {
        colorScheme == .dark ? .dark : .light
    }

    private var treatment: SenseiSurfaceTreatment {
        let native: Bool
        if #available(iOS 26, *) { native = true } else { native = false }
        return .resolve(
            role: role, supportsNativeGlass: native,
            reduceTransparency: reduceTransparency, increaseContrast: contrast == .increased,
            reduceMotion: reduceMotion)
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        switch treatment {
        case .nativeGlass(let interactive):
            if #available(iOS 26, *) {
                let tinted = content.foregroundStyle(palette.text.senseiColor)
                    .background(palette.surface.senseiColor.opacity(palette.scrimOpacity), in: shape)
                if interactive {
                    tinted.glassEffect(.regular.interactive(), in: shape)
                } else {
                    tinted.glassEffect(.regular, in: shape)
                }
            } else {
                // Defensive fallback, even if the policy were ever changed.
                frosted(content, shape: shape)
            }
        case .frosted:
            frosted(content, shape: shape)
        case .opaque:
            content.foregroundStyle(palette.text.senseiColor)
                .background(palette.surface.senseiColor, in: shape)
                .overlay {
                    shape.strokeBorder(palette.outline.senseiColor,
                                       lineWidth: contrast == .increased ? 2 : 1)
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
        }
    }

    private func frosted(_ content: Content, shape: RoundedRectangle) -> some View {
        content.foregroundStyle(palette.text.senseiColor)
            .background(palette.surface.senseiColor.opacity(palette.scrimOpacity), in: shape)
            .background(.regularMaterial, in: shape)
            .overlay {
                shape.strokeBorder(palette.outline.senseiColor.opacity(0.55), lineWidth: 1)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// Apply after padding/size. Use .control for a floating control, .panel for
    /// a summary or inspector, .data for tables or dense student information.
    /// The caller supplies meaningful labels and keeps all text as native views.
    func senseiSurface(_ role: SenseiSurfaceRole, radius: CGFloat = 20) -> some View {
        modifier(SenseiSurfaceModifier(role: role, radius: radius))
    }
}

/// Group a small number of neighboring floating controls into a single native
/// container. On older OS versions the exact same content is returned unmodified.
struct SenseiGlassGroup<Content: View>: View {
    let spacing: CGFloat
    private let content: Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26, *), !reduceTransparency, contrast != .increased, !reduceMotion {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

/// The primary action uses an opaque blue background. The secondary action
/// belongs to the floating control layer. A real Button retains SwiftUI's
/// keyboard, VoiceOver and enabled semantics, and at least a 44pt target.
struct SenseiGlassButtonStyle: ButtonStyle {
    enum Kind: Equatable { case primary, secondary }
    let kind: Kind

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled

    init(kind: Kind = .secondary) { self.kind = kind }

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        let palette = colorScheme == .dark ? SenseiDesignPalette.dark : .light
        let radius: CGFloat = 20
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let label = configuration.label
            .font(.body.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(
                minWidth: CGFloat(SenseiDesignPalette.minimumTarget),
                minHeight: CGFloat(SenseiDesignPalette.minimumTarget))
            .contentShape(shape)

        if !isEnabled {
            label.foregroundStyle(palette.secondaryText.senseiColor)
                .background(palette.surface.senseiColor, in: shape)
                .overlay {
                    shape.strokeBorder(palette.outline.senseiColor, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .accessibilityHidden(true)
                        .allowsHitTesting(false)
                }
        } else if kind == .primary {
            label.foregroundStyle(palette.accentText.senseiColor)
                .background(
                    (configuration.isPressed ? palette.accentPressed : palette.accent).senseiColor,
                    in: shape)
        } else {
            label.senseiSurface(.control, radius: radius)
                .overlay {
                    if configuration.isPressed {
                        shape.strokeBorder(palette.accent.senseiColor, lineWidth: 2)
                            .accessibilityHidden(true)
                            .allowsHitTesting(false)
                    }
                }
        }
    }
}
