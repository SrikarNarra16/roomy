import Foundation
import Observation
import StoreKit

/// Roomy Pro through StoreKit 2. No third-party SDK and no server: access comes straight from the App Store,
/// which also handles prices in each country's currency, refunds, Family Sharing and Ask to Buy.
@MainActor
@Observable
final class Store {
    nonisolated static let yearly = "com.srikarnarra.roomy.pro.yearly"
    nonisolated static let monthly = "com.srikarnarra.roomy.pro.monthly"
    nonisolated static let lifetime = "com.srikarnarra.roomy.pro.lifetime"
    /// Family plans: the same Pro, shared with up to 6 people. Pro plans above are for one person only.
    nonisolated static let familyYearly = "com.srikarnarra.roomy.family.yearly"
    nonisolated static let familyLifetime = "com.srikarnarra.roomy.family.lifetime"
    nonisolated static let productIds = [yearly, monthly, lifetime, familyYearly, familyLifetime]
    nonisolated static let plans: [String: ProPlan] = [
        monthly: .monthly, yearly: .yearly, lifetime: .lifetime,
        familyYearly: .familyYearly, familyLifetime: .familyLifetime,
    ]

    enum LoadState: Equatable { case loading, loaded, failed }

    /// A subscription problem worth telling the person about.
    enum RenewalIssue: Equatable {
        /// Apple couldn't charge the card but Pro keeps working until this date.
        case gracePeriod(until: Date?)
        /// Apple couldn't charge the card and Pro is paused until the payment is fixed.
        case billingRetry
    }

    private(set) var products: [Product] = []
    private(set) var loadState: LoadState = .loading
    private(set) var plan: ProPlan?
    private(set) var isFamilyShared = false
    private(set) var introEligible = true
    private(set) var renewalIssue: RenewalIssue?
    private(set) var willAutoRenew = true
    /// The plan a subscription switches to at its next renewal, after a downgrade.
    private(set) var pendingPlan: ProPlan?
    private(set) var renewsOn: Date?
    /// The transaction behind the current plan, for a refund request.
    private(set) var activeTransactionID: UInt64?
    /// True while this person has a subscription of their own that will renew, which matters when they also
    /// buy a Lifetime plan: Apple doesn't cancel the subscription for them.
    var hasRenewingSubscription: Bool { (plan?.renews == true || pendingPlan != nil) && willAutoRenew && !isFamilyShared }
    var isPurchasing = false
    var message: String?

    var isPro: Bool { plan != nil }

    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored private var expiryCheck: Task<Void, Never>?

    init() {
        // Purchases approved later (Ask to Buy), made on another device, renewed, refunded or revoked
        // arrive here, even while the app is closed between launches.
        updates = Task { [weak self] in
            for await result in Transaction.updates { await self?.handle(result) }
        }
        Task {
            await finishUnfinished()
            await load()
        }
    }

    // MARK: - Loading

    func load() async {
        loadState = .loading
        do {
            let loaded = try await Product.products(for: Self.productIds)
            products = Self.productIds.compactMap { id in loaded.first { $0.id == id } }
            loadState = products.isEmpty ? .failed : .loaded
        } catch {
            loadState = .failed
        }
        await refresh()
    }

    func product(_ id: String) -> Product? { products.first { $0.id == id } }

    /// How long the yearly plans' free trial is ("7 days", "1 month"), when this person can still start it.
    /// Pro Yearly and Family Yearly share one subscription group, so one trial per person covers both.
    /// Nil when the App Store has no free trial for them, so nothing promises one that isn't there.
    var freeTrialLength: String? {
        guard introEligible, plan == nil,
              let offer = product(Store.yearly)?.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        let n = offer.period.value * offer.periodCount
        switch offer.period.unit {
        case .day: return n == 1 ? "1 day" : "\(n) days"
        case .week: return "\(n * 7) days"
        case .month: return n == 1 ? "1 month" : "\(n) months"
        case .year: return n == 1 ? "1 year" : "\(n) years"
        @unknown default: return nil
        }
    }

    /// Works out access from the App Store's record. Safe to call often; it also runs when the app comes back.
    func refresh() async {
        var records: [EntitlementRecord] = []
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result else { continue }
            records.append(EntitlementRecord(productID: t.productID, transactionID: t.id,
                                             revoked: t.revocationDate != nil, isUpgraded: t.isUpgraded,
                                             familyShared: t.ownershipType == .familyShared,
                                             expires: t.expirationDate))
        }
        let best = Entitlements.best(records, plans: Self.plans)
        plan = best?.plan
        isFamilyShared = best?.record.familyShared ?? false
        activeTransactionID = best?.record.transactionID
        renewsOn = best?.record.expires
        if let sub = product(Self.yearly)?.subscription {
            introEligible = await sub.isEligibleForIntroOffer
        }
        await refreshRenewal()
        scheduleExpiryCheck(best?.record.expires)
    }

    /// Billing problems and plan changes waiting for the next renewal.
    private func refreshRenewal() async {
        renewalIssue = nil
        pendingPlan = nil
        willAutoRenew = true
        guard let sub = (product(Self.yearly) ?? product(Self.monthly))?.subscription,
              let statuses = try? await sub.status else { return }
        for status in statuses {
            guard case .verified(let renewal) = status.renewalInfo,
                  case .verified(let transaction) = status.transaction,
                  transaction.ownershipType == .purchased else { continue }
            switch status.state {
            case .inGracePeriod: renewalIssue = .gracePeriod(until: renewal.gracePeriodExpirationDate)
            case .inBillingRetryPeriod: renewalIssue = .billingRetry
            default: break
            }
            willAutoRenew = renewal.willAutoRenew
            if renewal.willAutoRenew, let next = renewal.autoRenewPreference, next != transaction.productID {
                pendingPlan = Self.plans[next]
            }
        }
    }

    /// When a subscription runs out while the app is open, notice it without waiting for the next launch.
    private func scheduleExpiryCheck(_ date: Date?) {
        expiryCheck?.cancel()
        guard let date, date > Date() else { return }
        expiryCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(date.timeIntervalSinceNow + 2))
            guard !Task.isCancelled else { return }
            await self?.refresh()
        }
    }

    private func finishUnfinished() async {
        for await result in Transaction.unfinished {
            if case .verified(let t) = result { await t.finish() }
        }
    }

    // MARK: - Buying

    /// Returns true when the purchase unlocked Pro. Every other outcome leaves a message for the person,
    /// except a cancel, which needs none.
    func purchase(_ product: Product) async -> Bool {
        guard !isPurchasing else { return false }
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    message = "Apple couldn't confirm this purchase on this \(Device.name), so Pro isn't on yet. Tap Restore to try again."
                    return false
                }
                await transaction.finish()
                await refresh()
                return isPro
            case .pending:
                message = "Your purchase is waiting for approval. Pro turns on by itself as soon as it's approved."
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            message = Self.describe(error)
            return false
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
        } catch {
            if let e = error as? StoreKitError, case .userCancelled = e { return }
            message = "Roomy couldn't reach the App Store. Check your connection and try again."
            return
        }
        await refresh()
        message = isPro ? "Roomy Pro is on again." : "No Roomy Pro purchase was found for this Apple Account."
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        if case .verified(let t) = result { await t.finish() }
        await refresh()
    }

    /// Plain words for what went wrong. Nothing is ever charged when a purchase throws.
    nonisolated static func describe(_ error: Error) -> String {
        if let e = error as? StoreKitError {
            switch e {
            case .networkError: return "You seem to be offline, so the purchase didn't go through. You haven't been charged."
            case .notAvailableInStorefront: return "Roomy Pro isn't sold in your App Store country yet."
            case .userCancelled: return "The purchase was cancelled. You haven't been charged."
            default: break
            }
        }
        if let e = error as? Product.PurchaseError {
            switch e {
            case .purchaseNotAllowed: return "Purchases are turned off on this device in Screen Time settings."
            case .ineligibleForOffer: return "This offer isn't available for your Apple Account. You haven't been charged."
            case .productUnavailable: return "This plan isn't available right now. Please try again later."
            default: break
            }
        }
        return "The App Store couldn't complete the purchase. You haven't been charged."
    }
}
