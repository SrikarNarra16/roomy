import SwiftUI

/// Roomy's colour tokens (docs/02-brand.md). Each adapts to light and dark mode.
extension Color {
    static let roomyInk = Color(light: 0x101418, dark: 0xF2F5F7)
    static let roomyCanvas = Color(light: 0xF6F8F7, dark: 0x0B0E10)
    static let roomySurface = Color(light: 0xFFFFFF, dark: 0x161A1D)
    static let roomySurface2 = Color(light: 0xEDF1EF, dark: 0x1F2427)
    static let roomyLine = Color(light: 0xDDE3E0, dark: 0x2A3034)
    static let roomyMint = Color(light: 0x18C29C, dark: 0x2EE0B5)
    static let roomySky = Color(light: 0x3D8BFF, dark: 0x6AA8FF)
    static let roomySun = Color(light: 0xFFC83D, dark: 0xFFD46B)
    static let roomyCoral = Color(light: 0xFF6A5B, dark: 0xFF8A7D)
    static let roomyGrape = Color(light: 0x7B5CFF, dark: 0x9D85FF)
    static let roomyMuted = Color(light: 0x6B7680, dark: 0x95A0A9)
    /// Text that sits on mint buttons: always dark ink, for AA contrast in both modes.
    static let roomyOnMint = Color(hex: 0x101418)

    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                           green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

/// Type scale. Display text and numbers use the rounded system design with tabular figures,
/// so sizes don't jump while they count up. Everything scales with Dynamic Type.
extension Font {
    static let roomyHero = Font.system(size: 52, weight: .bold, design: .rounded).monospacedDigit()
    static let roomyTitle = Font.system(.largeTitle, design: .rounded).weight(.bold)
    static let roomyTitle2 = Font.system(.title2, design: .rounded).weight(.bold)
    static let roomyHeadline = Font.system(.headline, design: .rounded)
    static let roomyNumber = Font.system(.title3, design: .rounded).weight(.semibold).monospacedDigit()
}

enum Spacing {
    static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 16, l: CGFloat = 24, xl: CGFloat = 32
    static let corner: CGFloat = 22
}

/// Spring used for cards and the storage ring (stiffness 260, damping 22 from the brand motion spec).
extension Animation {
    static let roomySpring = Animation.interpolatingSpring(stiffness: 260, damping: 22)
}
