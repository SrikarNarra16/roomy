import Foundation

/// Free-tier daily allowances, keyed by the user's local ISO date ("2026-12-11"). Mirrors Quota.kt.
public struct QuotaState: Codable, Equatable, Sendable {
    public var day: String
    public var smartGroupsUsed: Int
    public var compressionsUsed: Int
    public init(day: String, smartGroupsUsed: Int = 0, compressionsUsed: Int = 0) {
        self.day = day; self.smartGroupsUsed = smartGroupsUsed; self.compressionsUsed = compressionsUsed
    }
}

public enum Quota {
    public static let freeSmartGroupsPerDay = 20
    public static let freeCompressionsPerDay = 3

    public enum Feature: Sendable { case smartGroup, compression }

    public static func rollover(_ s: QuotaState, today: String) -> QuotaState { s.day == today ? s : QuotaState(day: today) }

    public static func remaining(_ state: QuotaState, today: String, feature: Feature, isPro: Bool) -> Int {
        if isPro { return Int.max }
        let s = rollover(state, today: today)
        switch feature {
        case .smartGroup: return max(freeSmartGroupsPerDay - s.smartGroupsUsed, 0)
        case .compression: return max(freeCompressionsPerDay - s.compressionsUsed, 0)
        }
    }

    /// Records `count` uses; returns nil if the free allowance would be exceeded.
    public static func consume(_ state: QuotaState, today: String, feature: Feature, count: Int, isPro: Bool) -> QuotaState? {
        precondition(count > 0)
        var s = rollover(state, today: today)
        if isPro { return s }
        if remaining(s, today: today, feature: feature, isPro: false) < count { return nil }
        switch feature {
        case .smartGroup: s.smartGroupsUsed += count
        case .compression: s.compressionsUsed += count
        }
        return s
    }
}
