import Foundation

/// The smart piles on Home with how much room each could make. Mirrors Piles.kt.
public enum PileKind: Int, CaseIterable, Sendable { case similar, blurry, screenshots, expiredScreenshots, largeVideos, livePhotos, forwards }

public struct Pile: Equatable, Sendable {
    public var kind: PileKind
    public var itemIds: [String]
    public var reclaimableBytes: Int64
    public init(kind: PileKind, itemIds: [String], reclaimableBytes: Int64) {
        self.kind = kind; self.itemIds = itemIds; self.reclaimableBytes = reclaimableBytes
    }
}

public enum Piles {
    public static let largeVideoBytes: Int64 = 100_000_000
    public static let compressionSavingRatio = 0.5

    private static func byTime(_ a: MediaItem, _ b: MediaItem) -> Bool { (a.createdAt, a.id) < (b.createdAt, b.id) }

    public static func largeVideos(_ items: [MediaItem]) -> Pile {
        let vids = items.filter { $0.kind == .video && !$0.isProtected && $0.bytes >= largeVideoBytes }
            .sorted { $0.bytes != $1.bytes ? $0.bytes > $1.bytes : $0.id < $1.id }
        return Pile(kind: .largeVideos, itemIds: vids.map(\.id),
                    reclaimableBytes: vids.reduce(0) { $0 + Int64(Double($1.bytes) * compressionSavingRatio) })
    }

    public static func livePhotos(_ items: [MediaItem]) -> Pile {
        let live = items.filter { $0.isLivePhoto && !$0.isProtected && $0.livePhotoVideoBytes > 0 }.sorted(by: byTime)
        return Pile(kind: .livePhotos, itemIds: live.map(\.id), reclaimableBytes: live.reduce(0) { $0 + $1.livePhotoVideoBytes })
    }

    public static func screenshots(_ items: [MediaItem]) -> Pile {
        let s = items.filter { $0.isScreenshot && !$0.isProtected }.sorted(by: byTime)
        return Pile(kind: .screenshots, itemIds: s.map(\.id), reclaimableBytes: s.reduce(0) { $0 + $1.bytes })
    }

    public static func similar(_ results: [BestShot.Result], byId: [String: MediaItem]) -> Pile {
        let ids = results.flatMap(\.deleteIds)
        return Pile(kind: .similar, itemIds: ids, reclaimableBytes: ids.reduce(0) { $0 + (byId[$1]?.bytes ?? 0) })
    }

    /// Counts each item once across piles, preferring full deletes over compress/convert savings.
    public static func total(_ piles: [Pile]) -> Int64 {
        var seen = Set<String>()
        var sum: Int64 = 0
        let ordered = piles.enumerated().sorted { a, b in
            let ka = (a.element.kind == .largeVideos || a.element.kind == .livePhotos) ? 1 : 0
            let kb = (b.element.kind == .largeVideos || b.element.kind == .livePhotos) ? 1 : 0
            return ka != kb ? ka < kb : a.offset < b.offset // stable, like Kotlin's sortedBy
        }.map(\.element)
        for p in ordered {
            let per = p.itemIds.isEmpty ? 0 : p.reclaimableBytes / Int64(p.itemIds.count)
            for id in p.itemIds where seen.insert(id).inserted { sum += per }
        }
        return sum
    }
}
