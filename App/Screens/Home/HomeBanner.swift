import SwiftUI

/// The title of the home screen on a drawing of a gym: a wall, a floor with its
/// lines, and a ball. Nothing comes from a photo.
struct HomeBanner: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("EPS Lycée")
                    .font(.title.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("home-title")
                // On two lines, none starts with a dot.
                Text("Classes\u{00A0}• Suivi\u{00A0}• Sauvegarde")
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Beside the words and never under them. Very large, they need the room.
            if !typeSize.isAccessibilitySize { ball }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(minHeight: height)
        .background { GymDrawing().accessibilityHidden(true) }
        .clipShape(RoundedRectangle(cornerRadius: Theme.tileRadius))
    }

    private var height: CGFloat {
        if typeSize.isAccessibilitySize || verticalSizeClass == .compact { return 0 }
        return horizontalSizeClass == .regular ? 150 : 108
    }

    private var ball: some View {
        Image(systemName: "volleyball.fill")
            .resizable()
            .scaledToFit()
            .foregroundStyle(Color.yellow)
            .background(Theme.banner[0].color, in: Circle())
            .frame(width: 60, height: 60)
            .shadow(color: .black.opacity(0.4), radius: 6, y: 6)
            .accessibilityHidden(true)
    }
}

/// The lines are faint enough for white words to read above them.
private struct GymDrawing: View {
    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let horizon = size.height * 0.6
            ZStack(alignment: .top) {
                LinearGradient(
                    colors: Theme.banner.map(\.color), startPoint: .top, endPoint: .bottom)
                LinearGradient(
                    colors: Theme.bannerFloor.map(\.color), startPoint: .top, endPoint: .bottom
                )
                .frame(height: size.height - horizon)
                .offset(y: horizon)
                lines(size, horizon: horizon)
                    .stroke(Color.white.opacity(0.16), lineWidth: 2)
            }
        }
    }

    /// The lines of the court go away towards the wall.
    private func lines(_ size: CGSize, horizon: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: 0, y: horizon))
            path.addLine(to: CGPoint(x: size.width, y: horizon))
            for (far, near) in [(0.3, 0.05), (0.5, 0.5), (0.7, 0.95)] {
                path.move(to: CGPoint(x: size.width * far, y: horizon))
                path.addLine(to: CGPoint(x: size.width * near, y: size.height))
            }
        }
    }
}
