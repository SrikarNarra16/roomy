import Foundation

/// Which Roomy Pro plan someone has. Pro plans are for one person; Family plans are shared with up to
/// 6 people through Family Sharing.
enum ProPlan: String, Sendable, Comparable, CaseIterable {
    case monthly, yearly, familyYearly, lifetime, familyLifetime

    /// Paid-once plans beat subscriptions, and Family beats Pro of the same kind, so someone who has
    /// several sees the best one.
    private var rank: Int {
        switch self {
        case .monthly: 0
        case .yearly: 1
        case .familyYearly: 2
        case .lifetime: 3
        case .familyLifetime: 4
        }
    }
    static func < (a: ProPlan, b: ProPlan) -> Bool { a.rank < b.rank }

    var name: String {
        switch self {
        case .monthly: "Monthly"
        case .yearly: "Yearly"
        case .familyYearly: "Family Yearly"
        case .lifetime: "Lifetime"
        case .familyLifetime: "Family Lifetime"
        }
    }

    /// "Roomy Pro Yearly", "Roomy Family Lifetime".
    var title: String { isFamily ? "Roomy \(name)" : "Roomy Pro \(name)" }

    /// Shared with up to 6 people through Family Sharing.
    var isFamily: Bool { self == .familyYearly || self == .familyLifetime }
    /// Paid once, with nothing to renew.
    var isLifetime: Bool { self == .lifetime || self == .familyLifetime }
    /// A subscription that renews by itself.
    var renews: Bool { !isLifetime }

    /// How many people a plan covers: the buyer plus up to 5 family members.
    static let familySize = 6
}

/// One verified transaction from `Transaction.currentEntitlements`, reduced to what decides access.
/// Kept apart from StoreKit so the rules can be tested without the App Store.
struct EntitlementRecord: Equatable, Sendable {
    var productID: String
    var transactionID: UInt64
    var revoked: Bool
    var isUpgraded: Bool
    var familyShared: Bool
    var expires: Date?
}

enum Entitlements {
    /// The plan that gives access, or nil. Refunded and revoked purchases, and subscriptions replaced by an
    /// upgrade, never count. Expiry isn't checked here on purpose: `currentEntitlements` already drops expired
    /// subscriptions but keeps ones in Apple's billing grace period, which should keep working.
    static func best(_ records: [EntitlementRecord], plans: [String: ProPlan]) -> (plan: ProPlan, record: EntitlementRecord)? {
        records
            .filter { !$0.revoked && !$0.isUpgraded }
            .compactMap { r in plans[r.productID].map { ($0, r) } }
            .max { a, b in
                // Prefer the better plan; for the same plan, one bought by this person over one shared by family.
                a.0 != b.0 ? a.0 < b.0 : (a.1.familyShared && !b.1.familyShared)
            }
    }
}
