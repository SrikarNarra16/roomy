import XCTest
@testable import RoomyCore

final class UnitTests: XCTestCase {
    func testQuota() {
        var s = QuotaState(day: "2026-12-11")
        s = Quota.consume(s, today: "2026-12-11", feature: .smartGroup, count: 20, isPro: false)!
        XCTAssertEqual(Quota.remaining(s, today: "2026-12-11", feature: .smartGroup, isPro: false), 0)
        XCTAssertNil(Quota.consume(s, today: "2026-12-11", feature: .smartGroup, count: 1, isPro: false))
        XCTAssertNotNil(Quota.consume(s, today: "2026-12-11", feature: .smartGroup, count: 1, isPro: true))
        XCTAssertEqual(Quota.remaining(s, today: "2026-12-12", feature: .smartGroup, isPro: false), 20)
        XCTAssertEqual(Quota.remaining(s, today: "2026-12-11", feature: .compression, isPro: false), 3)
    }

    func testLaplacian() {
        XCTAssertEqual(Blur.laplacianVariance(Array(repeating: 128, count: 25), width: 5, height: 5), 0)
        let checker = (0..<25).map { (($0 / 5 + $0 % 5) % 2 == 0) ? 0 : 255 }
        XCTAssertGreaterThan(Blur.laplacianVariance(checker, width: 5, height: 5), Blur.blurryBelow)
    }

    func testHashes() {
        let ramp = (0..<72).map { 255 - ($0 % 9) * 20 }
        XCTAssertEqual(dHash(ramp), UInt64.max)
        XCTAssertEqual(hamming(.max, 0), 64)
        XCTAssertEqual(cosineDistance([1, 2], [2, 4]), 0, accuracy: 1e-9)
    }

    func testPiles() {
        let items = [
            MediaItem(id: "v1", kind: .video, bytes: 300_000_000, createdAt: 1),
            MediaItem(id: "v2", kind: .video, bytes: 300_000_000, createdAt: 2, isFavorite: true),
            MediaItem(id: "s1", kind: .photo, bytes: 2_000_000, createdAt: 3, isScreenshot: true),
            MediaItem(id: "s2", kind: .photo, bytes: 2_000_000, createdAt: 4, isScreenshot: true, keepForever: true),
        ]
        let vids = Piles.largeVideos(items)
        XCTAssertEqual(vids.itemIds, ["v1"]); XCTAssertEqual(vids.reclaimableBytes, 150_000_000)
        let shots = Piles.screenshots(items)
        XCTAssertEqual(shots.itemIds, ["s1"])
        var expired = shots; expired.kind = .expiredScreenshots
        XCTAssertEqual(Piles.total([shots, expired]), 2_000_000)
    }

    func testRecap() {
        let jan1: Int64 = 1_767_225_600
        let items = [
            MediaItem(id: "a", kind: .photo, bytes: 10, createdAt: jan1, latitude: 17.38, longitude: 78.48),
            MediaItem(id: "b", kind: .photo, bytes: 10, createdAt: jan1 + 60, latitude: 17.41, longitude: 78.49),
            MediaItem(id: "c", kind: .video, bytes: 10, createdAt: jan1 + 86_400 * 40),
            MediaItem(id: "d", kind: .photo, bytes: 10, createdAt: jan1 - 10),
        ]
        let r = RecapBuilder.build(items, year: 2026, timeZone: TimeZone(identifier: "UTC")!, frontCameraIds: ["b"])
        XCTAssertEqual(r.photos, 2); XCTAssertEqual(r.videos, 1)
        XCTAssertEqual(r.busiestDay, "2026-01-01"); XCTAssertEqual(r.busiestDayCount, 2)
        XCTAssertEqual(r.topMonths, [1, 2]); XCTAssertEqual(r.placesVisited, 1); XCTAssertEqual(r.selfiesOrFrontCamera, 1)
    }

    func testBlurRulesFavourKeepingPhotos() {
        // Soft overall but with a crisp area: a portrait or a sky shot, kept.
        XCTAssertFalse(Blur.isBlurry(sharpness: 30, sharpestArea: 400, aesthetics: nil))
        // Soft everywhere and rated poorly: flagged.
        XCTAssertTrue(Blur.isBlurry(sharpness: 30, sharpestArea: 50, aesthetics: 0.3))
        // Soft everywhere but Apple's model likes it: kept.
        XCTAssertFalse(Blur.isBlurry(sharpness: 30, sharpestArea: 50, aesthetics: 0.7))
        XCTAssertFalse(Blur.isBlurry(sharpness: 200, sharpestArea: nil, aesthetics: nil))
    }

    func testDarkRuleKeepsNightShots() {
        XCTAssertTrue(Blur.isAccidentallyDark(brightness: 0.02, highlights: 0))
        XCTAssertFalse(Blur.isAccidentallyDark(brightness: 0.04, highlights: 0.01))
        XCTAssertFalse(Blur.isAccidentallyDark(brightness: 0.3, highlights: 0))
    }

    func testSharpestAreaFindsASmallSharpSubject() {
        // 40x40 flat grey with a 10x10 checkerboard in one corner.
        var g = [Int](repeating: 128, count: 1600)
        for y in 0..<10 { for x in 0..<10 { g[y * 40 + x] = (x + y) % 2 == 0 ? 0 : 255 } }
        XCTAssertLessThan(Blur.laplacianVariance(g, width: 40, height: 40), Blur.sharpestArea(g, width: 40, height: 40))
        XCTAssertGreaterThanOrEqual(Blur.sharpestArea(g, width: 40, height: 40), Blur.sharpestAreaBelow)
        XCTAssertEqual(Blur.highlights([0, 255, 255, 10]), 0.5)
    }
}
