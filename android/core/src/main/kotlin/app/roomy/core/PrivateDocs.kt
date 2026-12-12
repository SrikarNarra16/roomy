package app.roomy.core

/**
 * Spots photos of identity documents and cards (Aadhaar, PAN, passport, driving licence, voter ID, bank cards
 * and bank details) from the text read on the device, so the app can offer to move them to the Hidden album.
 * Mirrors PrivateDocs.swift.
 *
 * Each rule needs two signals, such as a document's own title and a field it always carries, or a number
 * whose check digit is valid and words that go with it. One word alone (a chat that says "link your Aadhaar",
 * a news story about the Election Commission) is never enough. Nothing here deletes anything.
 */
object PrivateDocs {
    enum class Kind { AADHAAR, PAN, PASSPORT, DRIVING_LICENCE, VOTER_ID, BANK_CARD, BANK_DETAILS, NONE }

    /** A short label for the badge on each photo. */
    fun label(kind: Kind): String = when (kind) {
        Kind.AADHAAR -> "Aadhaar"
        Kind.PAN -> "PAN"
        Kind.PASSPORT -> "Passport"
        Kind.DRIVING_LICENCE -> "Licence"
        Kind.VOTER_ID -> "Voter ID"
        Kind.BANK_CARD -> "Card"
        Kind.BANK_DETAILS -> "Bank"
        Kind.NONE -> ""
    }

    private fun r(p: String) = Regex(p)

    private val idFields = r("""\b(dob|d\.o\.b|date of birth|year of birth|yob|male|female|government of india|govt\.? of india|enrolment|enrollment)\b""")
    private val aadhaarWords = r("""\b(aadhaar|aadhar|uidai|unique identification authority)\b""")
    private val aadhaarNumber = r("""(?<!\d)([2-9]\d{3})\s?(\d{4})\s?(\d{4})(?!\d)""")

    private val panTitle = r("""\b(income tax department|permanent account number)\b""")
    private val panNumber = r("""\b[a-z]{3}[pcfhatbljg][a-z]\d{4}[a-z]\b""")
    private val panFields = r("""\b(father'?s name|date of birth|signature)\b""")

    private val passportWord = r("""\bpassport\b""")
    private val passportFields = r("""\b(republic of india|nationality|date of expiry|place of birth|place of issue)\b""")
    private val mrz = r("""(?m)^p<[a-z]{3}""")

    private val licenceWords = r("""\b(driving licen[cs]e|driving license|dl no)\b""")
    private val licenceFields = r("""\b(dob|date of birth|valid till|validity|blood group|date of issue|issue date|s/d/w|son of|cov)\b""")

    private val voterCard = r("""\belector'?s? photo identity card\b""")
    private val voterTitle = r("""\belection commission of india\b""")
    private val voterFields = r("""\b(elector'?s? name|father'?s name|husband'?s name|sex|date of birth|age as on)\b""")

    private val cardNumber = r("""(?<!\d)(\d{4}[ -]?\d{4}[ -]?\d{4}[ -]?\d{1,7})(?!\d)""")
    private val cardWords = r("""\b(valid thru|valid through|valid from|valid upto|expiry|exp|visa|mastercard|rupay|maestro|amex|american express|debit|credit|card ?holder|platinum)\b""")
    private val cardBack = r("""\b(this card is (the )?property of|authori[sz]ed signature|cvv)\b""")
    private val bankWords = r("""\b(bank|card)\b""")

    private val ifsc = r("""\b(ifsc|ifs code|[a-z]{4}0[a-z0-9]{6})\b""")
    private val accountWords = r("""\b(account (no|number)|a/c( no)?|acc(ount)? no)\b""")
    private val accountNumber = r("""(?<!\d)\d{9,18}(?!\d)""")

    /** What the text read from a photo makes it. */
    fun classify(text: String): Kind {
        val t = text.lowercase()
        if (t.isBlank()) return Kind.NONE
        if (hasCardNumber(t) && cardWords.containsMatchIn(t)) return Kind.BANK_CARD
        if (cardBack.containsMatchIn(t) && bankWords.containsMatchIn(t)) return Kind.BANK_CARD
        val validAadhaar = aadhaarNumber.findAll(t).any { verhoeff(it.groupValues.drop(1).joinToString("")) }
        if (idFields.containsMatchIn(t) && (aadhaarWords.containsMatchIn(t) || validAadhaar)) return Kind.AADHAAR
        if (panNumber.containsMatchIn(t) && (panTitle.containsMatchIn(t) || panFields.containsMatchIn(t))) return Kind.PAN
        if (t.contains("income tax department") && t.contains("permanent account number")) return Kind.PAN
        if (mrz.containsMatchIn(t) || (passportWord.containsMatchIn(t) && passportFields.containsMatchIn(t))) return Kind.PASSPORT
        if (licenceWords.containsMatchIn(t) && licenceFields.containsMatchIn(t)) return Kind.DRIVING_LICENCE
        if (voterCard.containsMatchIn(t) || (voterTitle.containsMatchIn(t) && voterFields.containsMatchIn(t))) return Kind.VOTER_ID
        if (ifsc.containsMatchIn(t) && accountWords.containsMatchIn(t) && accountNumber.containsMatchIn(t)) return Kind.BANK_DETAILS
        return Kind.NONE
    }

    private fun hasCardNumber(t: String): Boolean = cardNumber.findAll(t).any { m ->
        val digits = m.value.filter { it.isDigit() }
        digits.length in 13..19 && luhn(digits)
    }

    /** The Luhn check that every payment card number passes. */
    fun luhn(digits: String): Boolean {
        if (digits.isEmpty() || digits.any { !it.isDigit() }) return false
        var sum = 0
        digits.reversed().forEachIndexed { i, c ->
            var d = c - '0'
            if (i % 2 == 1) { d *= 2; if (d > 9) d -= 9 }
            sum += d
        }
        return sum % 10 == 0
    }

    private val vd = arrayOf(
        intArrayOf(0, 1, 2, 3, 4, 5, 6, 7, 8, 9), intArrayOf(1, 2, 3, 4, 0, 6, 7, 8, 9, 5),
        intArrayOf(2, 3, 4, 0, 1, 7, 8, 9, 5, 6), intArrayOf(3, 4, 0, 1, 2, 8, 9, 5, 6, 7),
        intArrayOf(4, 0, 1, 2, 3, 9, 5, 6, 7, 8), intArrayOf(5, 9, 8, 7, 6, 0, 4, 3, 2, 1),
        intArrayOf(6, 5, 9, 8, 7, 1, 0, 4, 3, 2), intArrayOf(7, 6, 5, 9, 8, 2, 1, 0, 4, 3),
        intArrayOf(8, 7, 6, 5, 9, 3, 2, 1, 0, 4), intArrayOf(9, 8, 7, 6, 5, 4, 3, 2, 1, 0))
    private val vp = arrayOf(
        intArrayOf(0, 1, 2, 3, 4, 5, 6, 7, 8, 9), intArrayOf(1, 5, 7, 6, 2, 8, 3, 0, 9, 4),
        intArrayOf(5, 8, 0, 3, 7, 9, 6, 1, 4, 2), intArrayOf(8, 9, 1, 6, 0, 4, 3, 5, 2, 7),
        intArrayOf(9, 4, 5, 3, 1, 2, 7, 8, 6, 0), intArrayOf(4, 2, 8, 6, 5, 7, 0, 9, 1, 3),
        intArrayOf(2, 7, 9, 3, 8, 0, 6, 4, 1, 5), intArrayOf(7, 0, 4, 6, 9, 1, 3, 2, 5, 8))

    /** The Verhoeff check that every Aadhaar number passes. */
    fun verhoeff(digits: String): Boolean {
        if (digits.isEmpty() || digits.any { !it.isDigit() }) return false
        var c = 0
        digits.reversed().forEachIndexed { i, ch -> c = vd[c][vp[i % 8][ch - '0']] }
        return c == 0
    }

    /** The photos found, newest first, leaving out any the person said aren't private. */
    fun ids(items: List<MediaItem>, kinds: Map<String, Kind>, notPrivate: Set<String>): List<String> =
        items.filter { (kinds[it.id] ?: Kind.NONE) != Kind.NONE && it.id !in notPrivate && !it.isHidden }
            .sortedWith(compareByDescending<MediaItem> { it.createdAtEpochSec }.thenBy { it.id })
            .map { it.id }
}
