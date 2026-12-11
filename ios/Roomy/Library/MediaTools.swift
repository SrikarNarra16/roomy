import AVFoundation
import Photos

/// Video compression and Live Photo to still. Each saves a new copy (same date, place and favourite) and deletes
/// the original in one step through the system dialog. If the person says no, neither happens, so they never
/// end up with both copies, and nothing is lost without them confirming.
enum MediaTools {
    enum ToolError: LocalizedError {
        case unavailable, noSaving, exportFailed, cancelled, other(String)
        var errorDescription: String? {
            switch self {
            case .unavailable: "This item isn't downloaded from iCloud yet. Open it in Photos to download it, then try again."
            case .noSaving: "This video is already small. Compressing it wouldn't save any space."
            case .exportFailed: "The video couldn't be compressed. It hasn't been changed."
            case .cancelled: "Nothing was changed."
            case .other(let text): text
            }
        }

        static func from(_ text: String) -> ToolError { .other(text) }
    }

    struct Outcome: Sendable {
        var newId: String?
        var savedBytes: Int64
        /// Originals that were replaced and are now in Recently Deleted.
        var replacedIds: [String]
    }

    typealias Replacement = (original: PHAsset, resource: PHAssetResourceType, file: URL)

    /// Re-encodes videos with HEVC (1080p for anything larger) and keeps a copy only when it saves at least 10%.
    /// All the smaller copies replace their originals in one step, so iOS asks once for the whole batch.
    /// Returns what changed and a reason for each video that couldn't be compressed.
    static func compressVideos(_ videos: [(id: String, bytes: Int64)]) async throws -> (Outcome, problems: [String]) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var ready: [Replacement] = []
        var saved: Int64 = 0
        var problems: [String] = []
        for video in videos {
            do {
                let (asset, url, newBytes) = try await export(id: video.id, originalBytes: video.bytes, into: folder)
                ready.append((original: asset, resource: .video, file: url))
                saved += video.bytes - newBytes
            } catch {
                problems.append(error.localizedDescription)
            }
        }
        guard !ready.isEmpty else {
            throw problems.isEmpty ? ToolError.unavailable : ToolError.from(problems[0])
        }
        let newIds = try await replace(ready)
        return (Outcome(newId: newIds.first, savedBytes: saved, replacedIds: ready.map(\.original.localIdentifier)), problems)
    }

    private static func export(id: String, originalBytes: Int64, into folder: URL) async throws -> (PHAsset, URL, Int64) {
        guard let asset = PhotoLibrary.assets(withIds: [id]).first else { throw ToolError.unavailable }
        guard let av = await avAsset(for: asset) else { throw ToolError.unavailable }
        let preset = max(asset.pixelWidth, asset.pixelHeight) > 1920
            ? AVAssetExportPresetHEVC1920x1080 : AVAssetExportPresetHEVCHighestQuality
        guard let session = AVAssetExportSession(asset: av, presetName: preset) else { throw ToolError.exportFailed }
        let url = folder.appendingPathComponent(UUID().uuidString + ".mov")
        session.outputURL = url
        session.outputFileType = .mov
        session.shouldOptimizeForNetworkUse = true
        await session.export()
        guard session.status == .completed else { throw ToolError.exportFailed }
        let newBytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? originalBytes
        guard newBytes < Int64(Double(originalBytes) * 0.9) else {
            try? FileManager.default.removeItem(at: url)
            throw ToolError.noSaving
        }
        return (asset, url, newBytes)
    }

    /// Keeps the photo half of Live Photos (with any edits) and drops the video half.
    static func makeStills(ids: [String], pairedBytes: [String: Int64]) async throws -> Outcome {
        var made: [Replacement] = []
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for asset in PhotoLibrary.assets(withIds: ids) {
            let resources = PHAssetResource.assetResources(for: asset)
            guard let photo = resources.first(where: { $0.type == .fullSizePhoto })
                    ?? resources.first(where: { $0.type == .photo }) else { continue }
            let ext = (photo.originalFilename as NSString).pathExtension
            let url = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext.isEmpty ? "heic" : ext)
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = true
            do {
                try await PHAssetResourceManager.default().writeData(for: photo, toFile: url, options: options)
                made.append((original: asset, resource: .photo, file: url))
            } catch {
                continue // not downloadable right now; leave this Live Photo as it is
            }
        }
        guard !made.isEmpty else { throw ToolError.unavailable }
        _ = try await replace(made)
        let replaced = made.map(\.original.localIdentifier)
        let saved = replaced.reduce(Int64(0)) { $0 + (pairedBytes[$1] ?? 0) }
        return Outcome(newId: nil, savedBytes: saved, replacedIds: replaced)
    }

    // MARK: - Helpers

    private static func avAsset(for asset: PHAsset) async -> AVAsset? {
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.version = .current
        options.deliveryMode = .highQualityFormat
        return await withCheckedContinuation { cont in
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { av, _, _ in
                cont.resume(returning: av)
            }
        }
    }

    /// Saves each new file and deletes its original in a single change. iOS asks once; if the person declines,
    /// the whole change is rolled back and the library is exactly as it was.
    private static func replace(_ items: [Replacement]) async throws -> [String] {
        var newIds: [String] = []
        do {
            try await PHPhotoLibrary.shared().performChanges {
                for item in items {
                    let request = PHAssetCreationRequest.forAsset()
                    request.addResource(with: item.resource, fileURL: item.file, options: nil)
                    request.creationDate = item.original.creationDate
                    request.location = item.original.location
                    request.isFavorite = item.original.isFavorite
                    if let id = request.placeholderForCreatedAsset?.localIdentifier { newIds.append(id) }
                }
                PHAssetChangeRequest.deleteAssets(items.map(\.original) as NSArray)
            }
        } catch {
            throw ToolError.cancelled
        }
        return newIds
    }
}
