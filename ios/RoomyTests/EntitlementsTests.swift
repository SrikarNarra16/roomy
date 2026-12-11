import XCTest
@testable import Roomy

/// The rules that turn App Store records into a plan. No StoreKit needed, so these run anywhere.
final class EntitlementsTests: XCTestCase {
    private let plans = Store.plans

    private func record(_ id: String, tx: UInt64 = 1, revoked: Bool = false, upgraded: Bool = false,
                        family: Bool = false) -> EntitlementRecord {
        EntitlementRecord(productID: id, transactionID: tx, revoked: revoked, isUpgraded: upgraded,
                          familyShared: family, expires: nil)
    }

    func testNothingMeansFree() {
        XCTAssertNil(Entitlements.best([], plans: plans))
    }

    func testEachPlanUnlocks() {
        XCTAssertEqual(Entitlements.best([record(Store.monthly)], plans: plans)?.plan, .monthly)
        XCTAssertEqual(Entitlements.best([record(Store.yearly)], plans: plans)?.plan, .yearly)
        XCTAssertEqual(Entitlements.best([record(Store.lifetime)], plans: plans)?.plan, .lifetime)
    }

    func testRefundedOrRevokedNeverCounts() {
        XCTAssertNil(Entitlements.best([record(Store.lifetime, revoked: true)], plans: plans))
        XCTAssertNil(Entitlements.best([record(Store.yearly, revoked: true)], plans: plans))
    }

    func testUpgradedSubscriptionIsReplaced() {
        let best = Entitlements.best([record(Store.monthly, tx: 1, upgraded: true), record(Store.yearly, tx: 2)], plans: plans)
        XCTAssertEqual(best?.plan, .yearly)
        XCTAssertEqual(best?.record.transactionID, 2)
    }

    func testLifetimeBeatsSubscriptions() {
        let best = Entitlements.best([record(Store.monthly), record(Store.lifetime, tx: 9), record(Store.yearly)], plans: plans)
        XCTAssertEqual(best?.plan, .lifetime)
        XCTAssertEqual(best?.record.transactionID, 9)
    }

    func testOwnPurchasePreferredOverFamilySharing() {
        let best = Entitlements.best([record(Store.yearly, tx: 1, family: true), record(Store.yearly, tx: 2)], plans: plans)
        XCTAssertEqual(best?.record.transactionID, 2)
        XCTAssertEqual(best?.record.familyShared, false)
    }

    func testFamilySharedStillUnlocks() {
        let best = Entitlements.best([record(Store.lifetime, family: true)], plans: plans)
        XCTAssertEqual(best?.plan, .lifetime)
        XCTAssertEqual(best?.record.familyShared, true)
    }

    func testUnknownProductsIgnored() {
        XCTAssertNil(Entitlements.best([record("com.example.other")], plans: plans))
    }

    func testRevokedLifetimeFallsBackToSubscription() {
        let best = Entitlements.best([record(Store.lifetime, revoked: true), record(Store.monthly)], plans: plans)
        XCTAssertEqual(best?.plan, .monthly)
    }
}
