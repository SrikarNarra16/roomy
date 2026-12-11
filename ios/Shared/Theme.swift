import SwiftUI

// MARK: - Colour
//
// One accent, one neutral scale, one destructive colour. Nothing else.
//
// - Accent (`roomyMint`): the brand mint, for the logo, icons, ticks and the storage ring.
// - Link (`roomyLink`): the same accent, deep enough for text and the app tint.
// - Accent fill (`roomyAccentFill`): a deeper emerald behind white button text, so labels pass WCAG AA (4.96:1).
// - Neutrals: canvas, surface, fill, line, and three text levels.
// - Danger (`roomyDanger`): only on the final Delete button. White text on it is 4.54:1.
//
// Contrast, light mode: ink on white 18.5:1, secondary text 5.2:1 or more, link text 4.96:1 on white,
// white on the button fill 4.96:1, white on danger 4.54:1, icon tiles 4.3:1. Dark mode text is 6.8:1 or more.

extension Color {
    // Accent
    static let roomyMint = Color(light: 0x0E9B7B, dark: 0x2EE0B5)
    static let roomyAccentFill = Color(light: 0x0A7F64, dark: 0x2EE0B5)
    static let roomyOnAccent = Color(light: 0xFFFFFF, dark: 0x04241C)
    static let roomyAccentSoft = Color(light: 0xE2F4EE, dark: 0x123129)
    /// Accent for text: links, small labels and the app tint. Deeper than `roomyMint` so it reads at 4.9:1 on white.
    static let roomyLink = Color(light: 0x0A7F64, dark: 0x2EE0B5)

    // Neutrals
    static let roomyInk = Color(light: 0x101418, dark: 0xF2F5F7)
    static let roomyMuted = Color(light: 0x5E6872, dark: 0x98A2AB)
    static let roomyTertiary = Color(light: 0x98A1A9, dark: 0x5F6973)
    static let roomyCanvas = Color(light: 0xF2F4F5, dark: 0x0A0C0E)
    static let roomySurface = Color(light: 0xFFFFFF, dark: 0x16191C)
    static let roomySurface2 = Color(light: 0xE9ECEE, dark: 0x23272B)
    static let roomyLine = Color(light: 0xE1E5E8, dark: 0x2C3035)

    // Destructive
    static let roomyDanger = Color(light: 0xD93A3F, dark: 0xD93A3F)

    /// Kept for older call sites: text on an accent fill.
    static let roomyOnMint = roomyOnAccent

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

// MARK: - Type
//
// One face: SF Pro Rounded for everything the brand speaks in (titles, numbers, buttons),
// SF Pro for reading text. Every level scales with Dynamic Type.
//
// display   34 bold rounded      big numbers
// title     28 bold rounded      screen titles
// title2    22 bold rounded      card headlines
// title3    20 semibold rounded  section headers
// headline  17 semibold rounded  tile titles, buttons
// body      17 regular           reading text
// subhead   15 regular           supporting text
// footnote  13 regular           small print

extension Font {
    static let roomyDisplay = Font.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit()
    static let roomyTitle = Font.system(.title, design: .rounded).weight(.bold)
    static let roomyTitle2 = Font.system(.title2, design: .rounded).weight(.bold)
    static let roomyTitle3 = Font.system(.title3, design: .rounded).weight(.semibold)
    static let roomyHeadline = Font.system(.headline, design: .rounded)
    static let roomyNumber = Font.system(.headline, design: .rounded).monospacedDigit()

    /// Older name for the display size.
    static let roomyHero = roomyDisplay
}

// MARK: - Layout
//
// An 8-point grid. Cards and tiles share one corner radius; thumbnails use a smaller one.

enum Spacing {
    static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 16, l: CGFloat = 24, xl: CGFloat = 32, xxl: CGFloat = 48
    /// Cards, tiles and sheets.
    static let corner: CGFloat = 20
    /// Icon tiles and small controls.
    static let cornerSmall: CGFloat = 10
    /// Photo thumbnails in grids.
    static let thumbCorner: CGFloat = 6
    /// Buttons.
    static let buttonHeight: CGFloat = 52
}

/// Spring used for cards and the storage ring (stiffness 260, damping 22 from the brand motion spec).
extension Animation {
    static let roomySpring = Animation.interpolatingSpring(stiffness: 260, damping: 22)
}
