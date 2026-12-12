import XCTest
@testable import Roomy

/// Free scan, paid clean: what each plan can do.
final class TierTests: XCTestCase {
    func testScanningAndLookingAreFreeForEveryone() {
        for plan in [nil, ProPlan.monthly, .yearly, .lifetime] {
            XCTAssertTrue(Tier.allows(.scan, plan: plan))
            XCTAssertTrue(Tier.allows(.browse, plan: plan))
            XCTAssertTrue(Tier.allows(.smartPick, plan: plan))
        }
    }

    func testClearingNeedsAPlan() {
        XCTAssertFalse(Tier.allows(.clear, plan: nil))
        XCTAssertFalse(Tier.allows(.shrink, plan: nil))
    }

    func testEveryPlanClears() {
        for plan in [ProPlan.monthly, .yearly, .lifetime] {
            XCTAssertTrue(Tier.allows(.clear, plan: plan))
            XCTAssertTrue(Tier.allows(.shrink, plan: plan))
        }
    }

    func testOnlyClearingAndShrinkingArePaid() {
        let paid = Tier.Action.allCases.filter { !Tier.allows($0, plan: nil) }
        XCTAssertEqual(Set(paid.map { "\($0)" }), ["clear", "shrink"])
    }
}
