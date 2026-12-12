import SwiftUI

/// A practice deck for the introduction: three made-up photos to swipe, so the main gesture is learned
/// before any real photo is on screen. Left clears, right keeps, the same as the real deck.
/// Nothing here touches the photo library. Buttons under the cards do the same for VoiceOver and Switch Control.
struct DemoDeck: View {
    /// Called once, when the last card has gone.
    let onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var cards = DemoPhoto.samples
    @State private var drag: CGSize = .zero
    /// Which way the top card would go if let go now, for the snap haptic as it crosses the line.
    @State private var leaning: DemoPhoto.Choice?
    @State private var cleared = 0
    @State private var kept = 0

    private let threshold: CGFloat = 90
    private let cardSize = CGSize(width: 220, height: 270)

    var body: some View {
        VStack(spacing: Spacing.m) {
            ZStack {
                if cards.isEmpty {
                    finished.transition(.scale(scale: 0.9).combined(with: .opacity))
                }
                ForEach(Array(cards.enumerated().reversed()), id: \.element.id) { index, photo in
                    card(photo, index: index)
                }
            }
            .frame(width: cardSize.width + 40, height: cardSize.height + 24)

            HStack(spacing: Spacing.l) {
                roundButton("Clear", systemImage: "xmark", filled: false) { decide(.clear) }
                roundButton("Keep", systemImage: "checkmark", filled: true) { decide(.keep) }
            }
            .opacity(cards.isEmpty ? 0 : 1)
            .disabled(cards.isEmpty)
        }
        .animation(.roomySpring, value: cards.count)
    }

    @ViewBuilder private func card(_ photo: DemoPhoto, index: Int) -> some View {
        let isTop = index == 0
        DemoPhotoView(photo: photo)
            .frame(width: cardSize.width, height: cardSize.height)
            .overlay(alignment: .topLeading) {
                if isTop { label("Clear", fill: .black.opacity(0.7), foreground: .white, amount: -drag.width / 100) }
            }
            .overlay(alignment: .topTrailing) {
                if isTop { label("Keep", fill: .roomyAccentFill, foreground: .roomyOnAccent, amount: drag.width / 100) }
            }
            // The cards behind sit a little lower and smaller, like a stack.
            .scaleEffect(1 - CGFloat(index) * 0.05)
            .offset(y: CGFloat(index) * 12)
            .offset(isTop ? drag : .zero)
            .rotationEffect(.degrees(isTop && !reduceMotion ? Double(drag.width / 18) : 0))
            .opacity(isTop && reduceMotion ? 1 - min(abs(drag.width) / 300, 0.6) : 1)
            .zIndex(Double(cards.count - index))
            .allowsHitTesting(isTop)
            // High priority, so a sideways swipe on the card moves the card rather than the page.
            .highPriorityGesture(dragGesture, including: isTop ? .all : .subviews)
            .accessibilityHidden(true)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if drag == .zero { Haptics.prepare() }
                withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.86)) { drag = value.translation }
                let now: DemoPhoto.Choice? = value.translation.width < -threshold ? .clear
                    : value.translation.width > threshold ? .keep : nil
                if now != leaning {
                    if now != nil { Haptics.snap() }
                    leaning = now
                }
            }
            .onEnded { value in
                let width = abs(value.translation.width) > threshold ? value.translation.width
                    : (abs(value.predictedEndTranslation.width) > 260 ? value.predictedEndTranslation.width : 0)
                leaning = nil
                if width == 0 {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) { drag = .zero }
                } else {
                    decide(width < 0 ? .clear : .keep)
                }
            }
    }

    private func decide(_ choice: DemoPhoto.Choice) {
        guard !cards.isEmpty else { return }
        switch choice {
        case .clear: Haptics.commit(); cleared += 1
        case .keep: Haptics.tick(); kept += 1
        }
        let direction: CGFloat = choice == .clear ? -1 : 1
        withAnimation(.easeOut(duration: reduceMotion ? 0.01 : 0.22)) {
            drag = CGSize(width: direction * 520, height: drag.height + 30)
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 10 : 220))
            var t = SwiftUI.Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                cards.removeFirst()
                drag = .zero
            }
            if cards.isEmpty {
                Haptics.success()
                onDone()
            }
        }
    }

    private var finished: some View {
        VStack(spacing: Spacing.s) {
            Image(systemName: "checkmark")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.roomyOnAccent)
                .frame(width: 64, height: 64)
                .background(Color.roomyAccentFill, in: Circle())
            Text("That's the swipe")
                .font(.roomyHeadline).foregroundStyle(Color.roomyInk)
            Text("You cleared \(cleared) and kept \(kept). In Roomy, nothing goes until you confirm.")
                .font(.footnote).foregroundStyle(Color.roomyMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 240)
        }
        .accessibilityElement(children: .combine)
    }

    private func label(_ text: String, fill: Color, foreground: Color, amount: CGFloat) -> some View {
        let value = max(0, min(1, amount))
        return Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 34)
            .background(fill, in: Capsule())
            .scaleEffect(0.9 + 0.1 * value)
            .opacity(value)
            .padding(Spacing.m)
    }

    private func roundButton(_ title: String, systemImage: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(filled ? Color.roomyOnButton : Color.roomyInk)
                .frame(width: 56, height: 56)
                .background(filled ? Color.roomyButton : Color.roomySurface, in: Circle())
                .overlay(Circle().strokeBorder(Color.roomyLine, lineWidth: filled ? 0 : Spacing.hairline))
        }
        .buttonStyle(PressableStyle(scale: 0.94, haptic: false))
        .accessibilityLabel(title)
        .accessibilityHint("Practice swipe. No real photos are touched.")
    }
}

/// A made-up photo for the practice deck, drawn with shapes so there's no image file to ship.
struct DemoPhoto: Identifiable, Equatable {
    enum Choice { case clear, keep }
    enum Look: Equatable { case sunset, blurry, screenshot }

    let id: Int
    let tag: String
    let look: Look

    static let samples: [DemoPhoto] = [
        DemoPhoto(id: 0, tag: "Blurry", look: .blurry),
        DemoPhoto(id: 1, tag: "Old screenshot", look: .screenshot),
        DemoPhoto(id: 2, tag: "Best of 4", look: .sunset),
    ]
}

private struct DemoPhotoView: View {
    let photo: DemoPhoto

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        ZStack(alignment: .bottomLeading) {
            switch photo.look {
            case .sunset: scene.overlay { LinearGradient(colors: [.clear, .black.opacity(0.15)], startPoint: .center, endPoint: .bottom) }
            case .blurry: scene.blur(radius: 7).saturation(0.7).brightness(-0.12)
            case .screenshot: screenshot
            }
            Text(photo.tag)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10).frame(height: 26)
                .background(.black.opacity(0.45), in: Capsule())
                .padding(Spacing.m)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
    }

    /// Sky, a low sun and two hills.
    private var scene: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                LinearGradient(colors: [Color(red: 0.98, green: 0.62, blue: 0.47), Color(red: 1.0, green: 0.86, blue: 0.62)],
                               startPoint: .top, endPoint: .bottom)
                Circle().fill(Color(red: 1.0, green: 0.96, blue: 0.86))
                    .frame(width: w * 0.22).position(x: w * 0.68, y: h * 0.42)
                Ellipse().fill(Color(red: 0.31, green: 0.62, blue: 0.47))
                    .frame(width: w * 1.5, height: h * 0.55).position(x: w * 0.25, y: h * 0.95)
                Ellipse().fill(Color(red: 0.16, green: 0.45, blue: 0.36))
                    .frame(width: w * 1.4, height: h * 0.5).position(x: w * 0.9, y: h * 1.02)
            }
        }
    }

    private static let lineWidths: [CGFloat] = [150, 120, 160, 90]

    /// A phone screen: a bar, a block and a few lines of text.
    private var screenshot: some View {
        ZStack(alignment: .top) {
            Color(white: 0.95)
            VStack(alignment: .leading, spacing: 10) {
                Capsule().fill(Color(white: 0.8)).frame(width: 60, height: 8)
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(white: 0.86)).frame(height: 90)
                ForEach(Self.lineWidths.indices, id: \.self) { i in
                    Capsule().fill(Color(white: 0.84)).frame(width: Self.lineWidths[i], height: 8)
                }
            }
            .padding(Spacing.m)
            .padding(.top, Spacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
