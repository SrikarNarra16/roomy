import Foundation
import RoomyCore

/// What Roomy learned about one photo or video. Computed once on the phone and cached, never uploaded.
struct Analysis: Codable, Sendable {
    /// Bumped when what we measure changes, so old caches are rebuilt rather than misread.
    static let currentVersion = 2

    var version = Analysis.currentVersion
    /// Variance of the Laplacian on a 512px grayscale copy.
    var sharpness: Double
    /// Mean brightness, 0...1.
    var brightness: Double
    /// Laplacian variance of the sharpest of 16 areas, so a sharp subject on a soft background counts as sharp.
    var sharpestArea: Double?
    /// Share of very bright pixels: light sources that mark a night shot rather than a pocket shot.
    var highlights: Double?
    /// True when only a small preview was on the phone (the original is in iCloud). Too small to judge blur.
    var lowRes: Bool?
    /// Apple's on-device aesthetics score mapped to 0...1 (iOS 18+ only).
    var aesthetics: Double?
    /// Apple marks receipts, documents and the like as "utility" images.
    var isUtility = false
    /// Lowest face capture quality in the frame, 0...1, used as the "eyes open, looking good" signal.
    var faceQuality: Double?
    /// Raw value of `ScreenshotRules.Kind`, for screenshots only.
    var screenshotKind: String?
    /// Raw value of `Forwards.Kind`, for photos that look saved from a chat (see `Forwards.isCandidate`).
    var forwardKind: String?
    /// Raw value of `PrivateDocs.Kind` for photos and screenshots, "NONE" once checked and nothing was found.
    var privateKind: String?
    /// Vision feature print as little-endian Float32, only for photos taken close in time to another.
    var feature: Data?
    /// 64-bit difference hash, stored as signed bits for the property list. A fallback for look-alikes
    /// where Vision's feature print isn't available (the simulator, some older devices).
    var dhashBits: Int64?
    /// The photo's modification date when this was measured. An edit (crop, filter, rotate) changes it,
    /// so edited photos are measured again instead of keeping the old numbers.
    var modified: Double?

    var dhash: UInt64? { dhashBits.map { UInt64(bitPattern: $0) } }

    var signals: QualitySignals {
        QualitySignals(sharpness: sharpness, aesthetics: aesthetics, eyesOpen: faceQuality,
                       brightness: brightness, isUtility: isUtility)
    }

    var featureVector: [Float]? {
        guard let feature else { return nil }
        return feature.withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
    }

    static func pack(_ v: [Float]) -> Data { v.withUnsafeBufferPointer { Data(buffer: $0) } }
}

/// A photo's file sizes, remembered so a rescan doesn't ask Photos for every file again.
struct CachedSize: Codable, Sendable, Equatable {
    var modified: Double
    var total: Int64
    var pairedVideo: Int64
}

/// Analysis and size caches in the Caches folder: not backed up, and safe for iOS to purge (we just rescan).
/// The files load the first time they're needed, off the main thread, so a large cache never slows launch.
actor AnalysisCache {
    private var entries: [String: Analysis] = [:]
    private var sizes: [String: CachedSize] = [:]
    private var loaded = false
    private var dirty = 0
    private var sizesDirty = false
    private var lastSave = Date()
    private let url: URL
    private let sizesURL: URL

    /// Saving rewrites the whole file, so it happens at most this often during a scan, and once at the end.
    static let saveEvery: TimeInterval = 20

    init(directory: URL? = nil) {
        let dir = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("roomy-analysis-v\(Analysis.currentVersion).plist")
        sizesURL = dir.appendingPathComponent("roomy-sizes-v1.plist")
    }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let data = try? Data(contentsOf: url),
           let decoded = try? PropertyListDecoder().decode([String: Analysis].self, from: data) {
            entries = decoded
        }
        if let data = try? Data(contentsOf: sizesURL),
           let decoded = try? PropertyListDecoder().decode([String: CachedSize].self, from: data) {
            sizes = decoded
        }
    }

    /// The saved analysis, if it was made from the photo as it is now. Entries from before Roomy kept the
    /// modification date are trusted once and stamped, so an update doesn't mean measuring everything again.
    func get(_ id: String, modified: Double?) -> Analysis? {
        load()
        guard var a = entries[id] else { return nil }
        guard let modified else { return a }
        if let saved = a.modified { return saved == modified ? a : nil }
        a.modified = modified
        entries[id] = a
        dirty += 1
        return a
    }

    func set(_ id: String, _ analysis: Analysis) {
        load()
        entries[id] = analysis
        dirty += 1
        if Date().timeIntervalSince(lastSave) > Self.saveEvery { save() }
    }

    func sizeSnapshot() -> [String: CachedSize] {
        load()
        return sizes
    }

    func storeSizes(_ new: [String: CachedSize]) {
        guard !new.isEmpty else { return }
        load()
        sizes.merge(new) { _, latest in latest }
        sizesDirty = true
    }

    /// Drops entries for items that no longer exist, so the cache doesn't grow forever.
    /// Only call this with every id in the library, never with a date range's worth.
    func prune(keeping ids: Set<String>) {
        load()
        let before = entries.count, sizesBefore = sizes.count
        entries = entries.filter { ids.contains($0.key) }
        sizes = sizes.filter { ids.contains($0.key) }
        if entries.count != before { dirty += 1 }
        if sizes.count != sizesBefore { sizesDirty = true }
    }

    func save() {
        lastSave = Date()
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        if dirty > 0, let data = try? encoder.encode(entries) {
            dirty = 0
            try? data.write(to: url, options: .atomic)
        }
        if sizesDirty, let data = try? encoder.encode(sizes) {
            sizesDirty = false
            try? data.write(to: sizesURL, options: .atomic)
        }
    }

    func clear() {
        entries = [:]
        sizes = [:]
        loaded = true
        dirty = 0
        sizesDirty = false
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: sizesURL)
    }

    var count: Int {
        load()
        return entries.count
    }
}
