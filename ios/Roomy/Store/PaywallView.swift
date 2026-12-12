import StoreKit
import SwiftUI
import RoomyCore

enum AppLinks {
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    // Hosted with the App Store listing in phase 7.
    static let privacy = URL(string: "https://srikarnarra16.github.io/roomy/privacy.html")!
    static let support = URL(string: "https://srikarnarra16.github.io/roomy/")!
}

/// An honest paywall: prices straight from the App Store in the person's own currency, a visible close button
/// and no weekly plans. Scanning stays free; Pro is for clearing what Roomy finds. People who already have Pro
/// see their plan and can switch.
struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var selectedId = Store.yearly
    @State private var infoPage: InfoPage?
    @State private var showManage = false
    @State private var showRedeem = false
    /// Set when the paywall is the last step of the first-launch introduction rather than a sheet.
    /// It then has no close button at the top, and a "Not now" button under the plans instead.
    private let onClose: (() -> Void)?
    /// What the person was about to do, like "Clear 24 screenshots and free 1.2 GB", shown under the title.
    private let reason: String?
    /// When a clear is bigger than what's left of the free 1 GB: a button to clear just the part that fits.
    private let freeChoice: (title: String, action: () -> Void)?

    init(reason: String? = nil, freeChoice: (title: String, action: () -> Void)? = nil, onClose: (() -> Void)? = nil) {
        self.reason = reason
        self.freeChoice = freeChoice
        self.onClose = onClose
    }

    private var store: Store { model.store }
    private var inOnboarding: Bool { onClose != nil }

    private func close() {
        if let onClose { onClose() } else { dismiss() }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.l) {
                if !inOnboarding {
                    HStack {
                        Spacer()
                        CircleIconButton(systemImage: "xmark", label: "Close") { close() }
                    }
                }
                VStack(alignment: .leading, spacing: Spacing.s) {
                    RoomyMark().frame(width: 40, height: 40).padding(.bottom, Spacing.s)
                    Text("Roomy Pro").font(.roomyEditorial).foregroundStyle(Color.roomyInk)
                    Text(subtitle)
                        .foregroundStyle(Color.roomyMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: Spacing.m) {
                    Feature(text: "Clear everything Roomy finds, with no limit")
                    Feature(text: "Compress big videos and turn Live Photos into stills")
                    Feature(text: "Share with up to 5 family members on the yearly and lifetime plans")
                    Feature(text: "Scanning, your piles, the storage view and your first \(Format.bytes(FreeAllowance.limit)) of cleaning are free")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Spacing.m)
                .overlay(alignment: .top) { Rectangle().fill(Color.roomyLine).frame(height: Spacing.hairline) }
                .overlay(alignment: .bottom) { Rectangle().fill(Color.roomyLine).frame(height: Spacing.hairline) }

                plans

                if store.plan != .lifetime {
                    VStack(spacing: Spacing.s) {
                        PrimaryButton(title: ctaTitle) { buy() }
                            .disabled(store.products.isEmpty || store.isPurchasing || isCurrent(selectedId))
                        if !renewalNote.isEmpty {
                            Text(renewalNote).font(.caption).foregroundStyle(Color.roomyMuted)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        if let freeChoice, store.plan == nil {
                            SecondaryButton(title: freeChoice.title) { Haptics.tick(); freeChoice.action() }
                        }
                        if inOnboarding {
                            Button("Not now") { Haptics.tick(); close() }
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.roomyInk)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                                .accessibilityHint("Starts Roomy without a plan. You can get Pro later in Settings.")
                        }
                    }
                }

                footerLinks
            }
            .padding(Spacing.l)
            .readableWidth(Layout.sheetWidth)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .sheet(item: $infoPage) { InfoSheet(page: $0) }
        .manageSubscriptionsSheet(isPresented: $showManage)
        .offerCodeRedemption(isPresented: $showRedeem) { _ in Task { await store.refresh() } }
        .alert("Roomy Pro", isPresented: Binding(get: { store.message != nil }, set: { if !$0 { store.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(store.message ?? "") }
        .onChange(of: store.isPro) { old, pro in if pro && !old { Haptics.success(); close() } }
        .onAppear {
            if let plan = store.plan, plan != .lifetime { selectedId = plan == .yearly ? Store.lifetime : Store.yearly }
        }
        .task { if store.loadState == .failed { await store.load() } }
    }

    // MARK: - Plans

    @ViewBuilder private var plans: some View {
        switch store.loadState {
        case .loading where store.products.isEmpty:
            VStack(spacing: Spacing.s) {
                ProgressView()
                Text("Loading prices from the App Store…").font(.footnote).foregroundStyle(Color.roomyMuted)
            }
            .padding()
        case .failed where store.products.isEmpty:
            VStack(spacing: Spacing.s) {
                Text("Prices couldn't load. Check your connection and try again.")
                    .font(.subheadline).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
                Button("Try again") { Task { await store.load() } }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.roomyLink)
            }
            .padding()
        default:
            VStack(spacing: Spacing.s) {
                ForEach(store.products, id: \.id) { product in
                    PlanRow(product: product, selected: product.id == selectedId,
                            badge: badge(for: product), detail: detail(for: product))
                        .onTapGesture {
                            guard selectedId != product.id else { return }
                            withAnimation(.roomySnappy) { selectedId = product.id }
                            Haptics.tick()
                        }
                        .disabled(store.plan == .lifetime)
                }
            }
        }
    }

    private func isCurrent(_ id: String) -> Bool {
        guard let plan = store.plan else { return false }
        return Store.plans[id] == plan
    }

    private func badge(for product: Product) -> String? {
        if isCurrent(product.id) { return store.isFamilyShared ? "Shared with you" : "Current plan" }
        if store.pendingPlan != nil, Store.plans[product.id] == store.pendingPlan { return "Next renewal" }
        return product.id == Store.yearly ? savingBadge : nil
    }

    private func detail(for product: Product) -> String? {
        switch product.id {
        case Store.yearly:
            let perMonth = (product.price / 12).formatted(product.priceFormatStyle)
            return [introText(product), "\(perMonth) a month"].compactMap { $0 }.joined(separator: " · ")
        case Store.lifetime: return "Pay once"
        default: return introText(product)
        }
    }

    // MARK: - Text

    private var subtitle: String {
        guard let plan = store.plan else {
            if let reason { return reason }
            return "Roomy finds the room for free, and your first \(Format.bytes(FreeAllowance.limit)) of cleaning is free too. Pro clears the rest, with no limit."
        }
        if plan == .lifetime { return store.isFamilyShared ? "Your family shares Roomy Pro for life with you." : "You own Roomy Pro for life. Thank you." }
        return "You have Roomy Pro \(plan.name). You can switch plans here."
    }

    /// The introductory offer exactly as the App Store sets it for this person's country: a free trial,
    /// or a launch price paid up front or monthly.
    private func introText(_ product: Product) -> String? {
        guard store.introEligible, store.plan == nil, let offer = product.subscription?.introductoryOffer else { return nil }
        switch offer.paymentMode {
        case .freeTrial: return "\(length(offer.period, count: 1)) free"
        case .payUpFront: return "\(offer.displayPrice) for your first \(firstPeriod(offer.period, count: 1))"
        case .payAsYouGo:
            return "\(offer.displayPrice) a \(unitName(offer.period.unit)) for your first \(firstPeriod(offer.period, count: offer.periodCount))"
        default: return nil
        }
    }

    private var savingBadge: String? {
        guard let yearly = store.product(Store.yearly), let monthly = store.product(Store.monthly), monthly.price > 0 else { return nil }
        let saving = 1 - (yearly.price / (monthly.price * 12))
        let percent = Int((NSDecimalNumber(decimal: saving).doubleValue * 100).rounded())
        return percent > 0 ? "Save \(percent)%" : nil
    }

    private var selected: Product? { store.product(selectedId) }

    private var ctaTitle: String {
        guard let selected else { return "Continue" }
        if isCurrent(selected.id) { return "Your current plan" }
        if store.plan != nil, selected.id != Store.lifetime { return "Switch to \(Store.plans[selected.id]?.name ?? "this plan")" }
        if let offer = selected.subscription?.introductoryOffer, introText(selected) != nil {
            return offer.paymentMode == .freeTrial ? "Start free trial" : "Get the launch price"
        }
        switch selected.id {
        case Store.lifetime: return "Buy once for \(selected.displayPrice)"
        case Store.yearly: return "Subscribe for \(selected.displayPrice) a year"
        default: return "Subscribe for \(selected.displayPrice) a month"
        }
    }

    private var renewalNote: String {
        guard let selected else { return "" }
        if selected.id == Store.lifetime {
            return store.hasRenewingSubscription
                ? "One payment. Your subscription doesn't stop by itself, so cancel it in Settings after you buy."
                : "One payment. Yours to keep, with no subscription."
        }
        let unit = selected.id == Store.yearly ? "year" : "month"
        if store.plan != nil {
            return "Upgrades start now and Apple refunds the unused part. Switching to a cheaper plan starts at your next renewal."
        }
        let price = "\(selected.displayPrice) a \(unit), renews automatically. Cancel anytime in Settings at least a day before it renews."
        if let intro = introText(selected) { return "\(intro). Then \(price)" }
        return price.prefix(1).uppercased() + price.dropFirst()
    }

    /// "7 days", "1 month", "3 months".
    private func length(_ period: Product.SubscriptionPeriod, count: Int) -> String {
        let n = period.value * count
        if period.unit == .week { return "\(n * 7) days" }
        return "\(n) \(unitName(period.unit))\(n == 1 ? "" : "s")"
    }

    /// "year", "month", "3 months", for "your first …".
    private func firstPeriod(_ period: Product.SubscriptionPeriod, count: Int) -> String {
        let n = period.value * count
        return n == 1 && period.unit != .week ? unitName(period.unit) : length(period, count: count)
    }

    private func unitName(_ unit: Product.SubscriptionPeriod.Unit) -> String {
        switch unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "period"
        }
    }

    // MARK: - Actions

    private func buy() {
        guard let product = selected, !isCurrent(product.id) else { return }
        Task { if await store.purchase(product) { close() } }
    }

    private var footerLinks: some View {
        VStack(spacing: Spacing.m) {
            if store.plan == .monthly || store.plan == .yearly, !store.isFamilyShared {
                Button("Manage subscription") { showManage = true }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Color.roomyLink)
            }
            ViewThatFits {
                HStack(spacing: Spacing.l) { links }
                VStack(spacing: Spacing.s) { links }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.roomyMuted)
        }
    }

    @ViewBuilder private var links: some View {
        Button("Restore") { Task { await store.restore() } }
        Button("Redeem code") { showRedeem = true }
        Button("Terms") { infoPage = .terms }
        Button("Privacy") { infoPage = .privacy }
    }
}

private struct Feature: View {
    let text: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s + 4) {
            Image(systemName: "checkmark")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.roomyMint)
                .accessibilityHidden(true)
            Text(text).font(.subheadline).foregroundStyle(Color.roomyInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PlanRow: View {
    let product: Product
    let selected: Bool
    var badge: String?
    var detail: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.s))
            : AnyLayout(HStackLayout(spacing: Spacing.m))
        layout {
            HStack(spacing: Spacing.m) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? Color.roomyInk : Color.roomyTertiary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: Spacing.s) {
                        Text(name).font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                        if let badge { Badge(text: badge, accent: true) }
                    }
                    if let detail, !detail.isEmpty {
                        Text(detail).font(.footnote).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: Spacing.s) }
            Text(product.displayPrice).font(.roomyNumber).foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
            .strokeBorder(selected ? Color.roomyInk : Color.roomyLine, lineWidth: selected ? 1.5 : Spacing.hairline))
        .contentShape(Rectangle())
        .animation(.roomySpring, value: selected)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }

    private var name: String { Store.plans[product.id]?.name ?? product.displayName }
}
