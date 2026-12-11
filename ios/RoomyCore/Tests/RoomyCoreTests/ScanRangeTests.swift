import XCTest
@testable import RoomyCore

final class ScanRangeTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Kolkata")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    func testPresetsReachBackFromNow() {
        let now = date(2026, 12, 11)
        XCTAssertTrue(ScanRange.lastMonth.contains(date(2026, 11, 12), now: now, calendar: calendar))
        XCTAssertFalse(ScanRange.lastMonth.contains(date(2026, 11, 10), now: now, calendar: calendar))
        XCTAssertTrue(ScanRange.threeMonths.contains(date(2026, 9, 12), now: now, calendar: calendar))
        XCTAssertFalse(ScanRange.threeMonths.contains(date(2026, 9, 10), now: now, calendar: calendar))
        XCTAssertTrue(ScanRange.lastYear.contains(date(2025, 12, 12), now: now, calendar: calendar))
        XCTAssertFalse(ScanRange.lastYear.contains(date(2025, 12, 10), now: now, calendar: calendar))
        XCTAssertTrue(ScanRange.allTime.contains(date(1990, 1, 1), now: now, calendar: calendar))
        // Photos with clocks set ahead still count for open-ended ranges.
        XCTAssertTrue(ScanRange.lastMonth.contains(date(2027, 1, 1), now: now, calendar: calendar))
    }

    func testCustomRangeIncludesBothWholeDays() {
        let range = ScanRange.custom(start: date(2026, 3, 1, 15), end: date(2026, 3, 31, 9))
        XCTAssertTrue(range.contains(date(2026, 3, 1, 0), calendar: calendar))
        XCTAssertTrue(range.contains(calendar.date(from: DateComponents(year: 2026, month: 3, day: 31, hour: 23, minute: 59))!,
                                     calendar: calendar))
        XCTAssertFalse(range.contains(date(2026, 4, 1, 0), calendar: calendar))
        XCTAssertFalse(range.contains(date(2026, 2, 28, 23), calendar: calendar))
    }

    func testCustomRangeWithEndsSwappedStillWorks() {
        let range = ScanRange.custom(start: date(2026, 3, 31), end: date(2026, 3, 1))
        XCTAssertTrue(range.contains(date(2026, 3, 15), calendar: calendar))
        XCTAssertEqual(range.bounds(calendar: calendar).start, calendar.startOfDay(for: date(2026, 3, 1)))
    }

    func testCoversYear() {
        let now = date(2026, 12, 11)
        XCTAssertTrue(ScanRange.allTime.coversYear(2026, now: now, calendar: calendar))
        XCTAssertFalse(ScanRange.lastMonth.coversYear(2026, now: now, calendar: calendar))
        XCTAssertTrue(ScanRange.lastYear.coversYear(2026, now: now, calendar: calendar))
        XCTAssertFalse(ScanRange.lastYear.coversYear(2025, now: now, calendar: calendar))
        let wholeYear = ScanRange.custom(start: date(2025, 1, 1), end: date(2025, 12, 31))
        XCTAssertTrue(wholeYear.coversYear(2025, now: now, calendar: calendar))
        XCTAssertFalse(wholeYear.coversYear(2026, now: now, calendar: calendar))
        // This year so far is enough for this year's recap.
        let soFar = ScanRange.custom(start: date(2026, 1, 1), end: date(2026, 12, 11))
        XCTAssertTrue(soFar.coversYear(2026, now: now, calendar: calendar))
    }

    func testReachesPastYears() {
        let now = date(2026, 12, 11)
        XCTAssertTrue(ScanRange.allTime.reachesPastYears(now: now, calendar: calendar))
        XCTAssertTrue(ScanRange.lastYear.reachesPastYears(now: now, calendar: calendar))
        XCTAssertFalse(ScanRange.threeMonths.reachesPastYears(now: now, calendar: calendar))
        XCTAssertTrue(ScanRange.custom(start: date(2020, 1, 1), end: date(2020, 2, 1)).reachesPastYears(now: now, calendar: calendar))
    }

    func testTitles() {
        let locale = Locale(identifier: "en_US")
        XCTAssertEqual(ScanRange.threeMonths.title(calendar: calendar, locale: locale), "Last 3 months")
        let custom = ScanRange.custom(start: date(2026, 3, 1), end: date(2026, 3, 31))
        XCTAssertEqual(custom.title(calendar: calendar, locale: locale), "Mar 1, 2026 to Mar 31, 2026")
        let oneDay = ScanRange.custom(start: date(2026, 3, 1, 8), end: date(2026, 3, 1, 20))
        XCTAssertEqual(oneDay.title(calendar: calendar, locale: locale), "Mar 1, 2026")
        XCTAssertEqual(ScanRange.lastYear.phrase(calendar: calendar, locale: locale), "the last year")
        XCTAssertEqual(custom.phrase(calendar: calendar, locale: locale), "Mar 1, 2026 to Mar 31, 2026")
    }

    func testCodableRoundTrip() throws {
        for range in ScanRange.presets + [.custom(start: date(2024, 5, 1), end: date(2024, 6, 1))] {
            let data = try JSONEncoder().encode(range)
            XCTAssertEqual(try JSONDecoder().decode(ScanRange.self, from: data), range)
        }
    }
}
