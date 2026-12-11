package app.roomy.core

/**
 * Cloud storage plan check: "if you free X, which plan do you need?". Prices are US list prices in cents per month,
 * set from the app's config so they can be updated without a release. Sizes are in decimal GB as the providers sell them.
 */
data class CloudPlan(val provider: String, val name: String, val gb: Int, val usdCentsPerMonth: Int)

object CloudPlans {
    val ICLOUD = listOf(
        CloudPlan("iCloud", "Free", 5, 0),
        CloudPlan("iCloud", "iCloud+ 50 GB", 50, 99),
        CloudPlan("iCloud", "iCloud+ 200 GB", 200, 299),
        CloudPlan("iCloud", "iCloud+ 2 TB", 2000, 999),
        CloudPlan("iCloud", "iCloud+ 6 TB", 6000, 2999),
        CloudPlan("iCloud", "iCloud+ 12 TB", 12000, 5999),
    )
    val GOOGLE_ONE = listOf(
        CloudPlan("Google", "Free", 15, 0),
        CloudPlan("Google", "Basic 100 GB", 100, 199),
        CloudPlan("Google", "Premium 2 TB", 2000, 999),
    )

    private const val GB = 1_000_000_000L

    /** Smallest plan that fits [usedBytes], or the largest plan if nothing fits. */
    fun planFor(usedBytes: Long, plans: List<CloudPlan>): CloudPlan =
        plans.sortedBy { it.gb }.firstOrNull { usedBytes <= it.gb * GB } ?: plans.maxBy { it.gb }

    data class Saving(val before: CloudPlan, val after: CloudPlan, val usdCentsPerYear: Int)

    /** What freeing [freedBytes] would save per year, or null if the plan doesn't change. */
    fun saving(usedBytes: Long, freedBytes: Long, plans: List<CloudPlan>): Saving? {
        val before = planFor(usedBytes, plans)
        val after = planFor((usedBytes - freedBytes).coerceAtLeast(0), plans)
        if (after == before) return null
        return Saving(before, after, (before.usdCentsPerMonth - after.usdCentsPerMonth) * 12)
    }
}
