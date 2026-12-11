# Roomy

The honest photo cleaner. Native SwiftUI for iPhone (first) and Kotlin + Jetpack Compose for Android (later).
Everything runs on the phone: no servers, no accounts, no data collected.

## Layout

| Path | What |
| --- | --- |
| `docs/` | Strategy, brand, product spec, architecture |
| `shared/test-vectors/` | JSON test cases both platforms must pass, so iPhone and Android decide the same way |
| `ios/RoomyCore/` | Swift package with the shared logic (grouping, best shot, screenshot expiry, cloud check, quotas, Wrapped) |
| `android/core/` | The same logic in Kotlin |

## Run the tests

- iPhone logic: `cd ios/RoomyCore && swift test` (Xcode 16 or later)
- Android logic: `cd android && gradle :core:test` (JDK 21)
