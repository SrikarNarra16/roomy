import AppIntents
import Foundation

// Buttons on Roomy's widgets. Each one opens Roomy, which then scans or shows the pile. Nothing is ever
// deleted from a widget: deleting always needs the iPhone's own confirmation inside the app.
// This file is part of the app and the widget extension, because a widget button needs its intent in both.

struct ScanNowIntent: AppIntent {
    static var title: LocalizedStringResource = "Scan my photos"
    static var description = IntentDescription("Opens Roomy and scans your library for room to free.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.post(.scan)
        return .result()
    }
}

/// Opens one pile from a widget row. The Shortcuts app has its own pile action, so this one stays hidden there.
struct OpenWidgetPileIntent: AppIntent {
    static var title: LocalizedStringResource = "Open a pile"
    static var openAppWhenRun = true
    static var isDiscoverable = false

    @Parameter(title: "Pile")
    var slug: String

    init() {}
    init(slug: String) { self.slug = slug }

    @MainActor
    func perform() async throws -> some IntentResult {
        IntentInbox.post(.pile(slug))
        return .result()
    }
}

/// Passes a widget button's request to the app's router. The intents run inside Roomy, where the app has
/// connected its router here. If one ever runs before that, the request waits in the shared app group
/// until Roomy comes to the front.
@MainActor
enum IntentInbox {
    private static var deliver: ((RoomyLink) -> Void)?
    private static let key = "pendingLink"

    static func post(_ link: RoomyLink) {
        if let deliver {
            deliver(link)
        } else {
            UserDefaults(suiteName: WidgetSnapshot.appGroup)?.set(link.url.absoluteString, forKey: key)
        }
    }

    /// Called by the app at launch.
    static func connect(_ handler: @escaping (RoomyLink) -> Void) {
        deliver = handler
        collect()
    }

    /// Hands over a request that was left waiting. Called when Roomy comes to the front.
    static func collect() {
        guard let deliver, let defaults = UserDefaults(suiteName: WidgetSnapshot.appGroup),
              let string = defaults.string(forKey: key) else { return }
        defaults.removeObject(forKey: key)
        if let url = URL(string: string), let link = RoomyLink(url: url) { deliver(link) }
    }
}
