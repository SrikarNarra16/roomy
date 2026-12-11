import Foundation

/// Platform-neutral description of one photo or video, filled from PhotoKit. Mirrors Media.kt on Android.
public struct MediaItem: Hashable, Sendable, Identifiable {
    public enum Kind: Sendable { case photo, video }

    public var id: String
    public var kind: Kind
    public var bytes: Int64
    public var createdAt: Int64 // epoch seconds
    public var width: Int
    public var height: Int
    public var durationSec: Double
    public var isFavorite: Bool
    public var isScreenshot: Bool
    public var isLivePhoto: Bool
    public var livePhotoVideoBytes: Int64
    public var isHidden: Bool
    public var keepForever: Bool
    public var latitude: Double?
    public var longitude: Double?
    public var sourceApp: String?

    public init(id: String, kind: Kind, bytes: Int64, createdAt: Int64, width: Int = 0, height: Int = 0,
                durationSec: Double = 0, isFavorite: Bool = false, isScreenshot: Bool = false,
                isLivePhoto: Bool = false, livePhotoVideoBytes: Int64 = 0, isHidden: Bool = false,
                keepForever: Bool = false, latitude: Double? = nil, longitude: Double? = nil, sourceApp: String? = nil) {
        self.id = id; self.kind = kind; self.bytes = bytes; self.createdAt = createdAt
        self.width = width; self.height = height; self.durationSec = durationSec
        self.isFavorite = isFavorite; self.isScreenshot = isScreenshot; self.isLivePhoto = isLivePhoto
        self.livePhotoVideoBytes = livePhotoVideoBytes; self.isHidden = isHidden; self.keepForever = keepForever
        self.latitude = latitude; self.longitude = longitude; self.sourceApp = sourceApp
    }

    /// Items Roomy must never suggest deleting.
    public var isProtected: Bool { isFavorite || isHidden || keepForever }
}

/// Per-photo signals computed on device. Scores are 0...1 except `sharpness` (Laplacian variance, unbounded).
public struct QualitySignals: Hashable, Sendable {
    public var sharpness: Double
    public var aesthetics: Double?
    public var eyesOpen: Double?
    public var brightness: Double?
    public var isUtility: Bool

    public init(sharpness: Double, aesthetics: Double? = nil, eyesOpen: Double? = nil,
                brightness: Double? = nil, isUtility: Bool = false) {
        self.sharpness = sharpness; self.aesthetics = aesthetics; self.eyesOpen = eyesOpen
        self.brightness = brightness; self.isUtility = isUtility
    }
}
