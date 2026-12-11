import XCTest
@testable import Roomy

/// The analysis and size caches that make a rescan quick.
final class AnalysisCacheTests: XCTestCase {
    private var dir: URL!

    override func setUpWithError() throws {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("roomy-cache-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: dir)
    }

    private func analysis(modified: Double?) -> Analysis {
        var a = Analysis(sharpness: 500, brightness: 0.5)
        a.modified = modified
        return a
    }

    func testAnEditedPhotoIsMeasuredAgain() async {
        let cache = AnalysisCache(directory: dir)
        await cache.set("p", analysis(modified: 100))
        let same = await cache.get("p", modified: 100)
        XCTAssertNotNil(same)
        let edited = await cache.get("p", modified: 200)
        XCTAssertNil(edited)
    }

    func testOldEntriesAreTrustedOnceAndStamped() async {
        let cache = AnalysisCache(directory: dir)
        await cache.set("p", analysis(modified: nil))
        let first = await cache.get("p", modified: 100)
        XCTAssertEqual(first?.modified, 100)
        let later = await cache.get("p", modified: 150)
        XCTAssertNil(later, "after stamping, an edit is noticed")
    }

    func testSavesAndLoadsBothCaches() async {
        let cache = AnalysisCache(directory: dir)
        await cache.set("p", analysis(modified: 1))
        await cache.storeSizes(["p": CachedSize(modified: 1, total: 42, pairedVideo: 7)])
        await cache.save()
        let reopened = AnalysisCache(directory: dir)
        let a = await reopened.get("p", modified: 1)
        XCTAssertEqual(a?.sharpness, 500)
        let sizes = await reopened.sizeSnapshot()
        XCTAssertEqual(sizes["p"], CachedSize(modified: 1, total: 42, pairedVideo: 7))
    }

    func testPruneDropsDeletedItems() async {
        let cache = AnalysisCache(directory: dir)
        await cache.set("keep", analysis(modified: 1))
        await cache.set("gone", analysis(modified: 1))
        await cache.storeSizes(["keep": CachedSize(modified: 1, total: 1, pairedVideo: 0),
                                "gone": CachedSize(modified: 1, total: 1, pairedVideo: 0)])
        await cache.prune(keeping: ["keep"])
        let count = await cache.count
        XCTAssertEqual(count, 1)
        let sizes = await cache.sizeSnapshot()
        XCTAssertEqual(Array(sizes.keys), ["keep"])
    }

    func testClearEmptiesEverything() async {
        let cache = AnalysisCache(directory: dir)
        await cache.set("p", analysis(modified: 1))
        await cache.save()
        await cache.clear()
        let count = await cache.count
        XCTAssertEqual(count, 0)
        let reopened = AnalysisCache(directory: dir)
        let reopenedCount = await reopened.count
        XCTAssertEqual(reopenedCount, 0)
    }
}
