package app.roomy.core

import java.time.Instant
import java.time.ZoneId

/** "Camera Roll Wrapped": a year's photo stats, computed on device. Nothing here leaves the phone. */
data class Recap(
    val year: Int,
    val photos: Int,
    val videos: Int,
    val screenshots: Int,
    val selfiesOrFrontCamera: Int,
    val busiestDay: String?,
    val busiestDayCount: Int,
    val topMonths: List<Int>,
    val totalBytes: Long,
    val bytesFreed: Long,
    val placesVisited: Int,
)

object RecapBuilder {
    /**
     * [frontCameraIds] comes from EXIF/lens metadata where available. Places are counted as distinct ~11 km grid cells
     * (coordinates rounded to 1 decimal place), which is enough for "places" without storing exact locations.
     */
    fun build(
        items: List<MediaItem>,
        year: Int,
        zone: ZoneId,
        bytesFreed: Long = 0,
        frontCameraIds: Set<String> = emptySet(),
    ): Recap {
        val inYear = items.filter { Instant.ofEpochSecond(it.createdAtEpochSec).atZone(zone).year == year }
        val byDay = inYear.groupingBy { Instant.ofEpochSecond(it.createdAtEpochSec).atZone(zone).toLocalDate().toString() }.eachCount()
        val busiest = byDay.entries.sortedWith(compareByDescending<Map.Entry<String, Int>> { it.value }.thenBy { it.key }).firstOrNull()
        val byMonth = inYear.groupingBy { Instant.ofEpochSecond(it.createdAtEpochSec).atZone(zone).monthValue }.eachCount()
        val topMonths = byMonth.entries.sortedWith(compareByDescending<Map.Entry<Int, Int>> { it.value }.thenBy { it.key }).take(3).map { it.key }
        val places = inYear.mapNotNull { m ->
            val lat = m.latitude ?: return@mapNotNull null
            val lon = m.longitude ?: return@mapNotNull null
            Math.round(lat * 10) to Math.round(lon * 10)
        }.toSet().size
        return Recap(
            year = year,
            photos = inYear.count { it.kind == MediaItem.Kind.PHOTO },
            videos = inYear.count { it.kind == MediaItem.Kind.VIDEO },
            screenshots = inYear.count { it.isScreenshot },
            selfiesOrFrontCamera = inYear.count { it.id in frontCameraIds },
            busiestDay = busiest?.key,
            busiestDayCount = busiest?.value ?: 0,
            topMonths = topMonths,
            totalBytes = inYear.sumOf { it.bytes },
            bytesFreed = bytesFreed,
            placesVisited = places,
        )
    }
}
