import Foundation

/// Guesses when the device fills up from how fast the photo library has grown lately. Mirrors SpaceForecast.kt.
///
/// The pace is the size of the photos and videos still in the library that were taken or saved in the last
/// `windowDays` days, spread over those days, so what the person cleared doesn't count. It needs at least
/// `minDays` days of history in the scan, and a library that grows by at least `slowBytesPerDay` a day;
/// otherwise it says so rather than guessing.
public enum SpaceForecast {
    public static let windowDays = 90
    public static let minDays = 28
    public static let slowBytesPerDay: Int64 = 1_000_000
    private static let day: Int64 = 86_400

    public enum Kind: Sendable, Equatable { case fullIn, notGrowing, notEnoughHistory, needsLongerRange }

    public struct Result: Sendable, Equatable {
        public var kind: Kind
        public var days = 0
        public var bytesPerDay: Int64 = 0
        public init(kind: Kind, days: Int = 0, bytesPerDay: Int64 = 0) {
            self.kind = kind; self.days = days; self.bytesPerDay = bytesPerDay
        }
    }

    /// `coveredDays` is how many recent days the scan looked at (the full window for all time).
    public static func make(_ items: [MediaItem], freeBytes: Int64, now: Int64, coveredDays: Int) -> Result {
        if coveredDays < minDays { return Result(kind: .needsLongerRange) }
        guard let oldest = items.map(\.createdAt).min() else { return Result(kind: .notEnoughHistory) }
        let historyDays = Int((now - oldest) / day)
        if historyDays < minDays { return Result(kind: .notEnoughHistory) }
        let window = min(windowDays, coveredDays, historyDays)
        let since = now - Int64(window) * day
        let added = items.reduce(Int64(0)) { $0 + ($1.createdAt > since && $1.createdAt <= now ? $1.bytes : 0) }
        let perDay = added / Int64(window)
        if perDay < slowBytesPerDay { return Result(kind: .notGrowing, bytesPerDay: perDay) }
        let days = freeBytes <= 0 ? 0 : Int(min(freeBytes / perDay, Int64(Int32.max)))
        return Result(kind: .fullIn, days: days, bytesPerDay: perDay)
    }

    /// "about 47 days", "about 5 months" or "more than 2 years".
    public static func phrase(days: Int) -> String {
        if days <= 1 { return "about a day" }
        if days < 60 { return "about \(days) days" }
        if days < 730 { return "about \(Int((Double(days) / 30.44).rounded())) months" }
        return "more than 2 years"
    }
}
