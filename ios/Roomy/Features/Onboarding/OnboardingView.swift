import SwiftUI

/// Three short pages, then the photo permission. Calm and honest: no fake "your phone is infected" scares.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var page = 0

    private let pages: [(icon: String, title: String, body: String)] = [
        ("sparkles", "Make room for new memories",
         "Roomy finds look-alikes, blurry shots, old screenshots and big videos, and keeps the best of each."),
        ("lock", "Your photos never leave your device",
         "Every scan happens on your device. No accounts, no uploads, no tracking."),
        ("hand.raised", "You stay in charge",
         "Nothing is deleted until you confirm it. Deleted items wait in Recently Deleted for 30 days."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.s) {
                RoomyMark().frame(width: 28, height: 28)
                Text("Roomy").font(.roomyTitle2).foregroundStyle(Color.roomyInk)
                Spacer()
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.m)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    OnboardingPage(icon: pages[i].icon, title: pages[i].title, text: pages[i].body)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            PageDots(count: pages.count, current: page).padding(.bottom, Spacing.l)

            VStack(spacing: Spacing.s) {
                if page < pages.count - 1 {
                    PrimaryButton(title: "Continue") { withAnimation(.roomySpring) { page += 1 } }
                } else {
                    PrimaryButton(title: "Allow photo access", systemImage: "photo.on.rectangle") {
                        Task {
                            await model.requestAccess()
                            model.hasOnboarded = true
                        }
                    }
                    Text("You can pick “Allow full access” to clean everything, or choose only some photos.")
                        .font(.footnote).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
                }
            }
            .readableWidth(Layout.sheetWidth)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.l)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
    }
}

private struct OnboardingPage: View {
    let icon: String
    let title: String
    let text: String
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var appeared = false

    /// The big illustration gives way to the words on a short screen (a phone on its side) or at the
    /// largest text sizes, where there isn't room for both.
    private var showsArt: Bool { verticalSizeClass != .compact && !typeSize.isAccessibilitySize }

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                content
                    .frame(minHeight: geo.size.height)
                    .readableWidth(Layout.sheetWidth)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear { withAnimation(.roomySpring.delay(0.05)) { appeared = true } }
    }

    private var content: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            if showsArt { art }
            VStack(spacing: Spacing.s) {
                Text(title).font(.roomyTitle).foregroundStyle(Color.roomyInk)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(text).font(.body).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, Spacing.s)
            Spacer()
        }
        .padding(.horizontal, Spacing.l)
    }

    private var art: some View {
            ZStack {
                Circle().fill(Color.roomyAccentSoft).frame(width: 200, height: 200)
                Circle().stroke(Color.roomyMint.opacity(0.25), lineWidth: 1).frame(width: 240, height: 240)
                Image(systemName: icon)
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(Color.roomyMint)
                    .symbolEffect(.bounce, value: appeared)
            }
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
            .accessibilityHidden(true)
    }
}

struct PageDots: View {
    let count: Int
    let current: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Color.roomyMint : Color.roomySurface2)
                    .frame(width: i == current ? 22 : 8, height: 8)
            }
        }
        .animation(.roomySpring, value: current)
        .onChange(of: current) { _, _ in Haptics.tick() }
        .accessibilityHidden(true)
    }
}
