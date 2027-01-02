import SwiftUI

/// The title of the home screen on the photo of an activity.
struct HomeBanner: View {
    let activity: String
    @AppStorage("home.logo") private var logo = ""

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        HStack(spacing: 16) {
            if !logo.isEmpty { HomeLogo() }
            heading
        }
        .bannerText()
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(minHeight: height)
        .bannerBackground(activity, cornerRadius: Theme.tileRadius)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("EPS Lycée")
                .font(.title.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("home-title")
            // On two lines, none starts with a dot.
            Text("Classes\u{00A0}• Suivi\u{00A0}• Sauvegarde")
                .font(.subheadline.weight(.medium))
        }
    }

    private var height: CGFloat {
        if typeSize.isAccessibilitySize || verticalSizeClass == .compact { return 0 }
        return horizontalSizeClass == .regular ? 150 : 108
    }
}
