import SwiftUI

// MARK: - Colour
//
// Quiet by design: ink on warm paper, with the brand mint kept for the few things that mean "room".
//
// - Neutrals do almost all the work: canvas, surface, a second fill, a hairline, and three text levels.
// - Buttons are ink (near black in light, near white in dark), like a printed label.
// - Mint (`roomyMint`) marks room and progress only: free space on the storage rings, scan progress,
//   ticks and selection. `roomyMintPale` is the space Roomy can free, next to the free part, so cleaning
//   turns pale mint into mint. `roomyLink` is the same mint, deep enough to read as text.
// - `roomyRingUsed` is the neutral used part of the home storage ring.
// - Danger (`roomyDanger`) only on the final Delete.
//
// Every colour has a light and a dark value. It follows the system, or the Appearance choice in Settings.
// Contrast (WCAG 2.1, checked by ThemeTests and tools/contrast.py):
//   light: ink 17.0:1 on canvas, secondary 5.1:1 or more, link 4.6:1, button label 18.4:1, white on danger 4.5:1
//   dark:  ink 14.0:1 or more, secondary 5.8:1 or more, link 10.8:1, button label 16.4:1, white on danger 4.5:1

extension Color {
    // Neutrals
    static let roomyInk = Color(light: 0x141414, dark: 0xF2F2EF)
    static let roomyMuted = Color(light: 0x63636A, dark: 0x9D9DA3)
    /// Decoration and disabled text only. Never for words someone has to read.
    static let roomyTertiary = Color(light: 0xA6A6AB, dark: 0x5C5C61)
    static let roomyCanvas = Color(light: 0xF6F6F3, dark: 0x0B0B0C)
    static let roomySurface = Color(light: 0xFFFFFF, dark: 0x161617)
    static let roomySurface2 = Color(light: 0xEDEDE9, dark: 0x232325)
    static let roomyLine = Color(light: 0xE2E2DD, dark: 0x2B2B2E)

    // Buttons
    static let roomyButton = Color(light: 0x141414, dark: 0xF2F2EF)
    static let roomyOnButton = Color(light: 0xFFFFFF, dark: 0x141414)

    // Accent
    static let roomyMint = Color(light: 0x0E9B7B, dark: 0x4FD6AE)
    /// Mint for text: links, small labels and the app tint.
    static let roomyLink = Color(light: 0x0A7F64, dark: 0x5EDDB8)
    /// Mint behind a tick or a "Best" label.
    static let roomyAccentFill = Color(light: 0x0A7F64, dark: 0x4FD6AE)
    static let roomyOnAccent = Color(light: 0xFFFFFF, dark: 0x06251D)
    static let roomyAccentSoft = Color(light: 0xE3F2EC, dark: 0x14302A)
    /// The space Roomy can free, on the storage rings: a lighter mint beside the free part.
    static let roomyMintPale = Color(light: 0x9FDCCA, dark: 0x2B6F5D)
    /// The used part of the home storage ring: a quiet neutral, so the free part in mint stands out.
    static let roomyRingUsed = Color(light: 0xDCDCD7, dark: 0x3A3A3E)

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
// Two faces, each with one job:
// - New York, the system serif, for the few editorial moments: the wordmark, onboarding, memories,
//   Wrapped and the end of a clean-up.
// - SF Pro for everything you read or tap, with tabular figures so numbers don't jump as they change.
// Every level scales with Dynamic Type.
//
// editorial       34 semibold serif   onboarding and poster headlines
// editorialTitle  22 semibold serif   memories and empty states
// display         34 semibold         big numbers
// title           28 semibold         screen titles
// title2          22 semibold         card headlines
// title3          20 semibold         sub-headlines
// headline        17 semibold         buttons
// body            17 regular          reading text and row titles
// subhead         15 regular          supporting text
// label           13 medium           section labels
// footnote        13 regular          small print

extension Font {
    static let roomyEditorial = Font.system(.largeTitle, design: .serif).weight(.semibold)
    static let roomyEditorialTitle = Font.system(.title2, design: .serif).weight(.semibold)
    static let roomyWordmark = Font.system(.title2, design: .serif).weight(.semibold)

    static let roomyDisplay = Font.system(.largeTitle).weight(.semibold).monospacedDigit()
    static let roomyTitle = Font.system(.title).weight(.semibold)
    static let roomyTitle2 = Font.system(.title2).weight(.semibold)
    static let roomyTitle3 = Font.system(.title3).weight(.semibold)
    static let roomyHeadline = Font.system(.headline)
    static let roomyNumber = Font.system(.headline).monospacedDigit()
    static let roomyLabel = Font.system(.footnote).weight(.medium)

    /// Older name for the display size.
    static let roomyHero = roomyDisplay
}

// MARK: - Layout
//
// An 8-point grid. Surfaces share one corner radius; thumbnails and small controls use a smaller one.

enum Spacing {
    static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 16, l: CGFloat = 24, xl: CGFloat = 32, xxl: CGFloat = 48
    /// Cards, grouped lists and sheets.
    static let corner: CGFloat = 16
    /// Thumbnails in rows and small controls.
    static let cornerSmall: CGFloat = 8
    /// Photo thumbnails in grids.
    static let thumbCorner: CGFloat = 6
    /// Buttons.
    static let buttonHeight: CGFloat = 50
    /// The line round a surface and between rows.
    static let hairline: CGFloat = 0.5
}

/// Spring used for layout changes and presses (stiffness 260, damping 22).
extension Animation {
    static let roomySpring = Animation.interpolatingSpring(stiffness: 260, damping: 22)
}

// MARK: - Appearance

/// Light, dark, or whatever the system is set to. Saved on the device; the app follows the system until changed.
enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    static let storageKey = "appearance"

    /// The choice saved in Settings, or Automatic if there isn't one.
    static var saved: Appearance {
        UserDefaults.standard.string(forKey: storageKey).flatMap(Appearance.init(rawValue:)) ?? .system
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var interfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
    }
}
