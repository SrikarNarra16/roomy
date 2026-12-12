import Foundation

/// Which photos a scan looks at, by the date they were taken. A shorter range scans much faster.
public enum ScanRange: Hashable, Sendable, Codable {
    case lastMonth
    case threeMonths
    case lastYear
    case allTime
    /// Whole days, both ends included, in the calendar's time zone.
    case custom(start: Date, end: Date)

    public static let presets: [ScanRange] = [.lastMonth, .threeMonths, .lastYear, .allTime]

    /// First moment in the range, and the moment just after it. Nil means open on that side.
    public func bounds(now: Date = Date(), calendar: Calendar = .current) -> (start: Date?, end: Date?) {
        switch self {
        case .allTime: return (nil, nil)
        case .lastMonth: return (calendar.date(byAdding: .month, value: -1, to: now), nil)
        case .threeMonths: return (calendar.date(byAdding: .month, value: -3, to: now), nil)
        case .lastYear: return (calendar.date(byAdding: .year, value: -1, to: now), nil)
        case .custom(let a, let b):
            let first = calendar.startOfDay(for: min(a, b))
            let last = calendar.startOfDay(for: max(a, b))
            return (first, calendar.date(byAdding: .day, value: 1, to: last))
        }
    }

    public func contains(_ date: Date, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        let b = bounds(now: now, calendar: calendar)
        if let start = b.start, date < start { return false }
        if let end = b.end, date >= end { return false }
        return true
    }

    public var isAllTime: Bool { self == .allTime }

    /// How many whole days up to now the range covers without a gap, for paces like the space forecast.
    /// Zero for a custom range that ends before today.
    public func recentDaysCovered(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let b = bounds(now: now, calendar: calendar)
        if let end = b.end, end < now { return 0 }
        guard let start = b.start else { return Int.max }
        return max(0, Int(now.timeIntervalSince(start) / 86_400))
    }

    public var isCustom: Bool { if case .custom = self { true } else { false } }

    /// True when every day of `year` falls inside the range, so a yearly recap is complete.
    public func coversYear(_ year: Int, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let first = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let next = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return false }
        let b = bounds(now: now, calendar: calendar)
        let startsInTime = b.start.map { $0 <= first } ?? true
        // A recap of the current year only needs the days so far.
        let lastNeeded = min(next, now)
        let endsInTime = b.end.map { $0 >= lastNeeded } ?? true
        return startsInTime && endsInTime
    }

    /// True when the range reaches back past one year ago, so "on this day" can find older memories.
    public func reachesPastYears(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let start = bounds(now: now, calendar: calendar).start else { return true }
        // Any part of today's date one year ago is enough to find a memory from it.
        guard let yearAgo = calendar.date(byAdding: .year, value: -1, to: calendar.startOfDay(for: now)),
              let dayAfter = calendar.date(byAdding: .day, value: 1, to: yearAgo) else { return false }
        return start < dayAfter
    }

    /// The range inside a sentence, as in "photos from the last 3 months".
    public func phrase(calendar: Calendar = .current, locale: Locale = .current) -> String {
        switch self {
        case .lastMonth: return "the last month"
        case .threeMonths: return "the last 3 months"
        case .lastYear: return "the last year"
        case .allTime: return "all time"
        case .custom: return title(calendar: calendar, locale: locale)
        }
    }

    /// Short name for buttons and the home screen.
    public func title(calendar: Calendar = .current, locale: Locale = .current) -> String {
        switch self {
        case .lastMonth: return "Last month"
        case .threeMonths: return "Last 3 months"
        case .lastYear: return "Last year"
        case .allTime: return "All time"
        case .custom(let a, let b):
            let f = DateFormatter()
            f.calendar = calendar
            f.timeZone = calendar.timeZone
            f.locale = locale
            f.setLocalizedDateFormatFromTemplate("d MMM yyyy")
            let first = min(a, b), last = max(a, b)
            if calendar.isDate(first, inSameDayAs: last) { return f.string(from: first) }
            return "\(f.string(from: first)) to \(f.string(from: last))"
        }
    }
}
