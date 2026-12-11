package app.roomy.core

import kotlin.math.sqrt

/** Hamming distance between two 64-bit perceptual hashes (dHash). */
fun hamming(a: Long, b: Long): Int = java.lang.Long.bitCount(a xor b)

/**
 * 64-bit difference hash from a 9x8 grayscale thumbnail (row-major, 72 values 0..255).
 * Bit i is set when pixel (x, y) is brighter than pixel (x+1, y).
 */
fun dHash(gray9x8: IntArray): Long {
    require(gray9x8.size == 72) { "Need a 9x8 grayscale thumbnail" }
    var h = 0L
    var bit = 0
    for (y in 0 until 8) for (x in 0 until 8) {
        if (gray9x8[y * 9 + x] > gray9x8[y * 9 + x + 1]) h = h or (1L shl bit)
        bit++
    }
    return h
}

/** Cosine distance (1 - cosine similarity) between two embeddings. */
fun cosineDistance(a: FloatArray, b: FloatArray): Double {
    require(a.size == b.size && a.isNotEmpty()) { "Embedding size mismatch" }
    var dot = 0.0; var na = 0.0; var nb = 0.0
    for (i in a.indices) { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    if (na == 0.0 || nb == 0.0) return 1.0
    return 1.0 - dot / (sqrt(na) * sqrt(nb))
}

/** A photo plus what clustering needs. [distanceTo] abstracts dHash or embedding distance. */
data class Clusterable(val id: String, val createdAtEpochSec: Long)

/**
 * Groups look-alike photos. Two photos join the same group when they were taken within [maxGapSec] of each other
 * (by time order) and [isSimilar] says so. Uses union-find over a sliding time window, so it is O(n * window).
 * Output: groups of 2+ ids, each sorted by time then id, groups sorted by their first photo's time.
 */
fun clusterSimilar(
    items: List<Clusterable>,
    maxGapSec: Long,
    isSimilar: (String, String) -> Boolean,
): List<List<String>> {
    val sorted = items.sortedWith(compareBy<Clusterable> { it.createdAtEpochSec }.thenBy { it.id })
    val parent = IntArray(sorted.size) { it }
    fun find(i: Int): Int { var x = i; while (parent[x] != x) { parent[x] = parent[parent[x]]; x = parent[x] }; return x }
    fun union(a: Int, b: Int) { val ra = find(a); val rb = find(b); if (ra != rb) parent[maxOf(ra, rb)] = minOf(ra, rb) }
    for (i in sorted.indices) {
        var j = i + 1
        while (j < sorted.size && sorted[j].createdAtEpochSec - sorted[i].createdAtEpochSec <= maxGapSec) {
            if (isSimilar(sorted[i].id, sorted[j].id)) union(i, j)
            j++
        }
    }
    val groups = LinkedHashMap<Int, MutableList<String>>()
    for (i in sorted.indices) groups.getOrPut(find(i)) { mutableListOf() }.add(sorted[i].id)
    return groups.values.filter { it.size >= 2 }
}
