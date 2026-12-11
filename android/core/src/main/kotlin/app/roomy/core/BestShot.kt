package app.roomy.core

import kotlin.math.ln

/**
 * Picks which photo to keep in a look-alike group. Favourites/keep-forever always win.
 * Otherwise score = 0.45*sharpnessNorm + 0.30*aesthetics + 0.15*eyesOpen + 0.10*resolutionNorm,
 * with missing signals replaced by the group's neutral value 0.5. Ties go to the newer photo, then the smaller id.
 */
object BestShot {
    const val W_SHARP = 0.45
    const val W_AESTHETIC = 0.30
    const val W_EYES = 0.15
    const val W_RES = 0.10

    data class Candidate(val item: MediaItem, val signals: QualitySignals)
    data class Result(val keepId: String, val deleteIds: List<String>, val scores: Map<String, Double>)

    fun pick(group: List<Candidate>): Result {
        require(group.size >= 2) { "A group needs at least two photos" }
        val maxSharp = group.maxOf { ln(1.0 + it.signals.sharpness.coerceAtLeast(0.0)) }.takeIf { it > 0 } ?: 1.0
        val maxPixels = group.maxOf { it.item.width.toLong() * it.item.height }.takeIf { it > 0 } ?: 1L
        val scores = group.associate { c ->
            val sharp = ln(1.0 + c.signals.sharpness.coerceAtLeast(0.0)) / maxSharp
            val res = (c.item.width.toLong() * c.item.height).toDouble() / maxPixels
            val s = W_SHARP * sharp + W_AESTHETIC * (c.signals.aesthetics ?: 0.5) +
                W_EYES * (c.signals.eyesOpen ?: 0.5) + W_RES * res
            c.item.id to round4(s)
        }
        val protected = group.filter { it.item.isProtected }
        val pool = protected.ifEmpty { group }
        val keep = pool.sortedWith(
            compareByDescending<Candidate> { scores.getValue(it.item.id) }
                .thenByDescending { it.item.createdAtEpochSec }
                .thenBy { it.item.id }
        ).first().item.id
        val deletes = group.filter { it.item.id != keep && !it.item.isProtected }.map { it.item.id }.sorted()
        return Result(keep, deletes, scores)
    }

    private fun round4(d: Double) = Math.round(d * 10_000.0) / 10_000.0
}

/** Blur and accident detection thresholds. Sharpness is variance of the Laplacian on a 512px-long-edge grayscale. */
object Blur {
    const val BLURRY_BELOW = 60.0
    const val DARK_BELOW = 0.06

    fun isBlurry(s: QualitySignals) = s.sharpness < BLURRY_BELOW
    fun isAccidental(s: QualitySignals) = (s.brightness ?: 1.0) < DARK_BELOW

    /** Variance of the 4-neighbour Laplacian over a grayscale image (values 0..255), border pixels skipped. */
    fun laplacianVariance(gray: IntArray, width: Int, height: Int): Double {
        require(gray.size == width * height && width >= 3 && height >= 3) { "Bad image size" }
        var sum = 0.0; var sumSq = 0.0; var n = 0
        for (y in 1 until height - 1) for (x in 1 until width - 1) {
            val c = gray[y * width + x]
            val lap = (gray[(y - 1) * width + x] + gray[(y + 1) * width + x] +
                gray[y * width + x - 1] + gray[y * width + x + 1] - 4 * c).toDouble()
            sum += lap; sumSq += lap * lap; n++
        }
        val mean = sum / n
        return sumSq / n - mean * mean
    }
}
