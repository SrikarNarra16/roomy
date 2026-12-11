import Foundation

/// "Camera Roll Wrapped": a year's photo stats, computed on device. Mirrors Recap.kt.
public struct Recap: Equatable, Sendable {
    public var year: Int
    public var photos: Int
    public var videos: Int
    public var screenshots: Int
    public var selfiesOrFrontCamera: Int
    public var busiestDay: String?
    public var busiestDayCount: Int
    public var topMonths: [Int]
    public var totalBytes: Int64
    public var bytesFreed: Int64
    public var placesVisited: Int
}

public enum RecapBuilder {
    public static func build(_ items: [MediaItem], year: Int, timeZone: TimeZone,
                             bytesFreed: Int64 = 0, frontCameraIds: Set<String> = []) -> Recap {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        func comps(_ m: MediaItem) -> DateComponents {
            cal.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: TimeInterval(m.createdAt)))
        }
        let inYear = items.filter { comps($0).year == year }
        var byDay: [String: Int] = [:], byMonth: [Int: Int] = [:]
        var places = Set<[Int64]>()
        for m in inYear {
            let c = comps(m)
            let key = String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
            byDay[key, default: 0] += 1
            byMonth[c.month!, default: 0] += 1
            if let lat = m.latitude, let lon = m.longitude {
                // Java's Math.round: floor(x + 0.5)
                places.insert([Int64((lat * 10 + 0.5).rounded(.down)), Int64((lon * 10 + 0.5).rounded(.down))])
            }
        }
        let busiest = byDay.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.first
        let top = byMonth.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(3).map(\.key)
        return Recap(
            year: year,
            photos: inYear.filter { $0.kind == .photo }.count,
            videos: inYear.filter { $0.kind == .video }.count,
            screenshots: inYear.filter(\.isScreenshot).count,
            selfiesOrFrontCamera: inYear.filter { frontCameraIds.contains($0.id) }.count,
            busiestDay: busiest?.key,
            busiestDayCount: busiest?.value ?? 0,
            topMonths: Array(top),
            totalBytes: inYear.reduce(0) { $0 + $1.bytes },
            bytesFreed: bytesFreed,
            placesVisited: places.count
        )
    }
}
