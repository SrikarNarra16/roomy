import Observation
import RoomyCore

/// Holds a screen that a widget, Siri or a Shortcut asked to open, until the home screen shows it.
@MainActor
@Observable
final class LinkRouter {
    static let shared = LinkRouter()
    var pending: RoomyLink?
}

extension PileKind {
    /// The short name used in roomy:// links.
    var slug: String {
        switch self {
        case .similar: "similar"
        case .blurry: "blurry"
        case .screenshots: "screenshots"
        case .expiredScreenshots: "oldscreenshots"
        case .largeVideos: "videos"
        case .livePhotos: "livephotos"
        case .forwards: "forwards"
        }
    }

    init?(slug: String) {
        guard let kind = PileKind.allCases.first(where: { $0.slug == slug }) else { return nil }
        self = kind
    }
}
