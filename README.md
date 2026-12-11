# Roomy

The honest photo cleaner. Native SwiftUI for iPhone (first) and Kotlin + Jetpack Compose for Android (later).
Everything runs on the phone: no servers, no accounts, no data collected.

## Layout

| Path | What |
| --- | --- |
| `docs/` | Strategy, brand, product spec, architecture |
| `shared/test-vectors/` | JSON test cases both platforms must pass, so iPhone and Android decide the same way |
| `ios/Roomy.xcodeproj` | The iPhone app project (open this in Xcode) |
| `ios/Roomy/` | App code: design system, photo library and scanner, store, screens |
| `ios/Roomy.storekit` | Local test prices for Roomy Pro, used when running from Xcode |
| `ios/RoomyCore/` | Swift package with the shared logic (grouping, best shot, screenshot expiry, cloud check, quotas, Wrapped) |
| `android/core/` | The same logic in Kotlin |

## Run the tests

- iPhone logic: `cd ios/RoomyCore && swift test` (Xcode 16 or later)
- Android logic: `cd android && gradle :core:test` (JDK 21)

## Run the iPhone app

1. Open `ios/Roomy.xcodeproj` in Xcode 16 or later.
2. Select the Roomy target, open Signing & Capabilities and pick your team (a free Apple Account works for your own iPhone).
3. Pick your iPhone or a simulator and press Run. Purchases use `Roomy.storekit`, so nothing is charged.

The simulator has only a few sample photos; a real iPhone shows what Roomy can do.
