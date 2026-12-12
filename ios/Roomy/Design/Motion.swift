import SwiftUI

// MARK: - Motion
//
// One set of springs for the whole app:
// - `roomySpring` for layout changes and presses,
// - `roomyEntrance` for things arriving on screen,
// - `roomySnappy` for small state flips like ticks.
// Every effect here checks Reduce Motion and falls back to a plain fade or no movement.

extension Animation {
    static let roomyEntrance = Animation.spring(response: 0.55, dampingFraction: 0.86)
    static let roomySnappy = Animation.spring(response: 0.28, dampingFraction: 0.82)
}

/// The first time a screen appears, its sections fade in from top to bottom with a few points of lift.
/// Kept small on purpose: it should feel like the page settling, not like cards flying in.
struct StaggeredAppear: ViewModifier {
    let index: Int
    @Binding var visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : 6)
            .animation(reduceMotion ? .easeOut(duration: 0.2)
                       : .easeOut(duration: 0.4).delay(Double(min(index, 8)) * 0.03), value: visible)
    }
}

extension View {
    func staggered(_ index: Int, visible: Binding<Bool>) -> some View {
        modifier(StaggeredAppear(index: index, visible: visible))
    }

    /// The source of a zoom transition: the tile you tap grows into the screen it opens (iOS 18 and later).
    @ViewBuilder func zoomSource(_ id: some Hashable, in namespace: Namespace.ID) -> some View {
        if #available(iOS 18.0, *) {
            matchedTransitionSource(id: id, in: namespace) { $0.clipShape(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)) }
        } else {
            self
        }
    }

    /// The destination of a zoom transition.
    /// Pass `enabled: false` where the source sits in another column (the iPad sidebar), so it slides in normally.
    @ViewBuilder func zoomDestination(_ id: some Hashable, in namespace: Namespace.ID, enabled: Bool = true) -> some View {
        if #available(iOS 18.0, *), enabled {
            navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            self
        }
    }
}

// MARK: - Status bar blur

/// A soft frosted band behind the clock and battery, fading out at its lower edge like Photos and Music.
/// It only shows once content has scrolled up under the status bar, so the top of a screen at rest stays
/// perfectly clear. It fades in and out with the scroll.
struct StatusBarBlur: View {
    /// True once content sits under the status bar.
    var visible: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: 0.6),
                                           .init(color: .black.opacity(0), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .frame(height: geo.safeAreaInsets.top + 18)
                .ignoresSafeArea(edges: .top)
        }
        .opacity(visible ? 1 : 0)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: visible)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Reads how far a scroll view has moved, for headers that collapse as you scroll.
struct ScrollOffsetKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

extension View {
    /// Put on the first view inside a scroll view to report its offset in `space`.
    func reportsScrollOffset(in space: String) -> some View {
        background {
            GeometryReader { geo in
                Color.clear.preference(key: ScrollOffsetKey.self, value: geo.frame(in: .named(space)).minY)
            }
        }
    }
}
