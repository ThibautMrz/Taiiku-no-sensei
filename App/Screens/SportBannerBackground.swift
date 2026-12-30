import SenseiCore
import SwiftUI

/// The photo of an activity, or a drawing of a gym when it has none. Only a
/// decoration: the words above it say everything, so VoiceOver never meets it.
struct SportBannerBackground: View {
    let activity: String
    /// Where the words end, from the leading edge. A shade lies under them.
    var textEnd: CGFloat?
    /// The room of a button at the trailing edge: the photo stops before it.
    var controlWidth: CGFloat = 0

    /// How far the shade goes on past the words, to nothing.
    private let fade: CGFloat = 60

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                if let banner = sportBanner(for: activity) {
                    Theme.banner[0].color
                    SportPhoto(
                        banner: banner,
                        layout: SportPhotoLayout(
                            size: geometry.size, controlWidth: controlWidth, focus: banner.focus))
                } else {
                    GymDrawing()
                }
                if let textEnd { shade(to: textEnd) }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .topLeading)
            .clipped()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func shade(to end: CGFloat) -> some View {
        let color = Theme.banner[0].color
        return LinearGradient(
            stops: [
                .init(color: color.opacity(Theme.bannerShade), location: 0),
                .init(color: color.opacity(Theme.bannerShade), location: end / (end + fade)),
                .init(color: color.opacity(0), location: 1),
            ],
            startPoint: .leading, endPoint: .trailing
        )
        .frame(width: end + fade)
    }
}

/// Where the photo goes in a banner: against the trailing edge, where its subject
/// is, and never stretched. In a very wide and low banner it does not fill the
/// width, which would leave only a slice of the subject: it fades into the navy.
struct SportPhotoLayout: Equatable, Sendable {
    /// Of the photos, width to height.
    static let ratio: CGFloat = 3
    /// Of the photo, how much of its height may be cut away: 1.9 shows over half.
    private static let largestZoom: CGFloat = 1.9

    let photo: CGSize
    /// Of the leading top corner, from that of the banner.
    let offset: CGSize
    let fadesLeading: Bool
    let fadesTrailing: Bool

    /// `focus` is the part of what is cut that goes above, from 0 to 1.
    init(size: CGSize, controlWidth: CGFloat, focus: CGFloat) {
        let width = max(size.width - controlWidth, 0)
        let height = max(size.height, min(width / Self.ratio, size.height * Self.largestZoom))
        photo = CGSize(width: height * Self.ratio, height: height)
        offset = CGSize(width: width - photo.width, height: (size.height - height) * focus)
        fadesLeading = photo.width < width
        fadesTrailing = controlWidth > 0
    }
}

private struct SportPhoto: View {
    let banner: SportBanner
    let layout: SportPhotoLayout

    var body: some View {
        // From the catalogue, which keeps the decoded photo for the next drawing.
        Image(banner.rawValue)
            .resizable()
            .frame(width: layout.photo.width, height: layout.photo.height)
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: layout.fadesLeading ? .clear : .black, location: 0),
                        .init(color: .black, location: 0.4),
                        .init(color: .black, location: 0.88),
                        .init(color: layout.fadesTrailing ? .clear : .black, location: 1),
                    ],
                    startPoint: .leading, endPoint: .trailing)
            }
            .offset(layout.offset)
    }
}

extension SportBanner {
    /// The raised hand of the dancer is near the top of the photo.
    fileprivate var focus: CGFloat {
        self == .dance ? 0.36 : 0.55
    }
}

/// Without a photo: a wall, a floor and its lines, faint enough for white words
/// to read above them.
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

// MARK: Behind a view

/// The places of the words and of the button of a banner, told by themselves: the
/// shade then follows any length and any size of text.
private struct BannerPlaces {
    var text: Anchor<CGRect>?
    var control: Anchor<CGRect>?
}

private struct BannerPlacesKey: PreferenceKey {
    static var defaultValue: BannerPlaces { BannerPlaces() }

    static func reduce(value: inout BannerPlaces, nextValue: () -> BannerPlaces) {
        let next = nextValue()
        value.text = value.text ?? next.text
        value.control = value.control ?? next.control
    }
}

extension View {
    /// The banner of `activity` behind this view, with rounded corners. Nothing
    /// without an activity to show.
    func bannerBackground(_ activity: String?, cornerRadius: CGFloat) -> some View {
        backgroundPreferenceValue(BannerPlacesKey.self) { places in
            if let activity {
                GeometryReader { geometry in
                    SportBannerBackground(
                        activity: activity,
                        textEnd: places.text.map { max(geometry[$0].maxX, 0) },
                        controlWidth: places.control.map { max(geometry.size.width - geometry[$0].minX, 0) } ?? 0)
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            }
        }
    }

    /// The words of the banner behind: white, on a shade.
    func bannerText() -> some View {
        foregroundStyle(.white)
            .transformAnchorPreference(key: BannerPlacesKey.self, value: .bounds) { $0.text = $1 }
    }

    /// A button at the trailing edge of the banner behind.
    func bannerControl(isBesideText: Bool) -> some View {
        transformAnchorPreference(key: BannerPlacesKey.self, value: .bounds) {
            $0.control = isBesideText ? $1 : nil
        }
    }
}
