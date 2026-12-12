package app.roomy.core

/** The smart piles shown on Home, with how much room each could make. */
enum class PileKind { SIMILAR, BLURRY, SCREENSHOTS, EXPIRED_SCREENSHOTS, LARGE_VIDEOS, LIVE_PHOTOS, FORWARDS }

data class Pile(val kind: PileKind, val itemIds: List<String>, val reclaimableBytes: Long)

object Piles {
    const val LARGE_VIDEO_BYTES = 100_000_000L
    /** HEVC re-encode typically saves about half; shown as an estimate ("about"). */
    const val COMPRESSION_SAVING_RATIO = 0.5

    fun largeVideos(items: List<MediaItem>): Pile {
        val vids = items.filter { it.kind == MediaItem.Kind.VIDEO && !it.isProtected && it.bytes >= LARGE_VIDEO_BYTES }
            .sortedWith(compareByDescending<MediaItem> { it.bytes }.thenBy { it.id })
        return Pile(PileKind.LARGE_VIDEOS, vids.map { it.id }, vids.sumOf { (it.bytes * COMPRESSION_SAVING_RATIO).toLong() })
    }

    fun livePhotos(items: List<MediaItem>): Pile {
        val live = items.filter { it.isLivePhoto && !it.isProtected && it.livePhotoVideoBytes > 0 }
            .sortedWith(compareBy<MediaItem> { it.createdAtEpochSec }.thenBy { it.id })
        return Pile(PileKind.LIVE_PHOTOS, live.map { it.id }, live.sumOf { it.livePhotoVideoBytes })
    }

    fun screenshots(items: List<MediaItem>): Pile {
        val s = items.filter { it.isScreenshot && !it.isProtected }.sortedWith(compareBy<MediaItem> { it.createdAtEpochSec }.thenBy { it.id })
        return Pile(PileKind.SCREENSHOTS, s.map { it.id }, s.sumOf { it.bytes })
    }

    /** Similar pile from best-shot results: only the photos marked for deletion count toward room made. */
    fun similar(results: List<BestShot.Result>, byId: Map<String, MediaItem>): Pile {
        val ids = results.flatMap { it.deleteIds }
        return Pile(PileKind.SIMILAR, ids, ids.sumOf { byId[it]?.bytes ?: 0 })
    }

    fun total(piles: List<Pile>): Long {
        // An item can appear in more than one pile (a blurry screenshot); count its bytes once, preferring full deletes.
        val seen = HashSet<String>()
        var sum = 0L
        for (p in piles.sortedBy { if (it.kind == PileKind.LARGE_VIDEOS || it.kind == PileKind.LIVE_PHOTOS) 1 else 0 }) {
            val per = if (p.itemIds.isEmpty()) 0 else p.reclaimableBytes / p.itemIds.size
            for (id in p.itemIds) if (seen.add(id)) sum += per
        }
        return sum
    }
}
