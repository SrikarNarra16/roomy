import Foundation

/// Hamming distance between two 64-bit perceptual hashes.
public func hamming(_ a: UInt64, _ b: UInt64) -> Int { (a ^ b).nonzeroBitCount }

/// 64-bit difference hash from a 9x8 grayscale thumbnail (row-major, 72 values 0...255).
/// Bit i is set when pixel (x, y) is brighter than pixel (x+1, y). Same bit order as dHash in Similarity.kt.
public func dHash(_ gray9x8: [Int]) -> UInt64 {
    precondition(gray9x8.count == 72, "Need a 9x8 grayscale thumbnail")
    var h: UInt64 = 0
    var bit: UInt64 = 0
    for y in 0..<8 {
        for x in 0..<8 {
            if gray9x8[y * 9 + x] > gray9x8[y * 9 + x + 1] { h |= (1 << bit) }
            bit += 1
        }
    }
    return h
}

/// Cosine distance (1 - cosine similarity) between two embeddings.
public func cosineDistance(_ a: [Float], _ b: [Float]) -> Double {
    precondition(a.count == b.count && !a.isEmpty, "Embedding size mismatch")
    var dot = 0.0, na = 0.0, nb = 0.0
    for i in a.indices {
        let x = Double(a[i]), y = Double(b[i])
        dot += x * y; na += x * x; nb += y * y
    }
    if na == 0 || nb == 0 { return 1 }
    return 1 - dot / (na.squareRoot() * nb.squareRoot())
}

public struct Clusterable: Hashable, Sendable {
    public var id: String
    public var createdAt: Int64
    public init(id: String, createdAt: Int64) { self.id = id; self.createdAt = createdAt }
}

/// Groups look-alike photos taken within `maxGapSec` of each other where `isSimilar` agrees.
/// Union-find over a time window. Output: groups of 2+ ids sorted by time then id, ordered by first photo's time.
public func clusterSimilar(_ items: [Clusterable], maxGapSec: Int64,
                           isSimilar: (String, String) -> Bool) -> [[String]] {
    let sorted = items.sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
    var parent = Array(sorted.indices)
    func find(_ i: Int) -> Int {
        var x = i
        while parent[x] != x { parent[x] = parent[parent[x]]; x = parent[x] }
        return x
    }
    func union(_ a: Int, _ b: Int) {
        let ra = find(a), rb = find(b)
        if ra != rb { parent[max(ra, rb)] = min(ra, rb) }
    }
    for i in sorted.indices {
        var j = i + 1
        while j < sorted.count && sorted[j].createdAt - sorted[i].createdAt <= maxGapSec {
            if isSimilar(sorted[i].id, sorted[j].id) { union(i, j) }
            j += 1
        }
    }
    var order: [Int] = []
    var groups: [Int: [String]] = [:]
    for i in sorted.indices {
        let r = find(i)
        if groups[r] == nil { order.append(r); groups[r] = [] }
        groups[r]!.append(sorted[i].id)
    }
    return order.compactMap { groups[$0] }.filter { $0.count >= 2 }
}
