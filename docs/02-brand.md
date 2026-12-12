# Roomy — brand (v0.1)

## Name
**Roomy** — your phone feels roomy again. Short, friendly, verb-adjacent ("let's roomy this"), and free of the
"clean/swipe/sift" words that 2026 clones crowd. Store title: "Roomy: Photo Cleaner & Storage".
Open checks: USPTO/WIPO/India TM (class 9), domains (roomy.app, getroomy.app, roomyapp.com), store availability.
Backups: Airy, Breathe, Kept.

## Persona: "a calm, tidy friend who makes it fun and never guilt-trips you"
- Warm, light, encouraging. Celebrates progress, never panics.
- Never: "Storage critical!", "Your phone is slow", "Junk detected". Always real numbers.
- Examples: "4.2 GB of room made. Nice." · "These 6 look alike. We kept the sharpest." · "Nothing left to review today."

## Colour
| Token | Light | Dark | Use |
|---|---|---|---|
| ink | #101418 | #F2F5F7 | text |
| canvas | #F6F8F7 | #0B0E10 | background |
| surface | #FFFFFF | #161A1D | cards |
| surface-2 | #EDF1EF | #1F2427 | grouped rows |
| line | #DDE3E0 | #2A3034 | hairlines |
| mint (brand) | #18C29C | #2EE0B5 | brand, primary actions, "room made" |
| sky | #3D8BFF | #6AA8FF | info, links |
| sun | #FFC83D | #FFD46B | highlights, streaks |
| coral (delete) | #FF6A5B | #FF8A7D | swipe-to-delete, destructive (soft, not alarm red) |
| grape (Pro) | #7B5CFF | #9D85FF | premium surfaces |
| muted | #6B7680 | #95A0A9 | secondary text |
Primary buttons: mint fill with ink text (AA). Delete/keep always paired with icon + word.

## Type
Display & numbers: **Bricolage Grotesque** (OFL) with tabular figures. Body: SF Pro (iOS), Roboto Flex (Android).

## Mark
A rounded-square "room" whose top-right corner opens into a soft arc, like a door swinging open, in mint on ink.
Reads at 29 px. App icon: mint door-arc on a deep ink-to-teal tile.

## Motion
Card swipe with spring physics (stiffness 260, damping 22), tilt follows finger, haptic tick at decision
threshold. Storage ring fills mint as space is freed; numbers roll.

## Current look in the app (December 2026)
The iPhone and iPad app now uses a quieter system, and `ios/Shared/Theme.swift` is the source of truth for it:
- **Colour:** ink on warm paper (canvas #F6F6F3, surface #FFFFFF, ink #141414; dark canvas #0B0B0C, surface #161617,
  ink #F2F2EF). Buttons are ink with paper text. Mint (#0E9B7B, dark #4FD6AE) is kept for room, progress, ticks and
  selection; link mint #0A7F64 (dark #5EDDB8). Danger #D93A3F on the final delete only.
- **Type:** New York (the system serif) for the wordmark and editorial headlines; SF Pro for everything else, with
  tabular figures for numbers. No rounded type.
- **Shape:** 16 pt corners on surfaces, 8 pt on small thumbnails, hairline (0.5 pt) borders instead of shadows,
  plain SF Symbols with no tinted tiles behind them.
- **Appearance:** follows the system, or Light or Dark from Settings.
- `tools/contrast.py` and `RoomyTests/ThemeTests.swift` check every text pair passes WCAG AA in both themes.
- **Mark (12 December 2026):** the home screen's storage ring with the slice Roomy frees lifted out of it. Ink ring,
  mint slice; one colour where needed. `docs/brand/roomy-mark.svg` (light) and `roomy-mark-dark.svg` are the
  website copies, and `tools/make_icon.py` redraws the app icon (white ring and pale mint slice on the accent green).
