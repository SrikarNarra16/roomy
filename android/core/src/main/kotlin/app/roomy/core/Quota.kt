package app.roomy.core

/**
 * Free-tier daily allowances. Days are the user's local calendar day, passed in as an ISO date string ("2026-12-11")
 * so the logic stays time-zone free. Pro users are never limited. Deleting by hand is never limited.
 */
data class QuotaState(val day: String, val smartGroupsUsed: Int = 0, val compressionsUsed: Int = 0)

object Quota {
    const val FREE_SMART_GROUPS_PER_DAY = 20
    const val FREE_COMPRESSIONS_PER_DAY = 3

    enum class Feature { SMART_GROUP, COMPRESSION }

    fun rollover(state: QuotaState, today: String) = if (state.day == today) state else QuotaState(today)

    fun remaining(state: QuotaState, today: String, feature: Feature, isPro: Boolean): Int {
        if (isPro) return Int.MAX_VALUE
        val s = rollover(state, today)
        return when (feature) {
            Feature.SMART_GROUP -> FREE_SMART_GROUPS_PER_DAY - s.smartGroupsUsed
            Feature.COMPRESSION -> FREE_COMPRESSIONS_PER_DAY - s.compressionsUsed
        }.coerceAtLeast(0)
    }

    /** Records [count] uses; returns the new state, or null if the free allowance would be exceeded. */
    fun consume(state: QuotaState, today: String, feature: Feature, count: Int, isPro: Boolean): QuotaState? {
        require(count > 0)
        val s = rollover(state, today)
        if (isPro) return s
        if (remaining(s, today, feature, false) < count) return null
        return when (feature) {
            Feature.SMART_GROUP -> s.copy(smartGroupsUsed = s.smartGroupsUsed + count)
            Feature.COMPRESSION -> s.copy(compressionsUsed = s.compressionsUsed + count)
        }
    }
}
