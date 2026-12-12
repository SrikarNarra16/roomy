import StoreKit
import StoreKitTest
import XCTest
@testable import Roomy

/// Roomy Pro against Xcode's local App Store, using Roomy.storekit. Run on a simulator with Product > Test.
/// These cover buying, restoring, upgrades, refunds, expiry, Ask to Buy, interrupted purchases and offline
/// errors. Sharing with a real family, India pricing and real billing retries need App Store Connect sandbox testing.
final class StoreTests: XCTestCase {
    private var session: SKTestSession!

    override func setUpWithError() throws {
        let config = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()      // RoomyTests
            .deletingLastPathComponent()      // ios
            .appendingPathComponent("Roomy.storekit")
        session = try SKTestSession(contentsOf: config)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
    }

    override func tearDown() {
        session.clearTransactions()
        session.resetToDefaultState()
        session = nil
    }

    // MARK: - Helpers

    @MainActor
    private func makeStore() async -> Store {
        let store = Store()
        await store.load()
        return store
    }

    /// Polls until `condition` holds, for changes that arrive through `Transaction.updates`.
    @MainActor
    private func waitUntil(timeout: TimeInterval = 10, _ condition: () -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return condition()
    }

    private func latestTransaction(for productID: String) -> SKTestTransaction? {
        session.allTransactions().last { $0.productIdentifier == productID }
    }

    // MARK: - Loading

    @MainActor
    func testProductsLoadInOrderWithLocalPrices() async throws {
        let store = await makeStore()
        XCTAssertEqual(store.loadState, .loaded)
        XCTAssertEqual(store.products.map(\.id),
                       [Store.yearly, Store.monthly, Store.lifetime, Store.familyYearly, Store.familyLifetime])
        for product in store.products {
            // Prices come from the App Store in the person's currency, never typed into the app.
            XCTAssertFalse(product.displayPrice.isEmpty)
        }
        XCTAssertFalse(store.isPro)
        XCTAssertTrue(store.introEligible, "a new account gets the 7-day trial")
        XCTAssertEqual(store.product(Store.yearly)?.subscription?.introductoryOffer?.paymentMode, .freeTrial)
    }

    @MainActor
    func testProIsForOnePersonAndFamilyIsShared() async throws {
        let store = await makeStore()
        for id in [Store.yearly, Store.monthly, Store.lifetime] {
            XCTAssertEqual(store.product(id)?.isFamilyShareable, false, "\(id) is for one person")
        }
        for id in [Store.familyYearly, Store.familyLifetime] {
            XCTAssertEqual(store.product(id)?.isFamilyShareable, true, "\(id) is shared with family")
        }
        XCTAssertFalse(store.products.contains { $0.id.contains("family.monthly") }, "there's no monthly family plan")
    }

    @MainActor
    func testBothYearlyPlansHaveAWeekFree() async throws {
        let store = await makeStore()
        for id in [Store.yearly, Store.familyYearly] {
            let offer = try XCTUnwrap(store.product(id)?.subscription?.introductoryOffer, id)
            XCTAssertEqual(offer.paymentMode, .freeTrial)
            XCTAssertEqual(offer.period.unit, .week)
            XCTAssertEqual(offer.period.value * offer.periodCount, 1)
        }
        XCTAssertEqual(store.freeTrialLength, "7 days")
        XCTAssertNil(store.product(Store.monthly)?.subscription?.introductoryOffer, "no trial on monthly")
    }

    // MARK: - Buying

    @MainActor
    func testMonthlyUnlocksPro() async throws {
        let store = await makeStore()
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.monthly)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .monthly)
        XCTAssertNotNil(store.renewsOn)
        XCTAssertNotNil(store.activeTransactionID)
    }

    @MainActor
    func testYearlyWithTrialUnlocksProAndUsesUpTheTrial() async throws {
        let store = await makeStore()
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.yearly)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .yearly)
        XCTAssertFalse(store.introEligible, "the trial is one per account")
    }

    @MainActor
    func testLifetimeUnlocksProForGood() async throws {
        let store = await makeStore()
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.lifetime)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .lifetime)
        XCTAssertNil(store.renewsOn)
    }

    @MainActor
    func testDoubleTapBuysOnce() async throws {
        let store = await makeStore()
        let product = try XCTUnwrap(store.product(Store.lifetime))
        async let first = store.purchase(product)
        async let second = store.purchase(product)
        let results = await [first, second]
        XCTAssertEqual(results.filter { $0 }.count, 1)
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == Store.lifetime }.count, 1)
    }

    // MARK: - Changing plans

    @MainActor
    func testMonthlyToYearlyUpgradesRightAway() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.monthly)))
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.yearly)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .yearly)
    }

    @MainActor
    func testYearlyToMonthlyWaitsForRenewal() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.yearly)))
        _ = await store.purchase(try XCTUnwrap(store.product(Store.monthly)))
        await store.refresh()
        XCTAssertEqual(store.plan, .yearly, "a downgrade starts at the next renewal")
        XCTAssertEqual(store.pendingPlan, .monthly)
    }

    @MainActor
    func testLifetimeWinsOverASubscription() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.monthly)))
        XCTAssertTrue(store.hasRenewingSubscription)
        _ = await store.purchase(try XCTUnwrap(store.product(Store.lifetime)))
        XCTAssertEqual(store.plan, .lifetime)
    }

    // MARK: - Losing access

    @MainActor
    func testRefundTurnsProOff() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.lifetime)))
        XCTAssertTrue(store.isPro)
        let tx = try XCTUnwrap(latestTransaction(for: Store.lifetime))
        try session.refundTransaction(identifier: Int(tx.identifier))
        let off = await waitUntil { !store.isPro }
        XCTAssertTrue(off, "a refund reaches the app through Transaction.updates")
    }

    @MainActor
    func testExpiredSubscriptionTurnsProOff() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.monthly)))
        XCTAssertTrue(store.isPro)
        try session.expireSubscription(productIdentifier: Store.monthly)
        await store.refresh()
        let off = await waitUntil { !store.isPro }
        XCTAssertTrue(off)
    }

    @MainActor
    func testBuyFamilyYearly() async throws {
        let store = await makeStore()
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.familyYearly)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .familyYearly)
        XCTAssertTrue(store.hasRenewingSubscription)
    }

    @MainActor
    func testProYearlyUpgradesToFamilyYearly() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.yearly)))
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.familyYearly)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .familyYearly, "Family is the higher level in the group, so it starts now")
    }

    @MainActor
    func testLifetimeMovesUpToFamilyLifetime() async throws {
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.lifetime)))
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.familyLifetime)))
        XCTAssertTrue(ok)
        XCTAssertEqual(store.plan, .familyLifetime)
        XCTAssertFalse(store.hasRenewingSubscription)
    }

    @MainActor
    func testRestoreFindsAnEarlierPurchase() async throws {
        // Bought on another device or before a reinstall.
        try session.buyProduct(productIdentifier: Store.lifetime)
        let store = await makeStore()
        let on = await waitUntil { store.isPro }
        XCTAssertTrue(on)
        XCTAssertEqual(store.plan, .lifetime)
    }

    // MARK: - Waiting and failing

    @MainActor
    func testAskToBuyWaitsThenUnlocksWhenApproved() async throws {
        session.askToBuyEnabled = true
        let store = await makeStore()
        let ok = await store.purchase(try XCTUnwrap(store.product(Store.yearly)))
        XCTAssertFalse(ok)
        XCTAssertFalse(store.isPro)
        XCTAssertNotNil(store.message, "the person is told it's waiting for approval")
        let tx = try XCTUnwrap(latestTransaction(for: Store.yearly))
        try session.approveAskToBuyTransaction(identifier: Int(tx.identifier))
        let on = await waitUntil { store.isPro }
        XCTAssertTrue(on, "approval arrives later through Transaction.updates")
    }

    @MainActor
    func testAskToBuyDeclinedStaysFree() async throws {
        session.askToBuyEnabled = true
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.monthly)))
        let tx = try XCTUnwrap(latestTransaction(for: Store.monthly))
        try session.declineAskToBuyTransaction(identifier: Int(tx.identifier))
        try? await Task.sleep(for: .seconds(1))
        await store.refresh()
        XCTAssertFalse(store.isPro)
    }

    @MainActor
    func testInterruptedPurchaseFinishesOnceResolved() async throws {
        session.interruptedPurchasesEnabled = true
        let store = await makeStore()
        _ = await store.purchase(try XCTUnwrap(store.product(Store.lifetime)))
        XCTAssertFalse(store.isPro, "nothing unlocks until the interruption is resolved")
        let tx = try XCTUnwrap(latestTransaction(for: Store.lifetime))
        session.interruptedPurchasesEnabled = false
        try session.resolveIssueForTransaction(identifier: Int(tx.identifier))
        let on = await waitUntil { store.isPro }
        XCTAssertTrue(on)
    }

    @MainActor
    func testOfflinePurchaseExplainsAndChargesNothing() async throws {
        let store = await makeStore()
        let product = try XCTUnwrap(store.product(Store.monthly))
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .purchase)
        let ok = await store.purchase(product)
        XCTAssertFalse(ok)
        XCTAssertFalse(store.isPro)
        XCTAssertEqual(store.message, Store.describe(StoreKitError.networkError(URLError(.notConnectedToInternet))))
        XCTAssertTrue(session.allTransactions().isEmpty)
        try await session.setSimulatedError(nil, forAPI: .purchase)
    }

    /// Note: iOS 26.2 simulators ignored simulated load errors (Apple fixed this in 26.3), so this test
    /// needs a 26.3 or later simulator.
    @MainActor
    func testOfflinePricesShowRetryInsteadOfSpinningForever() async throws {
        try await session.setSimulatedError(.generic(.networkError(URLError(.notConnectedToInternet))), forAPI: .loadProducts)
        let store = Store()
        await store.load()
        XCTAssertEqual(store.loadState, .failed)
        try await session.setSimulatedError(nil, forAPI: .loadProducts)
        await store.load()
        XCTAssertEqual(store.loadState, .loaded)
    }

    func testErrorWordingNeverBlamesThePerson() {
        let lines = [
            Store.describe(StoreKitError.networkError(URLError(.timedOut))),
            Store.describe(StoreKitError.notAvailableInStorefront),
            Store.describe(Product.PurchaseError.purchaseNotAllowed),
            Store.describe(Product.PurchaseError.ineligibleForOffer),
            Store.describe(URLError(.unknown)),
        ]
        for line in lines {
            XCTAssertFalse(line.isEmpty)
            XCTAssertFalse(line.localizedCaseInsensitiveContains("error"), line)
        }
    }
}
