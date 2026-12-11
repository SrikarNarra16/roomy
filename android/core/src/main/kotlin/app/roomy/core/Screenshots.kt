package app.roomy.core

/**
 * Classifies screenshot text (from on-device OCR) into short-lived kinds, so old ones can be suggested.
 * Rules are keyword-based, case-insensitive, and checked in order; the first match wins.
 */
object ScreenshotRules {
    enum class Kind(val expiresAfterDays: Int) {
        OTP(1), BOARDING_PASS(14), TICKET(14), DELIVERY(30), QR_PAYMENT(30), RECEIPT(90), NONE(Int.MAX_VALUE)
    }

    private val rules: List<Pair<Kind, List<Regex>>> = listOf(
        Kind.OTP to listOf(
            Regex("""\b(otp|one[- ]time (pass)?code|verification code|security code|login code)\b"""),
            Regex("""\bcode\b.{0,20}\b\d{4,8}\b"""),
        ),
        Kind.BOARDING_PASS to listOf(
            Regex("""\bboarding pass\b"""),
            Regex("""\bgate\b.*\bseat\b|\bseat\b.*\bgate\b"""),
            Regex("""\bpnr\b"""),
        ),
        Kind.TICKET to listOf(
            Regex("""\b(e-?ticket|admit one|booking id|showtime|screen \d+|platform \d+|coach [a-z]?\d+)\b"""),
        ),
        Kind.DELIVERY to listOf(
            Regex("""\b(out for delivery|order (has been )?(shipped|delivered|placed)|tracking (number|id)|arriving (today|tomorrow))\b"""),
        ),
        Kind.QR_PAYMENT to listOf(
            Regex("""\b(scan (to|and) pay|upi id|payment successful|paid to|transaction id|utr)\b"""),
        ),
        Kind.RECEIPT to listOf(
            Regex("""\b(subtotal|grand total|invoice (no|number)|gst(in)?|vat|receipt)\b"""),
        ),
    )

    fun classify(text: String): Kind {
        val t = text.lowercase()
        for ((kind, patterns) in rules) if (patterns.any { it.containsMatchIn(t) }) return kind
        return Kind.NONE
    }

    /** True when a screenshot of [kind] taken at [createdAt] is past its useful life at [now]. */
    fun isExpired(kind: Kind, createdAtEpochSec: Long, nowEpochSec: Long): Boolean {
        if (kind == Kind.NONE) return false
        return nowEpochSec - createdAtEpochSec >= kind.expiresAfterDays * 86_400L
    }
}
