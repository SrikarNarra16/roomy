import Foundation

/// What's free and what needs Roomy Pro. Scanning, the storage view, the piles, smart picks and the swipe deck
/// are free for everyone, so anyone can see exactly what Roomy found. Clearing (deleting, compressing videos,
/// turning Live Photos into stills) is free for the first 1 GB of room, then needs Pro. The yearly plan's
/// free trial counts as Pro, because the App Store reports a trial as an active subscription.
enum Tier {
    enum Action: CaseIterable {
        case scan, browse, smartPick, clear, shrink
    }

    /// Whether the action is open at all. `freeLeft` is what's left of the free 1 GB.
    static func allows(_ action: Action, plan: ProPlan?, freeLeft: Int64 = 0) -> Bool {
        switch action {
        case .scan, .browse, .smartPick: true
        case .clear, .shrink: plan != nil || freeLeft > 0
        }
    }

    /// Whether clearing `bytes` of room can go ahead now: always with Pro, and within the free allowance without.
    static func clearable(bytes: Int64, plan: ProPlan?, freeLeft: Int64) -> Bool {
        plan != nil || bytes <= freeLeft
    }
}
