import SwiftUI

/// Three short pages, then the photo permission. Calm and honest: no fake "your phone is infected" scares.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var page = 0

    private let pages: [(icon: String, tint: Color, title: String, body: String)] = [
        ("sparkles", .roomyMint, "Make room for new memories",
         "Roomy finds look-alikes, blurry shots, old screenshots and big videos, and keeps the best of each."),
        ("lock.shield", .roomySky, "Your photos never leave your iPhone",
         "Every scan happens on your phone. No accounts, no uploads, no tracking."),
        ("hand.raised", .roomySun, "You stay in charge",
         "Nothing is deleted until you confirm it. Deleted items wait in Recently Deleted for 30 days."),
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                RoomyMark().frame(width: 32)
                Text("Roomy").font(.roomyHeadline)
                Spacer()
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.m)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { i in
                    OnboardingPage(icon: pages[i].icon, tint: pages[i].tint, title: pages[i].title, text: pages[i].body)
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
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.l)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
    }
}

private struct OnboardingPage: View {
    let icon: String
    let tint: Color
    let title: String
    let text: String
    @State private var appeared = false

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            ZStack {
                Circle().fill(tint.opacity(0.14)).frame(width: 220, height: 220)
                Circle().fill(tint.opacity(0.22)).frame(width: 150, height: 150)
                Image(systemName: icon)
                    .font(.system(size: 64, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                    .symbolEffect(.bounce, value: appeared)
            }
            .scaleEffect(appeared ? 1 : 0.85)
            .opacity(appeared ? 1 : 0)
            Text(title).font(.roomyTitle).multilineTextAlignment(.center)
            Text(text).font(.body).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
                .padding(.horizontal, Spacing.m)
            Spacer()
        }
        .padding(.horizontal, Spacing.l)
        .onAppear { withAnimation(.roomySpring.delay(0.05)) { appeared = true } }
    }
}

struct PageDots: View {
    let count: Int
    let current: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Color.roomyInk : Color.roomyLine)
                    .frame(width: i == current ? 22 : 8, height: 8)
            }
        }
        .animation(.roomySpring, value: current)
        .accessibilityHidden(true)
    }
}
