package app.roomy.core

/**
 * Finds the greeting images, memes and quotes that chat apps like WhatsApp save into the photo library.
 * Mirrors Forwards.swift.
 *
 * A photo is only a candidate when it looks saved rather than taken: a still photo, not a screenshot or Live
 * Photo, with no location and a long side of at most [MAX_LONG_SIDE] pixels (chat apps shrink what they send;
 * phone cameras shoot far larger). On-device text recognition then decides: greeting words make it a
 * greeting, and a few short lines of text make it a meme or quote. Long text (a notice, a timetable) is left
 * alone, and so are photos of people with no text.
 */
object Forwards {
    const val MAX_LONG_SIDE = 2048
    const val MIN_WORDS = 6
    const val MAX_WORDS = 45

    enum class Kind { GREETING, TEXT_IMAGE, NONE }

    fun isCandidate(item: MediaItem): Boolean {
        val longSide = maxOf(item.width, item.height)
        return item.kind == MediaItem.Kind.PHOTO && !item.isScreenshot && !item.isLivePhoto &&
            item.latitude == null && !item.isProtected && longSide in 1..MAX_LONG_SIDE
    }

    private const val DAYS = "sunday|monday|tuesday|wednesday|thursday|friday|saturday"

    private val greetings: List<Regex> = listOf(
        """\b(good|gud|gd)\s*(morning|mrng|mng|night|nite|n8|evening|eve|afternoon|day)\b""",
        """\bsweet dreams\b""",
        """\bhave an? (nice|great|good|blessed|wonderful|lovely|happy) (day|weekend|week|evening|night|$DAYS)\b""",
        """\bhappy (birthday|b'?day|anniversary|diwali|deepavali|holi|dussehra|dasara|navratri|onam|pongal|sankranti|makar sankranti|ugadi|gudi padwa|eid|ramzan|christmas|new year|independence day|republic day|raksha bandhan|rakhi|janmashtami|ganesh chaturthi|vinayaka chavithi|lohri|baisakhi|vaisakhi|guru purnima|teachers'? day|mothers'? day|fathers'? day|friendship day|women'?s day|valentine'?s day|easter|durga puja|karva chauth|bhai dooj|dhanteras|weekend|$DAYS)\b""",
        """\b(shubh|subh) (prabhat|ratri|sandhya|deepavali|diwali|dhanteras|navratri|dussehra|sankranti)\b""",
        """\bsuprabhat\b""",
        """\b(jai (shri|sri|shree) (ram|krishna|ganesh|hanuman)|om namah shivaya|radhe radhe|jai mata di|har har mahadev|ganpati bappa morya)\b""",
        """\b(season'?s greetings|warm wishes|best wishes|wishing you|god bless( you)?|blessed (day|morning|$DAYS))\b""",
        """\b(forwarded as received|forwarded many times|share (this|it) with)\b""",
    ).map { Regex(it) }

    /** What the text read from a candidate makes it. [lines] is how many separate lines of text were found. */
    fun classify(text: String, lines: Int): Kind {
        val t = text.lowercase()
        if (greetings.any { it.containsMatchIn(t) }) return Kind.GREETING
        val words = t.split(Regex("""\s+""")).count { w -> w.any { it.isLetter() } }
        if (lines >= 2 && words in MIN_WORDS..MAX_WORDS) return Kind.TEXT_IMAGE
        return Kind.NONE
    }

    /** The forwards pile from items and what their text was classified as, oldest first. */
    fun pile(items: List<MediaItem>, kinds: Map<String, Kind>): Pile {
        val f = items.filter { isCandidate(it) && (kinds[it.id] ?: Kind.NONE) != Kind.NONE }
            .sortedWith(compareBy<MediaItem> { it.createdAtEpochSec }.thenBy { it.id })
        return Pile(PileKind.FORWARDS, f.map { it.id }, f.sumOf { it.bytes })
    }
}
