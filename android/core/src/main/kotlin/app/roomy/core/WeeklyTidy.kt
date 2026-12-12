package app.roomy.core

/**
 * The Sunday tidy: a short pile of the past week's screenshots and look-alike extras, so a few minutes each
 * weekend keep the library from building up. Mirrors WeeklyTidy.swift.
 *
 * Look-alike extras come first (Roomy already keeps the best shot of each set), then screenshots, newest first,
 * at most [MAX_ITEMS] in all. An item in both lists counts once, as a look-alike. Protected items never show.
 */
object WeeklyTidy {
    const val DAYS = 7
    const val MAX_ITEMS = 60
    private const val DAY = 86_400L

    data class Picks(val lookAlikes: List<String>, val screenshots: List<String>) {
        val all: List<String> get() = lookAlikes + screenshots
        val isEmpty: Boolean get() = lookAlikes.isEmpty() && screenshots.isEmpty()
    }

    fun pick(screenshots: List<String>, lookAlikes: List<String>, items: Map<String, MediaItem>, nowEpochSec: Long): Picks {
        val since = nowEpochSec - DAYS * DAY
        fun recent(ids: List<String>) = ids.distinct().mapNotNull { items[it] }
            .filter { it.createdAtEpochSec > since && it.createdAtEpochSec <= nowEpochSec && !it.isProtected }
            .sortedWith(compareByDescending<MediaItem> { it.createdAtEpochSec }.thenBy { it.id })
            .map { it.id }
        val alike = recent(lookAlikes).take(MAX_ITEMS)
        val taken = alike.toSet()
        val shots = recent(screenshots).filter { it !in taken }.take(MAX_ITEMS - alike.size)
        return Picks(alike, shots)
    }

    /** Whether home shows the tidy on this weekday, counted like Calendar: 1 is Sunday, 7 is Saturday. */
    fun showsOn(weekday: Int): Boolean = weekday == 7 || weekday == 1 || weekday == 2
}
