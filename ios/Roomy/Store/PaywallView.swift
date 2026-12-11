import StoreKit
import SwiftUI
import RoomyCore

enum AppLinks {
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    // Hosted with the App Store listing in phase 7.
    static let privacy = URL(string: "https://srikarnarra16.github.io/roomy/privacy.html")!
    static let support = URL(string: "https://srikarnarra16.github.io/roomy/")!
}

/// An honest paywall: clear prices, a visible close button, no weekly plans, and it never blocks deleting.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedId = Store.yearly
    @State private var infoPage: InfoPage?

    private var store: Store { model.store }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                HStack {
                    Spacer()
                    CircleIconButton(systemImage: "xmark", label: "Close") { dismiss() }
                }
                RoomyMark().frame(width: 64, height: 64)
                VStack(spacing: Spacing.s) {
                    Text("Roomy Pro").font(.roomyTitle).foregroundStyle(Color.roomyInk)
                    Text("Let Roomy do the picking, every day, with no limits.")
                        .foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
                }
                Card {
                    VStack(alignment: .leading, spacing: Spacing.m) {
                        Feature(icon: "sparkles", text: "Unlimited smart picks for look-alikes, bursts, blurry shots and expired screenshots")
                        Feature(icon: "video", text: "Unlimited video compression and Live Photo to still")
                        Feature(icon: "person.2", text: "Share with up to 5 family members on the yearly and lifetime plans")
                        Feature(icon: "heart", text: "Deleting by hand stays free forever")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if store.products.isEmpty {
                    ProgressView().padding()
                    Text("Loading prices from the App Store…").font(.footnote).foregroundStyle(Color.roomyMuted)
                } else {
                    VStack(spacing: Spacing.s) {
                        ForEach(store.products, id: \.id) { product in
                            PlanRow(product: product, selected: product.id == selectedId,
                                    badge: product.id == Store.yearly ? savingBadge : nil,
                                    trial: product.id == Store.yearly ? trialText(product) : nil)
                                .onTapGesture {
                                    guard selectedId != product.id else { return }
                                    withAnimation(.roomySnappy) { selectedId = product.id }
                                    Haptics.tick()
                                }
                        }
                    }
                }

                VStack(spacing: Spacing.s) {
                    PrimaryButton(title: ctaTitle) {
                        guard let product = store.product(selectedId) else { return }
                        Task { if await store.purchase(product) { dismiss() } }
                    }
                    .disabled(store.products.isEmpty || store.isPurchasing)
                    Text(renewalNote).font(.caption).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
                }

                HStack(spacing: Spacing.l) {
                    Button("Restore") { Task { await store.restore() } }
                    Button("Terms") { infoPage = .terms }
                    Button("Privacy") { infoPage = .privacy }
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.roomyMuted)
            }
            .padding(Spacing.l)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .sheet(item: $infoPage) { InfoSheet(page: $0) }
        .alert("Roomy Pro", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(store.message ?? "") }
        .onChange(of: store.isPro) { _, pro in if pro { dismiss() } }
    }

    private var selected: Product? { store.product(selectedId) }

    private func trialText(_ product: Product) -> String? {
        guard store.introEligible, let offer = product.subscription?.introductoryOffer, offer.paymentMode == .freeTrial else { return nil }
        return "\(offer.period.value)-\(unitName(offer.period.unit)) free trial"
    }

    private var savingBadge: String? {
        guard let yearly = store.product(Store.yearly), let monthly = store.product(Store.monthly), monthly.price > 0 else { return nil }
        let saving = 1 - (yearly.price / (monthly.price * 12))
        let percent = Int((NSDecimalNumber(decimal: saving).doubleValue * 100).rounded())
        return percent > 0 ? "Save \(percent)%" : nil
    }

    private var ctaTitle: String {
        guard let selected else { return "Continue" }
        if selected.id == Store.yearly, trialText(selected) != nil { return "Start free trial" }
        return selected.id == Store.lifetime ? "Buy once for \(selected.displayPrice)" : "Continue"
    }

    private var renewalNote: String {
        guard let selected else { return "" }
        switch selected.id {
        case Store.lifetime: return "One payment. Yours to keep, with no subscription."
        case Store.yearly:
            let trial = trialText(selected).map { "After the \($0), " } ?? ""
            return "\(trial)\(selected.displayPrice) a year, renews automatically. Cancel anytime in Settings at least a day before it renews."
        default:
            return "\(selected.displayPrice) a month, renews automatically. Cancel anytime in Settings at least a day before it renews."
        }
    }

    private func unitName(_ unit: Product.SubscriptionPeriod.Unit) -> String {
        switch unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "day"
        }
    }
}

private struct Feature: View {
    let icon: String
    let text: String
    var body: some View {
        HStack(alignment: .center, spacing: Spacing.m) {
            IconTile(systemImage: icon, size: 32)
            Text(text).font(.subheadline).foregroundStyle(Color.roomyInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PlanRow: View {
    let product: Product
    let selected: Bool
    var badge: String?
    var trial: String?

    var body: some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(selected ? Color.roomyMint : Color.roomyTertiary)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: Spacing.s) {
                    Text(name).font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    if let badge { Badge(text: badge, accent: true) }
                }
                if let detail { Text(detail).font(.footnote).foregroundStyle(Color.roomyMuted) }
            }
            Spacer()
            Text(product.displayPrice).font(.roomyNumber).foregroundStyle(Color.roomyInk)
        }
        .padding(Spacing.m)
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
            .stroke(selected ? Color.roomyMint : .clear, lineWidth: 2))
        .contentShape(Rectangle())
        .animation(.roomySpring, value: selected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var name: String {
        switch product.id {
        case Store.yearly: "Yearly"
        case Store.monthly: "Monthly"
        default: "Lifetime"
        }
    }

    private var detail: String? {
        switch product.id {
        case Store.yearly:
            let perMonth = (product.price / 12).formatted(product.priceFormatStyle)
            return [trial, "just \(perMonth) a month"].compactMap { $0 }.joined(separator: " · ")
        case Store.lifetime: return "Pay once"
        default: return nil
        }
    }
}
