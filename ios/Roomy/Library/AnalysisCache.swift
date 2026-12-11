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
    /// Vision feature print as little-endian Float32, only for photos taken close in time to another.
    var feature: Data?
    /// 64-bit difference hash, stored as signed bits for the property list. A fallback for look-alikes
    /// where Vision's feature print isn't available (the simulator, some older devices).
    var dhashBits: Int64?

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

/// Analysis cache in the Caches folder: not backed up, and safe for iOS to purge (we just rescan).
actor AnalysisCache {
    private var entries: [String: Analysis] = [:]
    private var dirty = 0
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("roomy-analysis-v\(Analysis.currentVersion).plist")
        if let data = try? Data(contentsOf: url),
           let decoded = try? PropertyListDecoder().decode([String: Analysis].self, from: data) {
            entries = decoded
        }
    }

    func get(_ id: String) -> Analysis? { entries[id] }

    func set(_ id: String, _ analysis: Analysis) {
        entries[id] = analysis
        dirty += 1
        if dirty >= 250 { save() }
    }

    /// Drops entries for items that no longer exist, so the cache doesn't grow forever.
    func prune(keeping ids: Set<String>) {
        let before = entries.count
        entries = entries.filter { ids.contains($0.key) }
        if entries.count != before { dirty += 1 }
    }

    func save() {
        guard dirty > 0 else { return }
        dirty = 0
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        if let data = try? encoder.encode(entries) { try? data.write(to: url, options: .atomic) }
    }

    func clear() {
        entries = [:]
        dirty = 0
        try? FileManager.default.removeItem(at: url)
    }
}
