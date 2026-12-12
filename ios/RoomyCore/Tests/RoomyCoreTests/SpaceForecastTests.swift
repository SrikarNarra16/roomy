import XCTest
@testable import RoomyCore

/// Mirrors SpaceForecastTests.kt.
final class SpaceForecastTests: XCTestCase {
    private let day: Int64 = 86_400
    private let now: Int64 = 1_800_000_000
    private func item(_ daysAgo: Int64, _ bytes: Int64) -> MediaItem {
        MediaItem(id: "i\(daysAgo)-\(bytes)", kind: .photo, bytes: bytes, createdAt: now - daysAgo * day)
    }

    func testPaceOverTheLastNinetyDays() {
        let items = (0..<90).map { item(Int64($0), 90_000_000) } + [item(400, 5_000_000_000)]
        let r = SpaceForecast.make(items, freeBytes: 4_230_000_000, now: now, coveredDays: 90)
        XCTAssertEqual(r.kind, .fullIn)
        XCTAssertEqual(r.bytesPerDay, 90_000_000)
        XCTAssertEqual(r.days, 47)
    }

    func testShortHistoryOrRangeSaysSo() {
        let young = (0..<10).map { item(Int64($0), 50_000_000) }
        XCTAssertEqual(SpaceForecast.make(young, freeBytes: 1_000_000_000, now: now, coveredDays: 90).kind, .notEnoughHistory)
        XCTAssertEqual(SpaceForecast.make([], freeBytes: 1_000_000_000, now: now, coveredDays: 90).kind, .notEnoughHistory)
        XCTAssertEqual(SpaceForecast.make(young, freeBytes: 1_000_000_000, now: now, coveredDays: 14).kind, .needsLongerRange)
    }

    func testWindowShrinksToHistoryAndRange() {
        let items = (0..<40).map { item(Int64($0), 10_000_000) }
        let r = SpaceForecast.make(items, freeBytes: 1_000_000_000, now: now, coveredDays: 90)
        XCTAssertEqual(r.bytesPerDay, 10_000_000)
        XCTAssertEqual(r.days, 100)
        let month = SpaceForecast.make(items, freeBytes: 300_000_000, now: now, coveredDays: 30)
        XCTAssertEqual(month.bytesPerDay, 10_000_000)
        XCTAssertEqual(month.days, 30)
    }

    func testSlowGrowthAndAFullPhone() {
        let slow = stride(from: 0, to: 90, by: 10).map { item(Int64($0), 1_000_000) } + [item(100, 1)]
        XCTAssertEqual(SpaceForecast.make(slow, freeBytes: 1_000_000_000, now: now, coveredDays: 90).kind, .notGrowing)
        let busy = (0..<90).map { item(Int64($0), 50_000_000) }
        XCTAssertEqual(SpaceForecast.make(busy, freeBytes: 0, now: now, coveredDays: 90).days, 0)
    }

    func testFutureDatesDontCount() {
        let items = (0..<90).map { item(Int64($0), 20_000_000) } + [item(-30, 9_000_000_000)]
        XCTAssertEqual(SpaceForecast.make(items, freeBytes: 2_000_000_000, now: now, coveredDays: 90).bytesPerDay, 20_000_000)
    }

    func testPhrases() {
        XCTAssertEqual(SpaceForecast.phrase(days: 0), "about a day")
        XCTAssertEqual(SpaceForecast.phrase(days: 47), "about 47 days")
        XCTAssertEqual(SpaceForecast.phrase(days: 91), "about 3 months")
        XCTAssertEqual(SpaceForecast.phrase(days: 700), "about 23 months")
        XCTAssertEqual(SpaceForecast.phrase(days: 800), "more than 2 years")
    }
}
