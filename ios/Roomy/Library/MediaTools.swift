import AVFoundation
import Photos

/// Video compression and Live Photo to still. Each makes a new copy (same date, place and favourite) and then
/// asks to delete the original through the system dialog, so nothing is lost without the person confirming.
enum MediaTools {
    enum ToolError: LocalizedError {
        case unavailable, noSaving, exportFailed
        var errorDescription: String? {
            switch self {
            case .unavailable: "This item isn't on your iPhone yet. Open it in Photos to download it, then try again."
            case .noSaving: "This video is already small. Compressing it wouldn't save any space."
            case .exportFailed: "The video couldn't be compressed. It hasn't been changed."
            }
        }
    }

    struct Outcome: Sendable {
        var newId: String?
        var savedBytes: Int64
        var originalDeleted: Bool
    }

    /// Re-encodes a video with HEVC (1080p for anything larger), keeps it only if it saves at least 10%.
    static func compressVideo(id: String, originalBytes: Int64) async throws -> Outcome {
        guard let asset = PhotoLibrary.assets(withIds: [id]).first else { throw ToolError.unavailable }
        guard let av = await avAsset(for: asset) else { throw ToolError.unavailable }

        let preset = max(asset.pixelWidth, asset.pixelHeight) > 1920
            ? AVAssetExportPresetHEVC1920x1080 : AVAssetExportPresetHEVCHighestQuality
        guard let session = AVAssetExportSession(asset: av, presetName: preset) else { throw ToolError.exportFailed }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mov")
        defer { try? FileManager.default.removeItem(at: url) }
        session.outputURL = url
        session.outputFileType = .mov
        session.shouldOptimizeForNetworkUse = true
        await session.export()
        guard session.status == .completed else { throw ToolError.exportFailed }

        let newBytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? originalBytes
        guard newBytes < Int64(Double(originalBytes) * 0.9) else { throw ToolError.noSaving }

        let newId = try await saveCopy(of: asset, resource: .video, fileURL: url)
        let deleted = await PhotoLibrary.delete(ids: [id])
        return Outcome(newId: newId, savedBytes: deleted ? originalBytes - newBytes : 0, originalDeleted: deleted)
    }

    /// Keeps the photo half of Live Photos (with any edits) and drops the video half.
    static func makeStills(ids: [String], pairedBytes: [String: Int64]) async throws -> Outcome {
        var made: [String] = []
        for asset in PhotoLibrary.assets(withIds: ids) {
            let resources = PHAssetResource.assetResources(for: asset)
            guard let photo = resources.first(where: { $0.type == .fullSizePhoto })
                    ?? resources.first(where: { $0.type == .photo }) else { continue }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension((photo.originalFilename as NSString).pathExtension.isEmpty
                                        ? "heic" : (photo.originalFilename as NSString).pathExtension)
            defer { try? FileManager.default.removeItem(at: url) }
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = true
            do {
                try await PHAssetResourceManager.default().writeData(for: photo, toFile: url, options: options)
                _ = try await saveCopy(of: asset, resource: .photo, fileURL: url)
                made.append(asset.localIdentifier)
            } catch {
                continue
            }
        }
        guard !made.isEmpty else { throw ToolError.unavailable }
        let deleted = await PhotoLibrary.delete(ids: made)
        let saved = deleted ? made.reduce(Int64(0)) { $0 + (pairedBytes[$1] ?? 0) } : 0
        return Outcome(newId: nil, savedBytes: saved, originalDeleted: deleted)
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

    private static func saveCopy(of original: PHAsset, resource: PHAssetResourceType, fileURL: URL) async throws -> String? {
        var newId: String?
        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: resource, fileURL: fileURL, options: nil)
            request.creationDate = original.creationDate
            request.location = original.location
            request.isFavorite = original.isFavorite
            newId = request.placeholderForCreatedAsset?.localIdentifier
        }
        return newId
    }
}
