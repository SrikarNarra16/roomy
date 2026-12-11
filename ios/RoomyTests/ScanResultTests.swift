import XCTest
import RoomyCore
@testable import Roomy

/// How a scan's results change after deletes, favourites and keep-forever, and how room is counted.
final class ScanResultTests: XCTestCase {
    private func sample() -> ScanResult {
        var r = ScanResult()
        let items = [
            MediaItem(id: "a", kind: .photo, bytes: 4_000_000, createdAt: 100),
            MediaItem(id: "b", kind: .photo, bytes: 3_000_000, createdAt: 101),
            MediaItem(id: "c", kind: .photo, bytes: 2_000_000, createdAt: 102),
            MediaItem(id: "s", kind: .photo, bytes: 1_000_000, createdAt: 200, isScreenshot: true),
            MediaItem(id: "v", kind: .video, bytes: 400_000_000, createdAt: 300),
            MediaItem(id: "l", kind: .photo, bytes: 5_000_000, createdAt: 400, isLivePhoto: true, livePhotoVideoBytes: 2_000_000),
        ]
        for m in items { r.items[m.id] = m }
        r.orderedIds = items.reversed().map(\.id)
        r.libraryBytes = items.reduce(0) { $0 + $1.bytes }
        r.groups = [SimilarGroup(id: "a", kind: .photos, ids: ["a", "b", "c"], keepId: "a", deleteIds: ["b", "c"],
                                 reclaimableBytes: 5_000_000)]
        r.piles[.similar] = Pile(kind: .similar, itemIds: ["b", "c"], reclaimableBytes: 5_000_000)
        // "c" is also blurry: it must only be counted once.
        r.piles[.blurry] = Pile(kind: .blurry, itemIds: ["c"], reclaimableBytes: 2_000_000)
        r.piles[.screenshots] = Pile(kind: .screenshots, itemIds: ["s"], reclaimableBytes: 1_000_000)
        r.piles[.largeVideos] = Pile(kind: .largeVideos, itemIds: ["v"], reclaimableBytes: 200_000_000)
        r.piles[.livePhotos] = Pile(kind: .livePhotos, itemIds: ["l"], reclaimableBytes: 2_000_000)
        return r
    }

    func testRoomCountsEachItemOnceAtItsOwnSize() {
        // b + c + s as deletes, half of v, the moving part of l.
        XCTAssertEqual(sample().reclaimableBytes, 3_000_000 + 2_000_000 + 1_000_000 + 200_000_000 + 2_000_000)
    }

    func testRoomUsesExactSizesNotPileAverages() {
        var r = sample()
        // A screenshot that's also expired is counted once, at its own size.
        r.items["s2"] = MediaItem(id: "s2", kind: .photo, bytes: 9_000_000, createdAt: 201, isScreenshot: true)
        r.piles[.screenshots] = Pile(kind: .screenshots, itemIds: ["s", "s2"], reclaimableBytes: 10_000_000)
        r.piles[.expiredScreenshots] = Pile(kind: .expiredScreenshots, itemIds: ["s2"], reclaimableBytes: 9_000_000)
        XCTAssertEqual(r.reclaimableBytes, 3_000_000 + 2_000_000 + 10_000_000 + 200_000_000 + 2_000_000)
    }

    func testDeleteRemovesEverywhereAndUpdatesCounts() {
        var r = sample()
        r.remove(["c", "v"])
        XCTAssertNil(r.items["c"])
        XCTAssertFalse(r.orderedIds.contains("c"))
        XCTAssertEqual(r.libraryBytes, 4_000_000 + 3_000_000 + 1_000_000 + 5_000_000)
        XCTAssertEqual(r.groups.first?.deleteIds, ["b"])
        XCTAssertEqual(r.piles[.similar]?.itemIds, ["b"])
        XCTAssertEqual(r.piles[.similar]?.reclaimableBytes, 3_000_000)
        XCTAssertEqual(r.piles[.blurry]?.itemIds, [])
        XCTAssertEqual(r.piles[.largeVideos]?.reclaimableBytes, 0)
        XCTAssertEqual(r.reclaimableBytes, 3_000_000 + 1_000_000 + 2_000_000)
    }

    func testDeletingTheKeptShotDropsTheGroup() {
        var r = sample()
        r.remove(["a"])
        XCTAssertTrue(r.groups.isEmpty)
        XCTAssertEqual(r.piles[.similar]?.itemIds, [])
    }

    func testUnsuggestKeepsThePhotoButTakesItOutOfPiles() {
        var r = sample()
        r.unsuggest(["c", "l"])
        XCTAssertNotNil(r.items["c"], "a favourite stays in the library")
        XCTAssertTrue(r.orderedIds.contains("c"))
        XCTAssertEqual(r.groups.first?.ids, ["a", "b"])
        XCTAssertEqual(r.groups.first?.deleteIds, ["b"])
        XCTAssertEqual(r.groups.first?.reclaimableBytes, 3_000_000)
        XCTAssertEqual(r.piles[.blurry]?.itemIds, [])
        XCTAssertEqual(r.piles[.livePhotos]?.reclaimableBytes, 0)
        XCTAssertFalse(r.suggestedIds.contains("c"))
        XCTAssertFalse(r.suggestedIds.contains("l"))
        XCTAssertEqual(r.reclaimableBytes, 3_000_000 + 1_000_000 + 200_000_000)
    }

    func testUnsuggestingTheLastOtherShotDropsTheGroup() {
        var r = sample()
        r.unsuggest(["b", "c"])
        XCTAssertTrue(r.groups.isEmpty)
        XCTAssertEqual(r.piles[.similar]?.reclaimableBytes, 0)
    }

    func testUnsuggestingTheKeptShotKeepsTheGroup() {
        var r = sample()
        r.unsuggest(["a"])
        XCTAssertEqual(r.groups.first?.keepId, "a")
        XCTAssertEqual(r.groups.first?.deleteIds, ["b", "c"])
    }

    func testRemovingNothingChangesNothing() {
        var r = sample()
        let before = r.reclaimableBytes
        r.remove([])
        r.unsuggest([])
        XCTAssertEqual(r.reclaimableBytes, before)
        XCTAssertEqual(r.orderedIds.count, 6)
    }

    func testEmptyResultHasNoRoom() {
        XCTAssertEqual(ScanResult().reclaimableBytes, 0)
        XCTAssertTrue(ScanResult().suggestedIds.isEmpty)
    }

    func testNeighboursOnlyPairsShotsCloseInTime() {
        let items = [
            MediaItem(id: "1", kind: .photo, bytes: 1, createdAt: 0),
            MediaItem(id: "2", kind: .photo, bytes: 1, createdAt: 60),
            MediaItem(id: "3", kind: .photo, bytes: 1, createdAt: 1_000),
        ]
        XCTAssertEqual(ScanEngine.neighbours(items, gap: ScanEngine.photoGapSec), ["1", "2"])
        XCTAssertTrue(ScanEngine.neighbours([], gap: 90).isEmpty)
    }
}
