import XCTest
import RoomyCore
@testable import Roomy

/// What the home screen's memories card picks, from today in past years down to an earlier month.
final class MemoryTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    private func library(_ dates: [(String, Date)], screenshots: Set<String> = []) -> ScanResult {
        var r = ScanResult()
        for (id, d) in dates {
            r.items[id] = MediaItem(id: id, kind: .photo, bytes: 1_000_000, createdAt: Int64(d.timeIntervalSince1970),
                                    isScreenshot: screenshots.contains(id))
        }
        // Newest first, like a real scan.
        r.orderedIds = dates.sorted { $0.1 > $1.1 }.map(\.0)
        return r
    }

    func testTodayInPastYearsComesFirst() {
        let today = date(2026, 12, 12)
        let r = library([("a", date(2024, 12, 12)), ("b", date(2025, 12, 10)), ("c", date(2026, 11, 3))])
        let memory = HomeMemory.pick(in: r, now: today, calendar: calendar)
        XCTAssertEqual(memory?.source, .onThisDay)
        XCTAssertEqual(memory?.ids, ["a"])
        XCTAssertEqual(memory?.kicker, "On this day")
        XCTAssertEqual(memory?.title, "1 memory")
    }

    func testFallsBackToThisWeekInPastYears() {
        let today = date(2026, 12, 12)
        let r = library([("a", date(2025, 12, 9)), ("b", date(2023, 12, 15)), ("c", date(2025, 12, 20)),
                         ("d", date(2026, 12, 11))])
        let memory = HomeMemory.pick(in: r, now: today, calendar: calendar)
        XCTAssertEqual(memory?.source, .thisWeek)
        XCTAssertEqual(Set(memory?.ids ?? []), ["a", "b"], "three days either side, past years only")
        XCTAssertEqual(memory?.title, "2 memories")
    }

    func testThisWeekCrossesNewYear() {
        let today = date(2027, 1, 2)
        XCTAssertTrue(DeckSource.isNearToday(date(2025, 12, 30), now: today, calendar: calendar))
        XCTAssertTrue(DeckSource.isNearToday(date(2024, 1, 5), now: today, calendar: calendar))
        XCTAssertFalse(DeckSource.isNearToday(date(2026, 12, 30), now: today, calendar: calendar), "three days ago isn't a memory")
        XCTAssertFalse(DeckSource.isNearToday(date(2025, 1, 9), now: today, calendar: calendar))
    }

    func testFallsBackToThisMonthInTheLatestPastYear() {
        let today = date(2026, 12, 12)
        let r = library([("a", date(2023, 12, 1)), ("b", date(2025, 12, 28)), ("c", date(2025, 12, 1)),
                         ("d", date(2026, 6, 1))])
        let memory = HomeMemory.pick(in: r, now: today, calendar: calendar)
        XCTAssertEqual(memory?.source, .month(year: 2025, month: 12))
        XCTAssertEqual(Set(memory?.ids ?? []), ["b", "c"])
        XCTAssertEqual(memory?.kicker, "A year ago this month")
    }

    func testOlderSameMonthSaysTheYear() {
        let today = date(2026, 12, 12)
        let r = library([("a", date(2022, 12, 1)), ("d", date(2026, 12, 1))])
        let memory = HomeMemory.pick(in: r, now: today, calendar: calendar)
        XCTAssertEqual(memory?.source, .month(year: 2022, month: 12))
        XCTAssertEqual(memory?.kicker, "This month in 2022")
    }

    func testFallsBackToTheLatestEarlierMonth() {
        // A new phone: nothing from past years yet.
        let today = date(2026, 12, 12)
        let r = library([("a", date(2026, 9, 3)), ("b", date(2026, 11, 20)), ("c", date(2026, 12, 2))])
        let memory = HomeMemory.pick(in: r, now: today, calendar: calendar)
        XCTAssertEqual(memory?.source, .month(year: 2026, month: 11))
        XCTAssertEqual(memory?.ids, ["b"])
    }

    func testNothingToLookBackOn() {
        let today = date(2026, 12, 12)
        XCTAssertNil(HomeMemory.pick(in: library([("a", date(2026, 12, 1))]), now: today, calendar: calendar))
        XCTAssertNil(HomeMemory.pick(in: ScanResult(), now: today, calendar: calendar))
    }

    func testJanuaryFallsBackToDecember() {
        let today = date(2027, 1, 20)
        let r = library([("a", date(2026, 12, 5))])
        XCTAssertEqual(HomeMemory.pick(in: r, now: today, calendar: calendar)?.source, .month(year: 2026, month: 12))
    }
}
