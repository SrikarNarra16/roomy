import Foundation

/// The Sunday tidy: a short pile of the past week's screenshots and look-alike extras, so a few minutes each
/// weekend keep the library from building up. Mirrors WeeklyTidy.kt.
///
/// Look-alike extras come first (Roomy already keeps the best shot of each set), then screenshots, newest first,
/// at most `maxItems` in all. An item in both lists counts once, as a look-alike. Protected items never show.
public enum WeeklyTidy {
    public static let days = 7
    public static let maxItems = 60
    private static let day: Int64 = 86_400

    public struct Picks: Sendable, Equatable {
        public var lookAlikes: [String]
        public var screenshots: [String]
        public init(lookAlikes: [String] = [], screenshots: [String] = []) {
            self.lookAlikes = lookAlikes; self.screenshots = screenshots
        }
        public var all: [String] { lookAlikes + screenshots }
        public var isEmpty: Bool { lookAlikes.isEmpty && screenshots.isEmpty }
    }

    public static func pick(screenshots: [String], lookAlikes: [String], items: [String: MediaItem], now: Int64) -> Picks {
        let since = now - Int64(days) * day
        func recent(_ ids: [String]) -> [String] {
            var seen = Set<String>()
            return ids.filter { seen.insert($0).inserted }
                .compactMap { items[$0] }
                .filter { $0.createdAt > since && $0.createdAt <= now && !$0.isProtected }
                .sorted { $0.createdAt != $1.createdAt ? $0.createdAt > $1.createdAt : $0.id < $1.id }
                .map(\.id)
        }
        let alike = Array(recent(lookAlikes).prefix(maxItems))
        let taken = Set(alike)
        let shots = Array(recent(screenshots).filter { !taken.contains($0) }.prefix(maxItems - alike.count))
        return Picks(lookAlikes: alike, screenshots: shots)
    }

    /// Whether home shows the tidy on this weekday, counted like Calendar: 1 is Sunday, 7 is Saturday.
    public static func showsOn(weekday: Int) -> Bool { weekday == 7 || weekday == 1 || weekday == 2 }
}
