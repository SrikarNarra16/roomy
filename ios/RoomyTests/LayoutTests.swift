import SwiftUI
import XCTest
@testable import Roomy

/// Column counts for the photo grids at the sizes people really use. Widths are the space the grid gets
/// after the 16-point margins on each side.
final class LayoutTests: XCTestCase {
    private let spacing = Spacing.xs

    private func columns(_ width: CGFloat, _ sizeClass: UserInterfaceSizeClass) -> Int {
        Layout.photoColumnCount(width: width, sizeClass: sizeClass, spacing: spacing)
    }

    func testEveryIPhoneShowsThreeAcrossInPortrait() {
        XCTAssertEqual(columns(320 - 32, .compact), 3, "iPhone SE")
        XCTAssertEqual(columns(375 - 32, .compact), 3, "iPhone mini")
        XCTAssertEqual(columns(393 - 32, .compact), 3, "iPhone 16")
        XCTAssertEqual(columns(402 - 32, .compact), 3, "iPhone 17 Pro")
        XCTAssertEqual(columns(440 - 32, .compact), 3, "iPhone Pro Max")
    }

    func testLandscapeAndIPadUseMoreColumns() {
        XCTAssertGreaterThanOrEqual(columns(700, .compact), 5, "iPhone on its side")
        XCTAssertGreaterThanOrEqual(columns(934, .regular), 6, "iPad 13-inch, beside the sidebar")
        XCTAssertGreaterThanOrEqual(columns(560, .regular), 3, "iPad 11-inch portrait, beside the sidebar")
        XCTAssertLessThanOrEqual(columns(2400, .regular), 10, "Stage Manager on a big display")
    }

    func testNarrowWindowsNeverDropBelowThree() {
        XCTAssertEqual(columns(0, .compact), 3, "before layout")
        XCTAssertEqual(columns(288, .compact), 3, "Slide Over")
        XCTAssertEqual(columns(200, .regular), 3, "a very narrow Stage Manager window")
    }

    func testCellsStayAReasonableSize() {
        for width in stride(from: CGFloat(288), through: 1400, by: 37) {
            for sizeClass in [UserInterfaceSizeClass.compact, .regular] {
                let n = CGFloat(columns(width, sizeClass))
                let cell = (width - spacing * (n - 1)) / n
                XCTAssertGreaterThanOrEqual(cell, 88, "cells too small at \(width) \(sizeClass)")
                XCTAssertLessThanOrEqual(cell, 290, "cells too big at \(width) \(sizeClass)")
            }
        }
    }

    func testHomeTiles() {
        XCTAssertEqual(Layout.tileColumns(accessibilityText: false).count, 2)
        XCTAssertEqual(Layout.tileColumns(accessibilityText: true).count, 1)
    }
}
