import Foundation

/// What the home screen widgets show. The app writes it after each scan or cleanup; the widgets only read it.
/// It holds counts and sizes, never photos' names or places.
struct WidgetSnapshot: Codable, Equatable {
    struct PileStat: Codable, Equatable, Identifiable {
        var slug: String
        var title: String
        var icon: String
        var count: Int
        var bytes: Int64
        var id: String { slug }
    }

    var reclaimable: Int64
    var piles: [PileStat]
    var onThisDayCount: Int
    /// The day (yyyy-MM-dd) the On This Day count belongs to, so the widget can tell when it's out of date.
    var onThisDayDay: String
    var streak: Int
    var updated: Date

    static let appGroup = "group.com.srikarnarra.roomy"
    private static let key = "widgetSnapshot"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: appGroup) }

    /// A small picture from today's memories, written by the app for the On This Day widget.
    static var memoryImageURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appendingPathComponent("onthisday.jpg")
    }

    static func load() -> WidgetSnapshot? {
        guard let data = defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        Self.defaults?.set(data, forKey: Self.key)
    }

    static func today(_ date: Date = Date()) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    static func bytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }

    /// Shown in the widget gallery before Roomy has scanned.
    static let preview = WidgetSnapshot(
        reclaimable: 8_400_000_000,
        piles: [
            .init(slug: "similar", title: "Look-alikes", icon: "square.on.square", count: 214, bytes: 3_100_000_000),
            .init(slug: "videos", title: "Big videos", icon: "video", count: 12, bytes: 2_600_000_000),
            .init(slug: "screenshots", title: "Screenshots", icon: "iphone", count: 388, bytes: 900_000_000),
        ],
        onThisDayCount: 23, onThisDayDay: today(), streak: 4, updated: Date())
}

/// Addresses for the screens that widgets, Siri and Shortcuts can open, like roomy://pile/screenshots.
enum RoomyLink: Equatable {
    case home
    case onThisDay
    case selfies
    case pile(String)
    /// Opens the home screen and scans again, from the widgets' Scan button.
    case scan
    /// Opens the Sunday tidy, from its weekly reminder.
    case tidy

    init?(url: URL) {
        guard url.scheme == "roomy" else { return nil }
        switch url.host {
        case "home": self = .home
        case "onthisday": self = .onThisDay
        case "selfies": self = .selfies
        case "scan": self = .scan
        case "tidy": self = .tidy
        case "pile":
            let slug = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            guard !slug.isEmpty else { return nil }
            self = .pile(slug)
        default: return nil
        }
    }

    var url: URL {
        switch self {
        case .home: URL(string: "roomy://home")!
        case .onThisDay: URL(string: "roomy://onthisday")!
        case .selfies: URL(string: "roomy://selfies")!
        case .scan: URL(string: "roomy://scan")!
        case .tidy: URL(string: "roomy://tidy")!
        case .pile(let slug): URL(string: "roomy://pile/\(slug)")!
        }
    }
}
