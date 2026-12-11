# Roomy — architecture

No servers. No accounts. Everything on-device. Privacy label target "Data Not Collected".

## iOS (SwiftUI, iOS 17+)
- PhotoKit: PHAsset fetch, PHImageManager thumbnails, PHAssetResource sizes, PHPhotoLibrary.performChanges
  deleteAssets (system confirmation, Recently Deleted).
- Vision: VNGenerateImageFeaturePrintRequest for similarity; CalculateImageAestheticsScoresRequest (iOS 18+,
  incl. isUtility) for best-shot and screenshot/utility detection; VNRecognizeTextRequest for expired screenshots;
  face capture quality for open-eyes picks. Sharpness via variance of Laplacian (Core Image / vImage).
- AVFoundation: AVAssetExportSession HEVC presets for compression; save new asset then delete original after
  user confirms.
- StoreKit 2 (no third-party SDK), WidgetKit, App Intents.
- Persistence: two property-list caches in Caches (analysis, file sizes), keyed by localIdentifier and checked
  against modificationDate, so edited photos are measured again and a rescan only reads what changed.
- Scanning: an optional date range filters the PHAsset fetch. Sizes are read in parallel batches; the quick piles
  (large videos, Live Photos, screenshots) show while reading; Vision runs on 2 to 4 photos at once on a
  separate queue, newest first. A rescan keeps the last results on screen until the new ones are complete.
- Packages: RoomyCore (pure Swift: clustering, scoring, rules, formatting; unit-tested), RoomyUI (design system),
  app target.

## Android (Kotlin, Jetpack Compose, minSdk 30, target latest)
- MediaStore queries (images/videos, sizes, dates, bucket names), READ_MEDIA_IMAGES/VIDEO and
  READ_MEDIA_VISUAL_USER_SELECTED (partial access on 14+).
- Deletion via MediaStore.createTrashRequest (recoverable 30 days) with createDeleteRequest option.
- Similarity: dHash prefilter + MediaPipe Image Embedder (bundled small TFLite model); sharpness via Laplacian;
  ML Kit text recognition (bundled) for expired screenshots.
- Media3 Transformer for HEVC compression.
- Play Billing Library (direct), Glance widget, WorkManager for background scan, Room for cache, Hilt.
- Modules: :core (pure Kotlin, same algorithms/tests as RoomyCore), :designsystem, :feature-*, :app.

## Shared logic and parity
Clustering thresholds, scoring weights, expiry rules and size formatting are specified once in
/shared/spec and pinned with JSON test vectors used by both test suites.
