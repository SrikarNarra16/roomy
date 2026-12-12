import ActivityKit
import SwiftUI
import WidgetKit

// The scan's Live Activity: a card on the Lock Screen that follows light and dark, and the Dynamic Island
// (compact, minimal and expanded), which is always dark. Tapping either opens Roomy's home screen.

struct ScanActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ScanActivityAttributes.self) { context in
            ScanLockScreenView(state: context.state, startedAt: context.attributes.startedAt, stale: context.isStale)
                .activityBackgroundTint(Color.roomySurface)
                .activitySystemActionForegroundColor(Color.roomyInk)
                .widgetURL(RoomyLink.home.url)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    ScanRing(state: state, size: 44, line: 5, tint: Island.mint, track: Island.track, label: .percent)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(ScanActivityAttributes.bytes(state.foundBytes))
                            .font(.system(.title3, design: .rounded).weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(state.foundBytes > 0 ? Island.mint : Island.muted)
                            .contentTransition(.numericText(value: Double(state.foundBytes)))
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(state.isDone ? "to free" : "found so far")
                            .font(.caption2).foregroundStyle(Island.muted)
                    }
                    .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(state.isDone ? "Scan finished" : "Scanning your photos")
                        .font(.system(.subheadline, design: .serif).weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    IslandBottom(state: state, startedAt: context.attributes.startedAt, stale: context.isStale)
                }
            } compactLeading: {
                ScanRing(state: state, size: 18, line: 2.5, tint: Island.mint, track: Island.track, label: .none)
                    .padding(.leading, 2)
            } compactTrailing: {
                Text(state.isDone ? ScanActivityAttributes.bytes(state.foundBytes) : "\(state.percent)%")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Island.mint)
                    .contentTransition(.numericText(value: state.fraction))
                    .lineLimit(1)
                    .frame(maxWidth: 64)
            } minimal: {
                ScanRing(state: state, size: 18, line: 2.5, tint: Island.mint, track: Island.track, label: .none)
            }
            .widgetURL(RoomyLink.home.url)
            .keylineTint(Island.mint)
        }
    }
}

/// The Dynamic Island is always black, so it uses fixed colours rather than the light and dark theme.
private enum Island {
    static let mint = Color(red: 0x4F / 255, green: 0xD6 / 255, blue: 0xAE / 255)
    static let track = Color.white.opacity(0.18)
    static let muted = Color.white.opacity(0.6)
}

private struct IslandBottom: View {
    let state: ScanActivityAttributes.ContentState
    let startedAt: Date
    let stale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if state.isDone {
                HStack {
                    Text(state.stageLine).font(.caption).foregroundStyle(Island.muted).lineLimit(1)
                    Spacer(minLength: 8)
                    if state.foundBytes > 0 {
                        Link(destination: RoomyLink.home.url) {
                            Text("Review")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 14).padding(.vertical, 6)
                                .background(Island.mint, in: Capsule())
                        }
                    }
                }
            } else {
                ProgressView(value: state.fraction)
                    .tint(Island.mint)
                HStack {
                    Text(stale ? "Paused. Open Roomy to finish." : state.stageLine)
                        .font(.caption).foregroundStyle(Island.muted).lineLimit(1)
                    Spacer(minLength: 8)
                    if !stale {
                        Text(timerInterval: startedAt...Date.distantFuture, countsDown: false)
                            .font(.caption.monospacedDigit()).foregroundStyle(Island.muted)
                            .multilineTextAlignment(.trailing)
                            .frame(maxWidth: 56, alignment: .trailing)
                    }
                }
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }
}

/// The Lock Screen card. Follows the system's light or dark look.
struct ScanLockScreenView: View {
    let state: ScanActivityAttributes.ContentState
    let startedAt: Date
    let stale: Bool

    var body: some View {
        HStack(spacing: 14) {
            ScanRing(state: state, size: 54, line: 5, tint: .roomyMint, track: .roomyLine, label: .percent)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Roomy")
                        .font(.system(.caption, design: .serif).weight(.semibold))
                        .foregroundStyle(Color.roomyMuted)
                    Spacer(minLength: 8)
                    if !state.isDone, state.foundBytes > 0 {
                        Text("\(ScanActivityAttributes.bytes(state.foundBytes)) found so far")
                            .font(.caption2.weight(.medium)).monospacedDigit()
                            .foregroundStyle(Color.roomyMint)
                            .contentTransition(.numericText(value: Double(state.foundBytes)))
                    }
                }
                Text(state.headline)
                    .font(.system(.headline, design: .serif))
                    .foregroundStyle(Color.roomyInk)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Text(subline)
                    .font(.caption)
                    .foregroundStyle(Color.roomyMuted)
                    .lineLimit(1)
            }
        }
        .padding(16)
    }

    private var subline: String {
        if state.isDone { return state.foundBytes > 0 ? "\(state.stageLine). Tap to review." : state.stageLine }
        return stale ? "Paused. Open Roomy to finish the scan." : state.stageLine
    }
}

/// A progress ring like the one on Roomy's home screen. A tick when the scan is done.
struct ScanRing: View {
    /// What sits in the middle of the ring while the scan runs.
    enum Center { case none, percent }

    let state: ScanActivityAttributes.ContentState
    let size: CGFloat
    let line: CGFloat
    let tint: Color
    let track: Color
    let label: Center

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: line)
            Circle()
                .trim(from: 0, to: state.isDone ? 1 : max(0.04, min(state.fraction, 1)))
                .stroke(tint, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            if state.isDone {
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.34, weight: .bold))
                    .foregroundStyle(tint)
            } else if label == .percent {
                Text("\(state.percent)")
                    .font(.system(size: size * 0.3, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .contentTransition(.numericText(value: state.fraction))
            }
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel(state.isDone ? "Scan finished" : "Scan \(state.percent) percent done")
    }
}

#Preview("Lock Screen", as: .content, using: ScanActivityAttributes(startedAt: .now)) {
    ScanActivityWidget()
} contentStates: {
    ScanActivityAttributes.ContentState(stage: .analysing, fraction: 0.42, foundBytes: 1_200_000_000)
    ScanActivityAttributes.ContentState(stage: .done, fraction: 1, foundBytes: 3_400_000_000, items: 12_480)
}

#Preview("Island expanded", as: .dynamicIsland(.expanded), using: ScanActivityAttributes(startedAt: .now)) {
    ScanActivityWidget()
} contentStates: {
    ScanActivityAttributes.ContentState(stage: .analysing, fraction: 0.42, foundBytes: 1_200_000_000)
    ScanActivityAttributes.ContentState(stage: .done, fraction: 1, foundBytes: 3_400_000_000, items: 12_480)
}

#Preview("Island compact", as: .dynamicIsland(.compact), using: ScanActivityAttributes(startedAt: .now)) {
    ScanActivityWidget()
} contentStates: {
    ScanActivityAttributes.ContentState(stage: .grouping, fraction: 0.78, foundBytes: 2_100_000_000)
}

#Preview("Island minimal", as: .dynamicIsland(.minimal), using: ScanActivityAttributes(startedAt: .now)) {
    ScanActivityWidget()
} contentStates: {
    ScanActivityAttributes.ContentState(stage: .reading, fraction: 0.12, foundBytes: 0)
}
