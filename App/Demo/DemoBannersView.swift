#if DEBUG
import SenseiCore
import SwiftUI

/// `-demo-banners` shows the banner of every activity at once, and the generic one.
struct DemoBannersView: View {
    private static let activities = [
        "Volley-ball", "Basket-ball", "Badminton", "Athlétisme", "Musculation", "Handball", "Danse", "Step",
        "Course d’orientation", "Escalade", "Natation", "Gymnastique", "Tennis de table", "Football", "Ultimate",
    ]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 8)], spacing: 4) {
                ForEach(Self.activities, id: \.self) { activity in
                    Text(activity)
                        .font(.headline)
                        .bannerText()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .frame(height: UIDevice.current.userInterfaceIdiom == .pad ? 108 : 46)
                        .bannerBackground(activity, cornerRadius: Theme.cardRadius)
                        .accessibilityIdentifier("banner-\(activity)")
                }
            }
            .padding(8)
        }
    }
}
#endif
