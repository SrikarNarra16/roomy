import Foundation

/// Cloud storage plan check: "if you free X, which plan do you need?". Mirrors CloudPlans.kt.
public struct CloudPlan: Hashable, Sendable {
    public var provider: String
    public var name: String
    public var gb: Int
    public var usdCentsPerMonth: Int
}

public enum CloudPlans {
    public static let iCloud: [CloudPlan] = [
        .init(provider: "iCloud", name: "Free", gb: 5, usdCentsPerMonth: 0),
        .init(provider: "iCloud", name: "iCloud+ 50 GB", gb: 50, usdCentsPerMonth: 99),
        .init(provider: "iCloud", name: "iCloud+ 200 GB", gb: 200, usdCentsPerMonth: 299),
        .init(provider: "iCloud", name: "iCloud+ 2 TB", gb: 2000, usdCentsPerMonth: 999),
        .init(provider: "iCloud", name: "iCloud+ 6 TB", gb: 6000, usdCentsPerMonth: 2999),
        .init(provider: "iCloud", name: "iCloud+ 12 TB", gb: 12000, usdCentsPerMonth: 5999),
    ]
    public static let googleOne: [CloudPlan] = [
        .init(provider: "Google", name: "Free", gb: 15, usdCentsPerMonth: 0),
        .init(provider: "Google", name: "Basic 100 GB", gb: 100, usdCentsPerMonth: 199),
        .init(provider: "Google", name: "Premium 2 TB", gb: 2000, usdCentsPerMonth: 999),
    ]

    static let gb: Int64 = 1_000_000_000

    public static func planFor(usedBytes: Int64, plans: [CloudPlan]) -> CloudPlan {
        let sorted = plans.sorted { $0.gb < $1.gb }
        return sorted.first { usedBytes <= Int64($0.gb) * gb } ?? sorted.last!
    }

    public struct Saving: Equatable, Sendable {
        public var before: CloudPlan
        public var after: CloudPlan
        public var usdCentsPerYear: Int
    }

    public static func saving(usedBytes: Int64, freedBytes: Int64, plans: [CloudPlan]) -> Saving? {
        let before = planFor(usedBytes: usedBytes, plans: plans)
        let after = planFor(usedBytes: max(usedBytes - freedBytes, 0), plans: plans)
        if after == before { return nil }
        return Saving(before: before, after: after, usdCentsPerYear: (before.usdCentsPerMonth - after.usdCentsPerMonth) * 12)
    }
}
