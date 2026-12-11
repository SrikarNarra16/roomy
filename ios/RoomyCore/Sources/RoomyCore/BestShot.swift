import Foundation

/// Picks which photo to keep in a look-alike group. Protected photos always win. Mirrors BestShot.kt.
public enum BestShot {
    public static let wSharp = 0.45, wAesthetic = 0.30, wEyes = 0.15, wRes = 0.10

    public struct Candidate: Sendable {
        public var item: MediaItem
        public var signals: QualitySignals
        public init(item: MediaItem, signals: QualitySignals) { self.item = item; self.signals = signals }
    }

    public struct Result: Sendable, Equatable {
        public var keepId: String
        public var deleteIds: [String]
        public var scores: [String: Double]
    }

    public static func pick(_ group: [Candidate]) -> Result {
        precondition(group.count >= 2, "A group needs at least two photos")
        let logSharp = { (c: Candidate) in log(1 + max(c.signals.sharpness, 0)) }
        let maxSharpRaw = group.map(logSharp).max() ?? 0
        let maxSharp = maxSharpRaw > 0 ? maxSharpRaw : 1
        let maxPixelsRaw = group.map { Int64($0.item.width) * Int64($0.item.height) }.max() ?? 0
        let maxPixels = maxPixelsRaw > 0 ? maxPixelsRaw : 1
        var scores: [String: Double] = [:]
        for c in group {
            let sharp = logSharp(c) / maxSharp
            let res = Double(Int64(c.item.width) * Int64(c.item.height)) / Double(maxPixels)
            let s = wSharp * sharp + wAesthetic * (c.signals.aesthetics ?? 0.5)
                + wEyes * (c.signals.eyesOpen ?? 0.5) + wRes * res
            scores[c.item.id] = round4(s)
        }
        let protected = group.filter { $0.item.isProtected }
        let pool = protected.isEmpty ? group : protected
        let keep = pool.sorted { a, b in
            let sa = scores[a.item.id]!, sb = scores[b.item.id]!
            if sa != sb { return sa > sb }
            if a.item.createdAt != b.item.createdAt { return a.item.createdAt > b.item.createdAt }
            return a.item.id < b.item.id
        }[0].item.id
        let deletes = group.filter { $0.item.id != keep && !$0.item.isProtected }.map(\.item.id).sorted()
        return Result(keepId: keep, deleteIds: deletes, scores: scores)
    }

    /// Half-up rounding to 4 places, matching Kotlin's Math.round(d * 10000) / 10000.
    static func round4(_ d: Double) -> Double { (d * 10_000 + 0.5).rounded(.down) / 10_000 }
}

/// Blur and accident detection. Sharpness is the variance of the Laplacian on a 512px-long-edge grayscale.
public enum Blur {
    public static let blurryBelow = 60.0
    public static let darkBelow = 0.06
    /// A photo only counts as blurry when even its sharpest area is soft. A sharp subject in front of a
    /// soft background (portrait mode, sky, fog, snow) has one crisp tile and is never flagged.
    public static let sharpestAreaBelow = 120.0
    /// Apple's aesthetics score (iOS 18+) at or above this means the shot looks deliberate, blur or not.
    public static let goodLookingAtLeast = 0.6
    /// A dark photo with real light sources in it (street lamps, fireworks, the moon) is a night shot,
    /// not a pocket shot. Pocket shots have almost no bright pixels.
    public static let nightHighlightsAtLeast = 0.002
    /// Bright enough to count as a light source, on a 0...255 scale.
    public static let highlightLevel = 200

    public static func isBlurry(_ s: QualitySignals) -> Bool { s.sharpness < blurryBelow }
    public static func isAccidental(_ s: QualitySignals) -> Bool { (s.brightness ?? 1) < darkBelow }

    /// The rule Roomy uses: soft overall, soft everywhere, and not a shot Apple's model rates as good.
    /// Missing signals never make a photo look worse.
    public static func isBlurry(sharpness: Double, sharpestArea: Double?, aesthetics: Double?) -> Bool {
        guard sharpness < blurryBelow else { return false }
        if let sharpestArea, sharpestArea >= sharpestAreaBelow { return false }
        if let aesthetics, aesthetics >= goodLookingAtLeast { return false }
        return true
    }

    /// Nearly black and without light sources: a photo taken by accident in a pocket or bag.
    public static func isAccidentallyDark(brightness: Double, highlights: Double?) -> Bool {
        guard brightness < darkBelow else { return false }
        if let highlights, highlights >= nightHighlightsAtLeast { return false }
        return true
    }

    /// Laplacian variance of the sharpest cell in a `grid` x `grid` split of the image.
    public static func sharpestArea(_ gray: [Int], width: Int, height: Int, grid: Int = 4) -> Double {
        precondition(gray.count == width * height, "Bad image size")
        let cw = width / grid, ch = height / grid
        guard cw >= 3, ch >= 3 else { return laplacianVariance(gray, width: width, height: height) }
        var best = 0.0
        for gy in 0..<grid {
            for gx in 0..<grid {
                var cell = [Int](repeating: 0, count: cw * ch)
                for y in 0..<ch {
                    let row = (gy * ch + y) * width + gx * cw
                    for x in 0..<cw { cell[y * cw + x] = gray[row + x] }
                }
                best = max(best, laplacianVariance(cell, width: cw, height: ch))
            }
        }
        return best
    }

    /// Share of pixels at or above `highlightLevel`.
    public static func highlights(_ gray: [Int]) -> Double {
        guard !gray.isEmpty else { return 0 }
        return Double(gray.reduce(0) { $0 + ($1 >= highlightLevel ? 1 : 0) }) / Double(gray.count)
    }

    /// Variance of the 4-neighbour Laplacian over a grayscale image (0...255), border pixels skipped.
    public static func laplacianVariance(_ gray: [Int], width: Int, height: Int) -> Double {
        precondition(gray.count == width * height && width >= 3 && height >= 3, "Bad image size")
        var sum = 0.0, sumSq = 0.0, n = 0.0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let c = gray[y * width + x]
                let lap = Double(gray[(y - 1) * width + x] + gray[(y + 1) * width + x]
                    + gray[y * width + x - 1] + gray[y * width + x + 1] - 4 * c)
                sum += lap; sumSq += lap * lap; n += 1
            }
        }
        let mean = sum / n
        return sumSq / n - mean * mean
    }
}
