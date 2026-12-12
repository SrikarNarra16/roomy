import ActivityKit
import Foundation

/// A scan in progress, shown on the Lock Screen and in the Dynamic Island while Roomy works.
/// Shared by the app, which starts and updates it, and the widget extension, which draws it.
struct ScanActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        enum Stage: String, Codable, Hashable { case reading, analysing, grouping, done }

        var stage: Stage
        /// 0 to 1.
        var fraction: Double
        /// Room Roomy can free so far. On the finished state, the total the scan found.
        var foundBytes: Int64
        /// Photos and videos the scan looked at. Filled in on the finished state.
        var items: Int = 0

        var isDone: Bool { stage == .done }
        var percent: Int { Int((min(max(fraction, 0), 1) * 100).rounded(.down)) }

        var stageLine: String {
            switch stage {
            case .reading: "Reading your library"
            case .analysing: "Checking each photo on this device"
            case .grouping: "Finding look-alikes"
            case .done: items == 1 ? "Checked 1 photo or video" : "Checked \(items.formatted()) photos and videos"
            }
        }

        /// The one line that says where the scan stands.
        var headline: String {
            guard isDone else { return "Scanning your photos" }
            return foundBytes > 0 ? "\(ScanActivityAttributes.bytes(foundBytes)) you can free" : "Your library is tidy"
        }
    }

    /// When the scan started, so the expanded island can show how long it has run.
    var startedAt: Date

    static func bytes(_ value: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: value, countStyle: .file)
    }
}
