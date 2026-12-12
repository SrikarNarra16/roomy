package app.roomy.core

import kotlin.test.*

class ForwardsTests {
    private fun photo(id: String, w: Int = 1080, h: Int = 1350, lat: Double? = null, screenshot: Boolean = false,
                      live: Boolean = false, favorite: Boolean = false, at: Long = 100) =
        MediaItem(id, MediaItem.Kind.PHOTO, 200_000, at, width = w, height = h, isScreenshot = screenshot,
                  isLivePhoto = live, latitude = lat, isFavorite = favorite)

    @Test fun onlySavedLookingPhotosAreCandidates() {
        assertTrue(Forwards.isCandidate(photo("a")))
        assertTrue(Forwards.isCandidate(photo("a", w = 1600, h = 1200)))
        assertFalse(Forwards.isCandidate(photo("cam", w = 4032, h = 3024)), "camera size")
        assertFalse(Forwards.isCandidate(photo("geo", lat = 17.4)), "has a location")
        assertFalse(Forwards.isCandidate(photo("ss", screenshot = true)))
        assertFalse(Forwards.isCandidate(photo("live", live = true)))
        assertFalse(Forwards.isCandidate(photo("fav", favorite = true)))
        assertFalse(Forwards.isCandidate(photo("unknown", w = 0, h = 0)), "no size known")
        assertFalse(Forwards.isCandidate(MediaItem("v", MediaItem.Kind.VIDEO, 1, 1, width = 640, height = 360)))
    }

    @Test fun greetings() {
        for (t in listOf("Good Morning", "GOOD  MORNING have a blessed day", "Gud mrng", "Gd nite sweet dreams",
                         "Happy Diwali to you and your family", "Shubh Prabhat", "suprabhat", "Happy Sunday!",
                         "Have a nice day", "Jai Shri Ram", "Wishing you a happy new year", "Happy Teachers Day",
                         "Forwarded as received")) {
            assertEquals(Forwards.Kind.GREETING, Forwards.classify(t, 1), t)
        }
    }

    @Test fun memesAndQuotesNeedAFewShortLines() {
        assertEquals(Forwards.Kind.TEXT_IMAGE,
            Forwards.classify("When you open the fridge for the fifth time hoping something new appeared", 2))
        assertEquals(Forwards.Kind.NONE, Forwards.classify("When you open the fridge for the fifth time", 1), "one line")
        assertEquals(Forwards.Kind.NONE, Forwards.classify("Sale 50% off", 2), "too few words")
        val notice = (1..60).joinToString(" ") { "word$it" }
        assertEquals(Forwards.Kind.NONE, Forwards.classify(notice, 12), "long text like a notice stays")
        assertEquals(Forwards.Kind.NONE, Forwards.classify("", 0))
        assertEquals(Forwards.Kind.NONE, Forwards.classify("12 34 56 78 90 11 22", 3), "numbers are not words")
    }

    @Test fun goodWordsInsideOtherWordsDontCount() {
        assertEquals(Forwards.Kind.NONE, Forwards.classify("goodmorningstar", 1))
        assertEquals(Forwards.Kind.NONE, Forwards.classify("unhappy birthdays", 1))
    }

    @Test fun pileKeepsCandidatesWithTextOldestFirst() {
        val items = listOf(photo("new", at = 300), photo("old", at = 100), photo("cam", w = 4000, h = 3000, at = 200),
                           photo("plain", at = 250), photo("fav", favorite = true, at = 50))
        val kinds = mapOf("new" to Forwards.Kind.GREETING, "old" to Forwards.Kind.TEXT_IMAGE,
                          "cam" to Forwards.Kind.GREETING, "plain" to Forwards.Kind.NONE, "fav" to Forwards.Kind.GREETING)
        val p = Forwards.pile(items, kinds)
        assertEquals(PileKind.FORWARDS, p.kind)
        assertEquals(listOf("old", "new"), p.itemIds)
        assertEquals(400_000, p.reclaimableBytes)
    }
}
