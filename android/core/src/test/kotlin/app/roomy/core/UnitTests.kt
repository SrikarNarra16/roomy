package app.roomy.core

import java.time.ZoneId
import kotlin.test.*

class UnitTests {
    @Test fun quotaLimitsAndRollover() {
        var s = QuotaState("2026-12-11")
        s = Quota.consume(s, "2026-12-11", Quota.Feature.SMART_GROUP, 20, isPro = false)!!
        assertEquals(0, Quota.remaining(s, "2026-12-11", Quota.Feature.SMART_GROUP, false))
        assertNull(Quota.consume(s, "2026-12-11", Quota.Feature.SMART_GROUP, 1, isPro = false))
        assertNotNull(Quota.consume(s, "2026-12-11", Quota.Feature.SMART_GROUP, 1, isPro = true))
        assertEquals(20, Quota.remaining(s, "2026-12-12", Quota.Feature.SMART_GROUP, false))
        assertEquals(3, Quota.remaining(s, "2026-12-11", Quota.Feature.COMPRESSION, false))
    }

    @Test fun laplacian() {
        val flat = IntArray(25) { 128 }
        assertEquals(0.0, Blur.laplacianVariance(flat, 5, 5))
        val checker = IntArray(25) { if ((it / 5 + it % 5) % 2 == 0) 0 else 255 }
        assertTrue(Blur.laplacianVariance(checker, 5, 5) > Blur.BLURRY_BELOW)
    }

    @Test fun dHashAndHamming() {
        val ramp = IntArray(72) { 255 - (it % 9) * 20 } // each pixel brighter than its right neighbour
        assertEquals(-1L, dHash(ramp))
        assertEquals(64, hamming(-1L, 0L))
        assertEquals(0.0, cosineDistance(floatArrayOf(1f, 2f), floatArrayOf(2f, 4f)), 1e-9)
    }

    @Test fun pilesNeverIncludeProtectedAndTotalDedupes() {
        val items = listOf(
            MediaItem("v1", MediaItem.Kind.VIDEO, 300_000_000, 1),
            MediaItem("v2", MediaItem.Kind.VIDEO, 300_000_000, 2, isFavorite = true),
            MediaItem("s1", MediaItem.Kind.PHOTO, 2_000_000, 3, isScreenshot = true),
            MediaItem("s2", MediaItem.Kind.PHOTO, 2_000_000, 4, isScreenshot = true, keepForever = true),
        )
        val vids = Piles.largeVideos(items)
        assertEquals(listOf("v1"), vids.itemIds)
        assertEquals(150_000_000, vids.reclaimableBytes)
        val shots = Piles.screenshots(items)
        assertEquals(listOf("s1"), shots.itemIds)
        assertEquals(2_000_000, Piles.total(listOf(shots, shots.copy(kind = PileKind.EXPIRED_SCREENSHOTS))))
    }

    @Test fun recap() {
        val utc = ZoneId.of("UTC")
        val jan1 = 1767225600L // 2026-01-01T00:00Z
        val items = listOf(
            MediaItem("a", MediaItem.Kind.PHOTO, 10, jan1, latitude = 17.38, longitude = 78.48),
            MediaItem("b", MediaItem.Kind.PHOTO, 10, jan1 + 60, latitude = 17.41, longitude = 78.49),
            MediaItem("c", MediaItem.Kind.VIDEO, 10, jan1 + 86_400 * 40, isScreenshot = false),
            MediaItem("d", MediaItem.Kind.PHOTO, 10, jan1 - 10),
        )
        val r = RecapBuilder.build(items, 2026, utc, frontCameraIds = setOf("b"))
        assertEquals(2, r.photos); assertEquals(1, r.videos)
        assertEquals("2026-01-01", r.busiestDay); assertEquals(2, r.busiestDayCount)
        assertEquals(listOf(1, 2), r.topMonths)
        assertEquals(1, r.placesVisited); assertEquals(1, r.selfiesOrFrontCamera)
    }
}
