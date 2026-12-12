package app.roomy.core

/**
 * Guesses when the device fills up from how fast the photo library has grown lately. Mirrors SpaceForecast.swift.
 *
 * The pace is the size of the photos and videos still in the library that were taken or saved in the last
 * [WINDOW_DAYS] days, spread over those days, so what the person cleared doesn't count. It needs at least
 * [MIN_DAYS] days of history in the scan, and a library that grows by at least [SLOW_BYTES_PER_DAY] a day;
 * otherwise it says so rather than guessing.
 */
object SpaceForecast {
    const val WINDOW_DAYS = 90
    const val MIN_DAYS = 28
    const val SLOW_BYTES_PER_DAY = 1_000_000L
    private const val DAY = 86_400L

    enum class Kind { FULL_IN, NOT_GROWING, NOT_ENOUGH_HISTORY, NEEDS_LONGER_RANGE }

    data class Result(val kind: Kind, val days: Int = 0, val bytesPerDay: Long = 0)

    /** [coveredDays] is how many recent days the scan looked at (the full window for all time). */
    fun make(items: List<MediaItem>, freeBytes: Long, nowEpochSec: Long, coveredDays: Int): Result {
        if (coveredDays < MIN_DAYS) return Result(Kind.NEEDS_LONGER_RANGE)
        val oldest = items.minOfOrNull { it.createdAtEpochSec } ?: return Result(Kind.NOT_ENOUGH_HISTORY)
        val historyDays = ((nowEpochSec - oldest) / DAY).toInt()
        if (historyDays < MIN_DAYS) return Result(Kind.NOT_ENOUGH_HISTORY)
        val window = minOf(WINDOW_DAYS, coveredDays, historyDays)
        val since = nowEpochSec - window * DAY
        val added = items.filter { it.createdAtEpochSec > since && it.createdAtEpochSec <= nowEpochSec }.sumOf { it.bytes }
        val perDay = added / window
        if (perDay < SLOW_BYTES_PER_DAY) return Result(Kind.NOT_GROWING, bytesPerDay = perDay)
        val days = if (freeBytes <= 0) 0 else minOf(freeBytes / perDay, Int.MAX_VALUE.toLong()).toInt()
        return Result(Kind.FULL_IN, days, perDay)
    }

    /** "about 47 days", "about 5 months" or "more than 2 years". */
    fun phrase(days: Int): String = when {
        days <= 1 -> "about a day"
        days < 60 -> "about $days days"
        days < 730 -> "about ${Math.round(days / 30.44)} months"
        else -> "more than 2 years"
    }
}
