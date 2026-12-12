import Photos
import UIKit
import RoomyCore

/// Thin, testable wrapper over PhotoKit. Reads the library, reads sizes, deletes through the system dialog.
/// Hidden assets are never fetched, so Roomy can't suggest them.
enum PhotoLibrary {
    static var status: PHAuthorizationStatus { PHPhotoLibrary.authorizationStatus(for: .readWrite) }

    static func requestAccess() async -> PHAuthorizationStatus {
        await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    /// All visible photos and videos taken within `range`, newest first. Photos filters by date itself,
    /// so a short range never reads the rest of the library.
    static func fetchAll(range: ScanRange = .allTime, now: Date = Date()) -> PHFetchResult<PHAsset> {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.includeHiddenAssets = false
        var predicates = [NSPredicate(format: "mediaType == %d || mediaType == %d",
                                      PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)]
        let bounds = range.bounds(now: now)
        if let start = bounds.start { predicates.append(NSPredicate(format: "creationDate >= %@", start as NSDate)) }
        if let end = bounds.end { predicates.append(NSPredicate(format: "creationDate < %@", end as NSDate)) }
        options.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        return PHAsset.fetchAssets(with: options)
    }

    /// Every visible photo and video id, for tidying the caches. Ids only, so it's quick even for big libraries.
    static func allIds() -> Set<String> {
        let result = fetchAll()
        var ids = Set<String>()
        ids.reserveCapacity(result.count)
        result.enumerateObjects { a, _, _ in ids.insert(a.localIdentifier) }
        return ids
    }

    /// When the photo last changed, as stored in the caches.
    static func modified(_ asset: PHAsset) -> Double? {
        asset.modificationDate?.timeIntervalSince1970
    }

    static func assets(withIds ids: [String]) -> [PHAsset] {
        let result = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var byId: [String: PHAsset] = [:]
        result.enumerateObjects { a, _, _ in byId[a.localIdentifier] = a }
        return ids.compactMap { byId[$0] } // keep caller's order
    }

    /// File sizes from the asset's resources. `fileSize` is read through key-value coding because PhotoKit has
    /// no public size API; when it is missing we estimate from pixels so the UI still shows something honest ("about").
    static func sizes(of asset: PHAsset) -> (total: Int64, pairedVideo: Int64, estimated: Bool) {
        var total: Int64 = 0, paired: Int64 = 0
        for r in PHAssetResource.assetResources(for: asset) {
            let size = (r.value(forKey: "fileSize") as? NSNumber)?.int64Value ?? 0
            switch r.type {
            case .photo, .video, .fullSizePhoto, .fullSizeVideo:
                total += size
            case .pairedVideo, .fullSizePairedVideo:
                total += size; paired = max(paired, size)
            default:
                break // adjustment data and thumbnails are tiny; skipping keeps edited photos from double counting
            }
        }
        guard total == 0 else { return (total, paired, false) }
        let estimate = asset.mediaType == .video
            ? Int64(asset.duration * 1_500_000) // ~12 Mbps
            : Int64(Double(asset.pixelWidth * asset.pixelHeight) * 0.35) // typical HEIC bytes per pixel
        return (estimate, paired, true)
    }

    /// Sizes from the cache when the photo hasn't changed since they were read, otherwise from Photos.
    static func sizes(of asset: PHAsset, cached: CachedSize?) -> (total: Int64, pairedVideo: Int64, fresh: CachedSize?) {
        if let cached, let modified = modified(asset), cached.modified == modified {
            return (cached.total, cached.pairedVideo, nil)
        }
        let s = sizes(of: asset)
        // Estimates aren't saved, so the real size is read once Photos has it.
        let fresh = s.estimated ? nil : modified(asset).map { CachedSize(modified: $0, total: s.total, pairedVideo: s.pairedVideo) }
        return (s.total, s.pairedVideo, fresh)
    }

    static func mediaItem(for asset: PHAsset, keepForever: Set<String>) -> MediaItem {
        let s = sizes(of: asset)
        return mediaItem(for: asset, keepForever: keepForever, total: s.total, pairedVideo: s.pairedVideo)
    }

    static func mediaItem(for asset: PHAsset, keepForever: Set<String>, total: Int64, pairedVideo: Int64) -> MediaItem {
        MediaItem(
            id: asset.localIdentifier,
            kind: asset.mediaType == .video ? .video : .photo,
            bytes: total,
            createdAt: Int64((asset.creationDate ?? .distantPast).timeIntervalSince1970),
            width: asset.pixelWidth, height: asset.pixelHeight,
            durationSec: asset.duration,
            isFavorite: asset.isFavorite,
            isScreenshot: asset.mediaSubtypes.contains(.photoScreenshot),
            isLivePhoto: asset.mediaSubtypes.contains(.photoLive),
            livePhotoVideoBytes: pairedVideo,
            isHidden: asset.isHidden,
            keepForever: keepForever.contains(asset.localIdentifier),
            latitude: asset.location?.coordinate.latitude,
            longitude: asset.location?.coordinate.longitude
        )
    }

    /// Deletes through PhotoKit, which shows the system confirmation. Items go to Recently Deleted for 30 days.
    /// Returns the ids that were really deleted (items already gone elsewhere aren't counted), or nil if the
    /// person cancelled the system dialog.
    static func delete(ids: [String]) async -> Set<String>? {
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var found = Set<String>()
        assets.enumerateObjects { a, _, _ in found.insert(a.localIdentifier) }
        guard !found.isEmpty else { return [] }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets)
            }
            return found
        } catch {
            return nil
        }
    }

    /// Tells Roomy when photos change outside the app, so the next visit rescans instead of showing
    /// suggestions for photos that are already gone.
    final class ChangeWatcher: NSObject, PHPhotoLibraryChangeObserver, @unchecked Sendable {
        private let onChange: @Sendable () -> Void
        init(onChange: @escaping @Sendable () -> Void) {
            self.onChange = onChange
            super.init()
            PHPhotoLibrary.shared().register(self)
        }
        deinit { PHPhotoLibrary.shared().unregisterChangeObserver(self) }
        func photoLibraryDidChange(_ changeInstance: PHChange) { onChange() }
    }

    static func setFavorite(_ id: String, _ favorite: Bool) async {
        guard let asset = assets(withIds: [id]).first else { return }
        try? await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest(for: asset).isFavorite = favorite
        }
    }

    /// Moves photos to the Hidden album, which Photos locks with Face ID. Nothing is deleted or uploaded.
    /// Returns the ids that were hidden, or an empty list when Photos refused.
    static func setHidden(_ ids: [String]) async -> [String] {
        let found = assets(withIds: ids)
        guard !found.isEmpty else { return [] }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                for asset in found { PHAssetChangeRequest(for: asset).isHidden = true }
            }
            return found.map(\.localIdentifier)
        } catch {
            return []
        }
    }
}

/// Device storage, as Settings reports it.
struct DeviceStorage: Equatable {
    var total: Int64
    var available: Int64
    var used: Int64 { max(total - available, 0) }

    static func current() -> DeviceStorage {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        let v = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey])
        return DeviceStorage(total: Int64(v?.volumeTotalCapacity ?? 0),
                             available: v?.volumeAvailableCapacityForImportantUsage ?? 0)
    }
}
