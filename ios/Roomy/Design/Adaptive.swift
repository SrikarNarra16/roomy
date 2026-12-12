import SwiftUI
import UIKit

/// Size rules for every screen. Nothing in Roomy uses a fixed screen width: layouts follow the size class and
/// the space they're given, so iPhone SE, Pro Max, iPad, Split View, Slide Over, Stage Manager and any new
/// screen shape all get a sensible layout.
enum Layout {
    /// Text and forms stop growing here, so lines stay readable on a wide iPad window.
    static let readableWidth: CGFloat = 640
    /// The swipe deck stays a hand-sized card on big screens.
    static let deckWidth: CGFloat = 560
    /// Sheets like the paywall and the done screen.
    static let sheetWidth: CGFloat = 520

    /// Photo grids aim for cells about this wide, and never drop below three across.
    static func photoCellTarget(_ sizeClass: UserInterfaceSizeClass?) -> CGFloat {
        sizeClass == .regular ? 140 : 110
    }

    /// How many photo cells fit across `width`. Three on every iPhone in portrait (SE to Pro Max, like Photos),
    /// five or six in landscape, and four to eight on iPad depending on the window.
    static func photoColumnCount(width: CGFloat, sizeClass: UserInterfaceSizeClass?, spacing: CGFloat) -> Int {
        guard width > 0 else { return 3 }
        let target = photoCellTarget(sizeClass)
        return min(10, max(3, Int((width + spacing) / (target + spacing))))
    }

    /// Pile tiles on the home screen: two across, one at the largest text sizes. The home list is never wider
    /// than a phone or the iPad sidebar, so this doesn't need the width.
    static func tileColumns(accessibilityText: Bool) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: Spacing.m, alignment: .top), count: accessibilityText ? 1 : 2)
    }
}

/// A photo grid that picks its column count from the width it's given, so it fills an iPhone, an iPad window
/// in any Split View size, or a Stage Manager window of any shape.
struct PhotoGrid<Content: View>: View {
    var spacing: CGFloat = Spacing.xs
    @ViewBuilder var content: () -> Content
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var width: CGFloat = 0

    var body: some View {
        let count = Layout.photoColumnCount(width: width, sizeClass: sizeClass, spacing: spacing)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: count),
                  spacing: spacing, content: content)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

extension View {
    /// On iPad, shows a sheet as a large page instead of the small form sheet, so wide content like the
    /// storage view has room. iPhone sheets don't change. Before iOS 18 the system size stays.
    @ViewBuilder func pageSizedOnPad() -> some View {
        if #available(iOS 18.0, *) {
            presentationSizing(.page)
        } else {
            self
        }
    }

    /// Centres the view and stops it growing past `maxWidth`.
    func readableWidth(_ maxWidth: CGFloat = Layout.readableWidth) -> some View {
        frame(maxWidth: maxWidth).frame(maxWidth: .infinity)
    }
}

/// The word for the device Roomy is running on, for copy like "Everything stays on your iPhone".
enum Device {
    @MainActor static var name: String {
        if ProcessInfo.processInfo.isiOSAppOnMac { return "Mac" }
        return UIDevice.current.userInterfaceIdiom == .pad ? "iPad" : "iPhone"
    }
}
