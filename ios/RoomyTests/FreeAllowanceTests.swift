import XCTest
@testable import Roomy

/// The free 1 GB of cleaning before Pro.
final class FreeAllowanceTests: XCTestCase {
    func testLimitIsOneGigabyte() {
        XCTAssertEqual(FreeAllowance.limit, 1_000_000_000)
    }

    func testLeftCountsDownAndStopsAtZero() {
        XCTAssertEqual(FreeAllowance.left(used: 0), 1_000_000_000)
        XCTAssertEqual(FreeAllowance.left(used: 240_000_000), 760_000_000)
        XCTAssertEqual(FreeAllowance.left(used: 1_000_000_000), 0)
        XCTAssertEqual(FreeAllowance.left(used: 3_000_000_000), 0)
        XCTAssertEqual(FreeAllowance.left(used: -5), 1_000_000_000)
    }

    func testFitKeepsOrderAndSkipsWhatIsTooBig() {
        let sizes = ["a": 300, "b": 900, "c": 200, "d": 100] as [String: Int64]
        let fit = FreeAllowance.fit(["a", "b", "c", "d"], left: 600) { sizes[$0] ?? 0 }
        XCTAssertEqual(fit.ids, ["a", "c", "d"])
        XCTAssertEqual(fit.bytes, 600)
    }

    func testFitWithNothingLeftIsEmpty() {
        let fit = FreeAllowance.fit(["a"], left: 0) { _ in 10 }
        XCTAssertTrue(fit.ids.isEmpty)
        XCTAssertEqual(fit.bytes, 0)
    }

    func testClearingWithinTheAllowanceIsFree() {
        XCTAssertTrue(Tier.clearable(bytes: 500, plan: nil, freeLeft: 500))
        XCTAssertFalse(Tier.clearable(bytes: 501, plan: nil, freeLeft: 500))
    }

    func testProClearsAnyAmount() {
        for plan in [ProPlan.monthly, .yearly, .lifetime] {
            XCTAssertTrue(Tier.clearable(bytes: 50_000_000_000, plan: plan, freeLeft: 0))
        }
    }

    func testClearingOpensWhileFreeRoomIsLeft() {
        XCTAssertTrue(Tier.allows(.clear, plan: nil, freeLeft: 1))
        XCTAssertTrue(Tier.allows(.shrink, plan: nil, freeLeft: 1))
        XCTAssertFalse(Tier.allows(.clear, plan: nil, freeLeft: 0))
    }
}
