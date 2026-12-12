import SwiftUI

// The scanning look: a mint comet that circles the storage ring, and a hairline progress bar with a soft light
// passing along it. Both stay still when Reduce Motion is on, and neither is read out by VoiceOver.

/// A short mint arc that circles a ring while Roomy scans, fading out towards its tail.
struct ScanSweep: View {
    var lineWidth: CGFloat = 7
    /// Seconds for one turn.
    var period: Double = 1.8
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let turn = t.truncatingRemainder(dividingBy: period) / period
                Circle()
                    .trim(from: 0, to: 0.24)
                    .stroke(
                        AngularGradient(colors: [Color.roomyMint.opacity(0), Color.roomyMint],
                                        center: .center, startAngle: .degrees(0), endAngle: .degrees(0.24 * 360)),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(turn * 360 - 90))
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
    }
}

/// A slim mint bar that fills as the scan goes, with a soft light gliding along the filled part.
struct ScanProgressBar: View {
    var fraction: Double
    var height: CGFloat = 4
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let filled = max(geo.size.width * min(max(fraction, 0), 1), height)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.roomySurface2)
                Capsule().fill(Color.roomyMint)
                    .frame(width: filled)
                    .overlay(alignment: .leading) {
                        if !reduceMotion { Glint(width: filled) }
                    }
                    .clipShape(Capsule())
                    .animation(reduceMotion ? nil : .spring(response: 0.6, dampingFraction: 0.9), value: fraction)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Scan progress")
        .accessibilityValue("\(Int((min(max(fraction, 0), 1) * 100).rounded())) percent")
    }

    private struct Glint: View {
        let width: CGFloat
        private let glintWidth: CGFloat = 72
        private let period = 1.6

        var body: some View {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                let phase = t.truncatingRemainder(dividingBy: period) / period
                LinearGradient(colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: glintWidth)
                    .offset(x: -glintWidth + (width + glintWidth) * phase)
            }
            .allowsHitTesting(false)
        }
    }
}

/// The three steps of a scan as small dots that fill in mint as each one finishes.
struct ScanSteps: View {
    /// 0 reading, 1 checking, 2 grouping, 3 done.
    var step: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                Capsule()
                    .fill(i < step ? Color.roomyMint : (i == step ? Color.roomyMint.opacity(0.45) : Color.roomySurface2))
                    .frame(width: i == step ? 18 : 6, height: 6)
            }
        }
        .animation(reduceMotion ? nil : .roomySnappy, value: step)
        .accessibilityHidden(true)
    }
}
