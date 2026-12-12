import XCTest
@testable import RoomyCore

/// Mirrors WeeklyTidyTests.kt.
final class WeeklyTidyTests: XCTestCase {
    private let day: Double = 86_400
    private let now: Int64 = 1_800_000_000
    private func item(_ id: String, _ daysAgo: Double, screenshot: Bool = false, favorite: Bool = false) -> MediaItem {
        MediaItem(id: id, kind: .photo, bytes: 1000, createdAt: now - Int64(daysAgo * day),
                  isFavorite: favorite, isScreenshot: screenshot)
    }
    private func byId(_ items: [MediaItem]) -> [String: MediaItem] {
        Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
    }

    func testOnlyThisWeeksItemsNewestFirst() {
        let items = byId([item("s1", 1, screenshot: true), item("s2", 3, screenshot: true), item("old", 8, screenshot: true),
                          item("fav", 1, screenshot: true, favorite: true), item("a1", 2), item("a2", 0.5),
                          item("future", -1, screenshot: true)])
        let p = WeeklyTidy.pick(screenshots: ["s2", "s1", "old", "fav", "future"], lookAlikes: ["a1", "a2"], items: items, now: now)
        XCTAssertEqual(p.lookAlikes, ["a2", "a1"])
        XCTAssertEqual(p.screenshots, ["s1", "s2"])
        XCTAssertEqual(p.all, ["a2", "a1", "s1", "s2"])
    }

    func testAnItemInBothListsCountsOnceAsALookAlike() {
        let items = byId([item("x", 1, screenshot: true), item("y", 2, screenshot: true)])
        let p = WeeklyTidy.pick(screenshots: ["x", "y"], lookAlikes: ["x"], items: items, now: now)
        XCTAssertEqual(p.lookAlikes, ["x"])
        XCTAssertEqual(p.screenshots, ["y"])
    }

    func testCapsAtSixty() {
        let alike = (0..<50).map { item("a\($0)", 1 + Double($0) / 100) }
        let shots = (0..<30).map { item("s\($0)", 1 + Double($0) / 100, screenshot: true) }
        let items = byId(alike + shots)
        let p = WeeklyTidy.pick(screenshots: shots.map(\.id), lookAlikes: alike.map(\.id), items: items, now: now)
        XCTAssertEqual(p.lookAlikes.count, 50)
        XCTAssertEqual(p.screenshots.count, 10)
        XCTAssertTrue(WeeklyTidy.pick(screenshots: [], lookAlikes: [], items: items, now: now).isEmpty)
    }

    func testShowsFromSaturdayToMonday() {
        XCTAssertEqual((1...7).filter { WeeklyTidy.showsOn(weekday: $0) }, [1, 2, 7])
    }
}
