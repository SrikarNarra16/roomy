package app.roomy.core

import kotlin.test.*

class WeeklyTidyTests {
    private val day = 86_400L
    private val now = 1_800_000_000L
    private fun item(id: String, daysAgo: Double, screenshot: Boolean = false, favorite: Boolean = false) =
        MediaItem(id, MediaItem.Kind.PHOTO, 1000, now - (daysAgo * day).toLong(), isScreenshot = screenshot, isFavorite = favorite)

    @Test fun onlyThisWeeksItemsNewestFirst() {
        val items = listOf(item("s1", 1.0, true), item("s2", 3.0, true), item("old", 8.0, true), item("fav", 1.0, true, favorite = true),
                           item("a1", 2.0), item("a2", 0.5), item("future", -1.0, true)).associateBy { it.id }
        val p = WeeklyTidy.pick(listOf("s2", "s1", "old", "fav", "future"), listOf("a1", "a2"), items, now)
        assertEquals(listOf("a2", "a1"), p.lookAlikes)
        assertEquals(listOf("s1", "s2"), p.screenshots)
        assertEquals(listOf("a2", "a1", "s1", "s2"), p.all)
    }

    @Test fun anItemInBothListsCountsOnceAsALookAlike() {
        val items = listOf(item("x", 1.0, true), item("y", 2.0, true)).associateBy { it.id }
        val p = WeeklyTidy.pick(listOf("x", "y"), listOf("x"), items, now)
        assertEquals(listOf("x"), p.lookAlikes)
        assertEquals(listOf("y"), p.screenshots)
    }

    @Test fun capsAtSixty() {
        val alike = (0 until 50).map { item("a$it", 1.0 + it / 100.0) }
        val shots = (0 until 30).map { item("s$it", 1.0 + it / 100.0, true) }
        val items = (alike + shots).associateBy { it.id }
        val p = WeeklyTidy.pick(shots.map { it.id }, alike.map { it.id }, items, now)
        assertEquals(50, p.lookAlikes.size)
        assertEquals(10, p.screenshots.size)
        assertTrue(WeeklyTidy.pick(emptyList(), emptyList(), items, now).isEmpty)
    }

    @Test fun showsFromSaturdayToMonday() {
        assertEquals(listOf(1, 2, 7), (1..7).filter { WeeklyTidy.showsOn(it) })
    }
}
