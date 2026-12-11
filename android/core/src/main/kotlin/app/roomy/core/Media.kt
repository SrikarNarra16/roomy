package app.roomy.core

/** Platform-neutral description of one photo or video, filled from PhotoKit (iOS) or MediaStore (Android). */
data class MediaItem(
    val id: String,
    val kind: Kind,
    val bytes: Long,
    val createdAtEpochSec: Long,
    val width: Int = 0,
    val height: Int = 0,
    val durationSec: Double = 0.0,
    val isFavorite: Boolean = false,
    val isScreenshot: Boolean = false,
    val isLivePhoto: Boolean = false,
    val livePhotoVideoBytes: Long = 0,
    val isHidden: Boolean = false,
    val keepForever: Boolean = false,
    val latitude: Double? = null,
    val longitude: Double? = null,
    val sourceApp: String? = null,
) {
    enum class Kind { PHOTO, VIDEO }

    /** Items Roomy must never suggest deleting. */
    val isProtected get() = isFavorite || isHidden || keepForever
}

/** Per-photo signals computed on device. All scores are 0..1 except [sharpness] (Laplacian variance, unbounded). */
data class QualitySignals(
    val sharpness: Double,
    val aesthetics: Double? = null,
    val eyesOpen: Double? = null,
    val brightness: Double? = null,
    val isUtility: Boolean = false,
)
