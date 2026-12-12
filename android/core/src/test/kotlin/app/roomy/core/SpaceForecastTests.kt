package app.roomy.core

import kotlin.test.*

class SpaceForecastTests {
    private val day = 86_400L
    private val now = 1_800_000_000L
    private fun item(daysAgo: Long, bytes: Long) = MediaItem("i$daysAgo-$bytes", MediaItem.Kind.PHOTO, bytes, now - daysAgo * day)

    @Test fun paceOverTheLastNinetyDays() {
        // 90 MB a day for the last 90 days, plus old photos that don't count toward the pace.
        val items = (0 until 90).map { item(it.toLong(), 90_000_000) } + item(400, 5_000_000_000)
        val r = SpaceForecast.make(items, freeBytes = 4_230_000_000, nowEpochSec = now, coveredDays = 90)
        assertEquals(SpaceForecast.Kind.FULL_IN, r.kind)
        assertEquals(90_000_000, r.bytesPerDay)
        assertEquals(47, r.days)
    }

    @Test fun shortHistoryOrRangeSaysSo() {
        val young = (0 until 10).map { item(it.toLong(), 50_000_000) }
        assertEquals(SpaceForecast.Kind.NOT_ENOUGH_HISTORY, SpaceForecast.make(young, 1_000_000_000, now, 90).kind)
        assertEquals(SpaceForecast.Kind.NOT_ENOUGH_HISTORY, SpaceForecast.make(emptyList(), 1_000_000_000, now, 90).kind)
        assertEquals(SpaceForecast.Kind.NEEDS_LONGER_RANGE, SpaceForecast.make(young, 1_000_000_000, now, 14).kind)
    }

    @Test fun windowShrinksToHistoryAndRange() {
        // 40 days of history at 10 MB a day: the pace is over those 40 days, not 90.
        val items = (0 until 40).map { item(it.toLong(), 10_000_000) }
        val r = SpaceForecast.make(items, 1_000_000_000, now, 90)
        assertEquals(10_000_000, r.bytesPerDay)
        assertEquals(100, r.days)
        // A one-month scan uses its 30 days.
        val month = SpaceForecast.make(items, 300_000_000, now, 30)
        assertEquals(10_000_000, month.bytesPerDay)
        assertEquals(30, month.days)
    }

    @Test fun slowGrowthAndAFullPhone() {
        val slow = (0 until 90 step 10).map { item(it.toLong(), 1_000_000) }
        assertEquals(SpaceForecast.Kind.NOT_GROWING, SpaceForecast.make(slow + item(100, 1), 1_000_000_000, now, 90).kind)
        val busy = (0 until 90).map { item(it.toLong(), 50_000_000) }
        assertEquals(0, SpaceForecast.make(busy, 0, now, 90).days)
    }

    @Test fun futureDatesDontCount() {
        val items = (0 until 90).map { item(it.toLong(), 20_000_000) } + item(-30, 9_000_000_000)
        assertEquals(20_000_000, SpaceForecast.make(items, 2_000_000_000, now, 90).bytesPerDay)
    }

    @Test fun phrases() {
        assertEquals("about a day", SpaceForecast.phrase(0))
        assertEquals("about 47 days", SpaceForecast.phrase(47))
        assertEquals("about 3 months", SpaceForecast.phrase(91))
        assertEquals("about 23 months", SpaceForecast.phrase(700))
        assertEquals("more than 2 years", SpaceForecast.phrase(800))
    }
}
