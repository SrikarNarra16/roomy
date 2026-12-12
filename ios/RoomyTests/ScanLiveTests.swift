import XCTest
import RoomyCore
@testable import Roomy

/// The live numbers the full-screen scan shows while a scan runs.
final class ScanLiveTests: XCTestCase {
    private func partial(read: Int, screenshots: [String]) -> ScanResult {
        var r = ScanResult()
        for i in 0..<read {
            let id = "p\(i)"
            r.items[id] = MediaItem(id: id, kind: .photo, bytes: 1_000_000, createdAt: Int64(1000 - i),
                                    isScreenshot: screenshots.contains(id))
            r.orderedIds.append(id)
        }
        r.piles[.screenshots] = Pile(kind: .screenshots, itemIds: screenshots, reclaimableBytes: Int64(screenshots.count) * 1_000_000)
        return r
    }

    func testCountsReadAndTotal() {
        var live = ScanLive()
        live.update(from: partial(read: 40, screenshots: ["p3", "p9"]), total: 500)
        XCTAssertEqual(live.read, 40)
        XCTAssertEqual(live.total, 500)
        XCTAssertEqual(live.pileCounts[.screenshots], 2)
        XCTAssertEqual(live.pileCounts[.blurry], 0)
        XCTAssertEqual(live.pileCovers[.screenshots], "p9", "the cover is the photo the scan put in the pile last")
        XCTAssertNil(live.pileCovers[.blurry])
        XCTAssertEqual(live.recentIds.count, 30)
        XCTAssertEqual(live.recentIds.first, "p0")
    }

    func testTotalNeverBelowRead() {
        var live = ScanLive()
        // The final update passes the result's own count; a stale total must not undercount.
        live.update(from: partial(read: 12, screenshots: []), total: 0)
        XCTAssertEqual(live.total, 12)
    }

    func testFoundBytesFollowThePiles() {
        var live = ScanLive()
        live.update(from: partial(read: 10, screenshots: ["p1", "p2", "p5"]), total: 10)
        XCTAssertEqual(live.foundBytes, partial(read: 10, screenshots: ["p1", "p2", "p5"]).reclaimableBytes)
        XCTAssertGreaterThan(live.foundBytes, 0)
    }
}
