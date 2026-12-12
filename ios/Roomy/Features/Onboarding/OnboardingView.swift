import SwiftUI

/// The first-launch introduction, shown once after install:
/// a short splash, three pages on what Roomy does, a practice swipe, the photo permission,
/// and the plans, where the yearly plan carries the App Store free trial.
/// Every step can be skipped: Skip jumps to the permission, and the plans have "Not now".
/// Calm and honest: no fake "your phone is infected" scares.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showSplash = true
    @State private var page = 0
    @State private var showPlans = false
    @State private var practiced = false
    @State private var asking = false
    @State private var finished = false

    private let intro: [(title: String, body: String)] = [
        ("Find room in seconds",
         "Roomy spots look-alikes, blurry shots, old screenshots and big videos, keeps the best of each, and shrinks videos you want to keep."),
        ("Your photos never leave your device",
         "Every scan happens on your device. No accounts, no uploads, no tracking."),
        ("You stay in charge",
         "Nothing is deleted until you confirm it. Deleted items wait in Recently Deleted for 30 days."),
    ]

    private var demoPage: Int { intro.count }
    private var accessPage: Int { intro.count + 1 }
    private var pageCount: Int { intro.count + 2 }
    private var showsArt: Bool { verticalSizeClass != .compact && !typeSize.isAccessibilitySize }

    var body: some View {
        ZStack {
            if showPlans {
                PaywallView(onClose: finish)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                tour.transition(.opacity)
            }
            if showSplash {
                SplashView(onFinish: endSplash)
                    .transition(.opacity.combined(with: .scale(scale: 1.04)))
                    .zIndex(1)
            }
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
    }

    private var tour: some View {
        VStack(spacing: 0) {
            HStack {
                RoomyWordmark()
                Spacer()
                if page < accessPage {
                    Button("Skip") {
                        Haptics.tick()
                        withAnimation(.roomySpring) { page = accessPage }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.roomyMuted)
                    .frame(minWidth: 44, minHeight: 44)
                    .transition(.opacity)
                    .accessibilityHint("Goes straight to the photo permission")
                }
            }
            .padding(.horizontal, Spacing.l)
            .padding(.top, Spacing.s)
            .animation(.roomySnappy, value: page)

            TabView(selection: $page) {
                ForEach(intro.indices, id: \.self) { i in
                    OnboardingPage(title: intro[i].title, text: intro[i].body) {
                        if showsArt { OnboardingArt(page: i, playing: page == i && !showSplash) }
                    }
                    .tag(i)
                }
                OnboardingPage(title: "Try the swipe",
                               text: "Swipe the top photo. Left clears it, right keeps it. These are practice photos, not yours.") {
                    DemoDeck { practiced = true }
                }
                .tag(demoPage)
                OnboardingPage(title: "One last thing",
                               text: "Roomy needs to see your photos to find room. You can allow full access to clean everything, or choose only some.") {
                    if showsArt { AccessArt() }
                }
                .tag(accessPage)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            VStack(alignment: .leading, spacing: Spacing.m) {
                PageDots(count: pageCount, current: page)
                if page < accessPage {
                    PrimaryButton(title: page == demoPage && practiced ? "Next" : "Continue") {
                        withAnimation(.roomySpring) { page += 1 }
                    }
                } else {
                    PrimaryButton(title: "Allow photo access") { allowAccess() }
                        .disabled(asking)
                }
            }
            .readableWidth(Layout.sheetWidth)
            .padding(.horizontal, Spacing.l)
            .padding(.bottom, Spacing.l)
        }
    }

    private func endSplash() {
        guard showSplash else { return }
        withAnimation(.easeInOut(duration: 0.45)) { showSplash = false }
    }

    /// Asks for the photos, then shows the plans. Someone who already has Pro (a family member's plan,
    /// or a reinstall) or who said no to photos goes straight on.
    private func allowAccess() {
        asking = true
        Task {
            await model.requestAccess()
            asking = false
            let canClean = model.access == .full || model.access == .limited
            if canClean && !model.isPro {
                withAnimation(.roomySpring) { showPlans = true }
            } else {
                finish()
            }
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        model.hasOnboarded = true
    }
}

/// One page of the introduction: a picture, then a serif title and a line of text.
private struct OnboardingPage<Art: View>: View {
    let title: String
    let text: String
    @ViewBuilder let art: () -> Art

    var body: some View {
        GeometryReader { geo in
            ScrollView {
                content
                    .frame(minHeight: geo.size.height)
                    .readableWidth(Layout.sheetWidth)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Spacing.l) {
            Spacer(minLength: Spacing.m)
            art().frame(maxWidth: .infinity)
            Spacer(minLength: Spacing.m)
            VStack(alignment: .leading, spacing: Spacing.s) {
                Text(title).font(.roomyEditorial).foregroundStyle(Color.roomyInk)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text(text).font(.body).foregroundStyle(Color.roomyMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.m)
    }
}

/// The permission page's picture: a stack of photos with the mark on top.
private struct AccessArt: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fanned = false

    var body: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.roomyInk.opacity([0.06, 0.09, 0.12][i]))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
                    .frame(width: 120, height: 150)
                    .rotationEffect(.degrees(fanned ? Double(i - 1) * 9 : 0))
                    .offset(x: fanned ? CGFloat(i - 1) * 34 : 0)
            }
            RoomyMark()
                .frame(width: 44, height: 44)
                .padding(14)
                .background(Color.roomySurface, in: Circle())
                .overlay(Circle().strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
                .offset(y: 70)
        }
        .frame(height: 230)
        .accessibilityHidden(true)
        .onAppear {
            if reduceMotion { fanned = true; return }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.75).delay(0.2)) { fanned = true }
        }
    }
}

/// A small drawing for each page, made of plain tiles that stand for photos.
/// Page 1: three look-alikes lift out of the grid and leave room behind.
/// Page 2: the grid sits inside the outline of a phone, with a lock.
/// Page 3: two photos are picked, and nothing happens until the button is pressed.
private struct OnboardingArt: View {
    let page: Int
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var done = false

    private let columns = 4, rows = 3
    private let tile: CGFloat = 50, gap: CGFloat = 8
    private let extras: Set<Int> = [1, 6, 11]
    private let picked: Set<Int> = [2, 9]

    var body: some View {
        ZStack {
            grid
            if page == 1 { device }
        }
        .frame(height: 230)
        .accessibilityHidden(true)
        .onChange(of: playing, initial: true) { _, now in
            guard now else { done = false; return }
            if reduceMotion { done = true; return }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.85).delay(0.35)) { done = true }
        }
    }

    private var grid: some View {
        VStack(spacing: gap) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: gap) {
                    ForEach(0..<columns, id: \.self) { c in cell(r * columns + c) }
                }
            }
            if page == 2 {
                Text("Delete 2")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.roomyOnButton)
                    .padding(.horizontal, 14).frame(height: 28)
                    .background(Color.roomyButton, in: Capsule())
                    .padding(.top, Spacing.s)
                    .opacity(done ? 1 : 0)
            }
        }
    }

    @ViewBuilder private func cell(_ i: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        ZStack {
            // Dashed outline where a look-alike used to be: the room that was made.
            if page == 0 && extras.contains(i) {
                shape.strokeBorder(Color.roomyTertiary, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
            shape.fill(tone(i))
                .overlay(alignment: .topTrailing) {
                    if page == 2 && picked.contains(i) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 8, weight: .bold)).foregroundStyle(Color.roomyOnAccent)
                            .frame(width: 16, height: 16)
                            .background(Color.roomyAccentFill, in: Circle())
                            .padding(4)
                            .scaleEffect(done ? 1 : 0.2).opacity(done ? 1 : 0)
                    }
                }
                .scaleEffect(page == 0 && extras.contains(i) && done ? 0.4 : 1)
                .opacity(page == 0 && extras.contains(i) && done ? 0 : 1)
        }
        .frame(width: tile, height: tile)
    }

    /// Soft, uneven greys, like a page of photos seen from across a room.
    private func tone(_ i: Int) -> Color {
        let steps: [Double] = [0.07, 0.12, 0.05, 0.1, 0.14, 0.06, 0.09, 0.11, 0.04, 0.13, 0.08, 0.1]
        if page == 0 && extras.contains(i) { return Color.roomyMint.opacity(0.55) }
        return Color.roomyInk.opacity(steps[i % steps.count])
    }

    private var device: some View {
        let width = CGFloat(columns) * tile + CGFloat(columns - 1) * gap + 36
        let height = CGFloat(rows) * tile + CGFloat(rows - 1) * gap + 64
        return RoundedRectangle(cornerRadius: 30, style: .continuous)
            .strokeBorder(Color.roomyInk.opacity(0.35), lineWidth: 1.5)
            .frame(width: width, height: height)
            .overlay(alignment: .bottom) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.roomyOnButton)
                    .frame(width: 26, height: 26)
                    .background(Color.roomyButton, in: Circle())
                    .offset(y: 13)
                    .scaleEffect(done ? 1 : 0.6).opacity(done ? 1 : 0)
            }
    }
}

struct PageDots: View {
    let count: Int
    let current: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Color.roomyInk : Color.roomyTertiary.opacity(0.5))
                    .frame(width: i == current ? 18 : 6, height: 6)
            }
        }
        .animation(.roomySpring, value: current)
        .onChange(of: current) { _, _ in Haptics.tick() }
        .accessibilityHidden(true)
    }
}
