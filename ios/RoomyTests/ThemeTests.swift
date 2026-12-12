import SwiftUI
import UIKit
import XCTest
@testable import Roomy

/// Every pair of colours that carries words must pass WCAG AA (4.5:1) in both light and dark,
/// and the graphics that carry meaning must pass 3:1. Resolves the real tokens, so a change to Theme.swift is caught.
final class ThemeTests: XCTestCase {
    private func resolved(_ color: Color, _ style: UIUserInterfaceStyle) -> UIColor {
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    }

    private func luminance(_ color: UIColor) -> Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        func channel(_ v: CGFloat) -> Double {
            let v = Double(v)
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(r) + 0.7152 * channel(g) + 0.0722 * channel(b)
    }

    private func contrast(_ a: Color, _ b: Color, _ style: UIUserInterfaceStyle) -> Double {
        let la = luminance(resolved(a, style)), lb = luminance(resolved(b, style))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private let text: [(String, Color, Color)] = [
        ("ink on canvas", .roomyInk, .roomyCanvas),
        ("ink on surface", .roomyInk, .roomySurface),
        ("ink on fill", .roomyInk, .roomySurface2),
        ("secondary on canvas", .roomyMuted, .roomyCanvas),
        ("secondary on surface", .roomyMuted, .roomySurface),
        ("secondary on fill", .roomyMuted, .roomySurface2),
        ("link on canvas", .roomyLink, .roomyCanvas),
        ("link on surface", .roomyLink, .roomySurface),
        ("button label", .roomyOnButton, .roomyButton),
        ("tick on accent", .roomyOnAccent, .roomyAccentFill),
        ("white on danger", .white, .roomyDanger),
    ]

    func testTextPassesAAInBothThemes() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            for (name, fg, bg) in text {
                let ratio = contrast(fg, bg, style)
                XCTAssertGreaterThanOrEqual(ratio, 4.5, "\(name) in \(style == .dark ? "dark" : "light") is \(ratio):1")
            }
        }
    }

    func testMintGraphicsPass3To1() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertGreaterThanOrEqual(contrast(.roomyMint, .roomyCanvas, style), 3)
            XCTAssertGreaterThanOrEqual(contrast(.roomyMint, .roomySurface, style), 3)
        }
    }

    func testLightAndDarkReallyDiffer() {
        for color in [Color.roomyInk, .roomyCanvas, .roomySurface, .roomyButton] {
            XCTAssertNotEqual(resolved(color, .light), resolved(color, .dark))
        }
    }

    func testAppearanceMapsToWindowStyles() {
        XCTAssertEqual(Appearance.system.interfaceStyle, .unspecified)
        XCTAssertEqual(Appearance.light.interfaceStyle, .light)
        XCTAssertEqual(Appearance.dark.interfaceStyle, .dark)
        XCTAssertEqual(Appearance(rawValue: "dark"), .dark)
    }
}
