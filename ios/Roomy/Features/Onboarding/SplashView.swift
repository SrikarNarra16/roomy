import SwiftUI

/// The first thing someone sees after installing Roomy, once only: the app icon's green fills the screen,
/// the storage ring draws itself, the freed slice pops out of it, and the name settles underneath.
/// About 1.8 seconds, with three light taps that follow the motion. A tap anywhere skips it.
/// With Reduce Motion it shows the finished mark for a moment and fades.
struct SplashView: View {
    let onFinish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var markSize: CGFloat = 112

    @State private var ring: CGFloat = 0
    @State private var sliceShown = false
    @State private var lifted = false
    @State private var glow = false
    @State private var wordShown = false

    /// The app icon's colours, the same in light and dark, so the splash reads as the icon opening up.
    private static let top = Color(red: 16 / 255, green: 150 / 255, blue: 118 / 255)
    private static let bottom = Color(red: 8 / 255, green: 112 / 255, blue: 88 / 255)
    private static let slice = Color(red: 176 / 255, green: 245 / 255, blue: 222 / 255)

    var body: some View {
        ZStack {
            LinearGradient(colors: [Self.top, Self.bottom], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            // A soft light that breathes out from behind the mark as it draws.
            Circle()
                .fill(RadialGradient(colors: [.white.opacity(0.18), .white.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: markSize * 1.4))
                .frame(width: markSize * 2.8, height: markSize * 2.8)
                .scaleEffect(glow ? 1 : 0.5)
                .opacity(glow ? 1 : 0)

            VStack(spacing: Spacing.l) {
                mark
                Text("Roomy")
                    .font(.system(.largeTitle, design: .serif).weight(.semibold))
                    .foregroundStyle(.white)
                    .opacity(wordShown ? 1 : 0)
                    .offset(y: wordShown ? 0 : 10)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onFinish() }
        .statusBarHidden(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Roomy")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Double-tap to continue")
        .task { await play() }
    }

    private var mark: some View {
        let style = StrokeStyle(lineWidth: markSize * RoomyMarkArc.stroke, lineCap: .round, lineJoin: .round)
        return ZStack {
            RoomyMarkArc(start: 14, end: 262, lift: 0)
                .trim(from: 0, to: ring)
                .stroke(.white, style: style)
            RoomyMarkArc(start: -72, end: -12, lift: lifted ? RoomyMarkArc.liftAmount : 0)
                .stroke(Self.slice, style: style)
                .scaleEffect(sliceShown ? 1 : 0.4)
                .opacity(sliceShown ? 1 : 0)
        }
        .frame(width: markSize, height: markSize)
    }

    private func play() async {
        if reduceMotion {
            ring = 1; sliceShown = true; lifted = true; wordShown = true; glow = true
            try? await Task.sleep(for: .milliseconds(900))
            onFinish()
            return
        }
        Haptics.prepare()
        try? await Task.sleep(for: .milliseconds(150))
        // The ring draws round, with a soft tap as it starts.
        Haptics.press()
        withAnimation(.easeInOut(duration: 0.7)) { ring = 1; glow = true }
        try? await Task.sleep(for: .milliseconds(620))
        // The slice pops in, then lifts out of the ring: a firmer tap, like something clicking free.
        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { sliceShown = true }
        try? await Task.sleep(for: .milliseconds(160))
        Haptics.snap()
        withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) { lifted = true }
        try? await Task.sleep(for: .milliseconds(220))
        // The name settles in with a last light tap.
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { wordShown = true }
        Haptics.commit()
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        onFinish()
    }
}
