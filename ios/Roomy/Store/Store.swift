import Foundation
import Observation
import StoreKit

/// Roomy Pro through StoreKit 2. No third-party SDK and no server: entitlements come straight from the App Store.
@MainActor
@Observable
final class Store {
    static let yearly = "com.srikarnarra.roomy.pro.yearly"
    static let monthly = "com.srikarnarra.roomy.pro.monthly"
    static let lifetime = "com.srikarnarra.roomy.pro.lifetime"
    static let productIds = [yearly, monthly, lifetime]

    private(set) var products: [Product] = []
    private(set) var isPro = false
    private(set) var introEligible = true
    var isPurchasing = false
    var message: String?

    @ObservationIgnored private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates { await self?.handle(result) }
        }
        Task { await load() }
    }

    func load() async {
        if let loaded = try? await Product.products(for: Self.productIds) {
            products = Self.productIds.compactMap { id in loaded.first { $0.id == id } }
        }
        if let yearly = product(Self.yearly), let sub = yearly.subscription {
            introEligible = await sub.isEligibleForIntroOffer
        }
        await refresh()
    }

    func product(_ id: String) -> Product? { products.first { $0.id == id } }

    func refresh() async {
        var pro = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, t.revocationDate == nil, Self.productIds.contains(t.productID) { pro = true }
        }
        isPro = pro
    }

    /// Returns true when the purchase unlocked Pro.
    func purchase(_ product: Product) async -> Bool {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                await handle(verification)
                return isPro
            case .pending:
                message = "Your purchase is waiting for approval. Pro unlocks as soon as it's approved."
                return false
            case .userCancelled:
                return false
            @unknown default:
                return false
            }
        } catch {
            message = "The App Store couldn't complete the purchase. You haven't been charged."
            return false
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refresh()
        message = isPro ? "Roomy Pro is active again." : "No Roomy Pro purchase was found for this Apple Account."
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        if case .verified(let t) = result { await t.finish() }
        await refresh()
    }
}
