import SwiftUI

/// The pages behind Privacy policy, Terms of use and Help, shown in the app as pull-up sheets.
enum InfoPage: String, Identifiable, CaseIterable {
    case privacy, terms, help

    var id: String { rawValue }

    var title: String {
        switch self {
        case .privacy: "Privacy policy"
        case .terms: "Terms of use"
        case .help: "Help and feedback"
        }
    }

    var icon: String {
        switch self {
        case .privacy: "hand.raised"
        case .terms: "doc.text"
        case .help: "questionmark.bubble"
        }
    }

    var summary: String {
        switch self {
        case .privacy: "Roomy works entirely on your device. It has no accounts and no servers, and it collects no data."
        case .terms: "The short version: Roomy only deletes what you confirm, and you can cancel Pro at any time."
        case .help: "Answers to the questions people ask most."
        }
    }

    static let updated = "Last updated 11 December 2026"

    struct Block: Identifiable {
        let id = UUID()
        let heading: String
        let body: [String]
    }

    var blocks: [Block] {
        switch self {
        case .privacy:
            [
                Block(heading: "What Roomy looks at", body: [
                    "To find look-alikes, blurry shots, old screenshots and big videos, Roomy reads your photo library using Apple's Photos and Vision frameworks.",
                    "All of this happens on your device. Your photos, videos and the results of each scan never leave the device.",
                ]),
                Block(heading: "What Roomy collects", body: [
                    "Nothing. Roomy has no accounts, no servers, no analytics, no advertising and no tracking. We can't see your photos, and we don't know who you are.",
                ]),
                Block(heading: "What stays on your device", body: [
                    "Roomy keeps a small cache of scan results so the next scan is quick, plus your settings, streak and the total space you've cleared. iOS may clear the cache at any time, and deleting Roomy removes all of it.",
                ]),
                Block(heading: "Purchases", body: [
                    "Roomy Pro is sold through the App Store. Apple handles payment and shares no personal details with us. Roomy only checks with Apple whether Pro is active on your Apple Account.",
                ]),
                Block(heading: "Photo access", body: [
                    "You choose how much Roomy can see. You can change photo access any time in Settings > Privacy & Security > Photos.",
                ]),
                Block(heading: "Children", body: [
                    "Roomy collects no data from anyone, including children.",
                ]),
                Block(heading: "Changes", body: [
                    "If this policy changes, the new version will appear here in the app with a new date.",
                ]),
            ]
        case .terms:
            [
                Block(heading: "Using Roomy", body: [
                    "Roomy suggests photos and videos you might want to remove. Nothing is deleted until you confirm it in Apple's own dialog, and deleted items stay in Recently Deleted for 30 days.",
                    "Suggestions are made by software and can be wrong. Please look before you confirm.",
                ]),
                Block(heading: "Roomy Pro", body: [
                    "Roomy Pro is available monthly, yearly, or as a one-time lifetime purchase, for one person. Roomy Family is the same Pro yearly or as a one-time purchase, shared with up to 6 people through Apple's Family Sharing. Subscriptions renew automatically unless you cancel at least 24 hours before the end of the current period.",
                    "Payment is charged to your Apple Account. You can manage or cancel your subscription in Settings > your name > Subscriptions. A free trial, if offered, ends when you buy a subscription.",
                    "Deleting photos by hand is free and always will be.",
                ]),
                Block(heading: "Apple's licence", body: [
                    "Roomy is licensed to you under Apple's standard Licensed Application End User License Agreement, which these terms add to.",
                ]),
                Block(heading: "Liability", body: [
                    "Roomy is provided as it is. As far as the law allows, we aren't responsible for photos or videos you choose to delete. Keep a backup, such as iCloud Photos, of anything you can't lose.",
                ]),
            ]
        case .help:
            [
                Block(heading: "Will Roomy delete anything on its own?", body: [
                    "No. Roomy only suggests. Every delete goes through Apple's own confirmation, and items stay in Recently Deleted for 30 days.",
                ]),
                Block(heading: "How do I get a photo back?", body: [
                    "Open the Photos app, go to Collections, then Recently Deleted, and tap Recover.",
                ]),
                Block(heading: "Why doesn't my storage change right away?", body: [
                    "iOS frees the space once Recently Deleted is emptied, or after 30 days. You can empty it yourself in the Photos app.",
                ]),
                Block(heading: "Does Roomy upload my photos?", body: [
                    "Never. Every scan runs on your device, and Roomy has no servers.",
                ]),
                Block(heading: "How do I stop Roomy suggesting a photo?", body: [
                    "Hold a photo to preview it, then tap the pin to keep it forever. Favourites and hidden photos are never suggested.",
                ]),
                Block(heading: "How do I cancel Roomy Pro?", body: [
                    "Open Settings, tap your name, then Subscriptions, and choose Roomy.",
                ]),
            ]
        }
    }
}

/// A pull-up sheet with a grabber, two heights and calm, readable text.
struct InfoSheet: View {
    let page: InfoPage
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    VStack(alignment: .leading, spacing: Spacing.m) {
                        Text(page.summary)
                            .font(.roomyEditorialTitle).foregroundStyle(Color.roomyInk)
                            .fixedSize(horizontal: false, vertical: true)
                        if page != .help {
                            Text(InfoPage.updated).font(.footnote).foregroundStyle(Color.roomyMuted)
                        }
                    }

                    VStack(alignment: .leading, spacing: Spacing.s) {
                        ForEach(page.blocks) { block in
                            if page == .help {
                                FAQRow(block: block)
                            } else {
                                VStack(alignment: .leading, spacing: Spacing.s) {
                                    Text(block.heading).font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                                        .accessibilityAddTraits(.isHeader)
                                    ForEach(block.body, id: \.self) { paragraph in
                                        Text(paragraph).font(.body).foregroundStyle(Color.roomyMuted)
                                            .lineSpacing(3)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                .padding(.bottom, Spacing.m)
                            }
                        }
                    }

                    footer
                }
                .padding(.horizontal, Spacing.l)
                .padding(.top, Spacing.s)
                .padding(.bottom, Spacing.xl)
                // Long lines are hard to read on a wide iPad, so the text stops at a book-like width.
                .readableWidth()
            }
            .scrollIndicators(.hidden)
            .background(Color.roomyCanvas)
            .navigationTitle(page.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(Color.roomyCanvas)
    }

    @ViewBuilder private var footer: some View {
        switch page {
        case .terms:
            Button { openURL(AppLinks.terms) } label: {
                Label("Read Apple's licence agreement", systemImage: "arrow.up.right")
                    .labelStyle(TrailingIconLabelStyle())
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.roomyLink)
        case .help:
            Card {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    Text("Still stuck?").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    Text("Tell us what happened, and we'll help.")
                        .font(.subheadline).foregroundStyle(Color.roomyMuted)
                    PrimaryButton(title: "Contact support", systemImage: "envelope") { openURL(AppLinks.support) }
                }
            }
            .padding(.top, Spacing.s)
        case .privacy:
            EmptyView()
        }
    }
}

/// A question that opens to show its answer.
private struct FAQRow: View {
    let block: InfoPage.Block
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.roomySpring) { open.toggle() }
                Haptics.tick()
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: Spacing.m) {
                    Text(block.heading).font(.body.weight(.medium)).foregroundStyle(Color.roomyInk)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.roomyTertiary)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(Spacing.m)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle(scale: 0.99, haptic: false))
            .accessibilityValue(open ? "Expanded" : "Collapsed")

            if open {
                ForEach(block.body, id: \.self) { paragraph in
                    Text(paragraph).font(.body).foregroundStyle(Color.roomyMuted)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Spacing.m)
                        .padding(.bottom, Spacing.m)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
            .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
    }
}

private struct TrailingIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: Spacing.xs) { configuration.title; configuration.icon }
    }
}
