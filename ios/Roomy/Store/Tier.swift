import Foundation

/// What's free and what needs Roomy Pro. Scanning, the storage view, the piles, smart picks and the swipe deck
/// are free for everyone, so anyone can see exactly what Roomy found. Clearing anything (deleting, compressing
/// videos, turning Live Photos into stills) needs Pro. The yearly plan's free trial counts as Pro, because
/// the App Store reports a trial as an active subscription.
enum Tier {
    enum Action: CaseIterable {
        case scan, browse, smartPick, clear, shrink
    }

    static func allows(_ action: Action, plan: ProPlan?) -> Bool {
        switch action {
        case .scan, .browse, .smartPick: true
        case .clear, .shrink: plan != nil
        }
    }
}
