import ActivityKit
import Foundation
import UIKit

/// Puts a running scan on the Lock Screen and in the Dynamic Island, so the person can leave Roomy while it works.
///
/// - Quick rescans finish before anyone could look away, so the Live Activity only starts once a scan has
///   run for a couple of seconds (sooner on the first scan, when the person is waiting on it).
/// - Updates are throttled to about one a second, well inside what the system allows.
/// - While a scan runs, the app asks for the extra background time iOS gives, so the scan keeps going for a
///   little while after the person switches away. If iOS pauses Roomy anyway, the activity goes stale and
///   says to open Roomy to finish.
@MainActor
final class ScanLiveActivity {
    typealias State = ScanActivityAttributes.ContentState

    private var activity: Activity<ScanActivityAttributes>?
    private var startTask: Task<Void, Never>?
    private var latest = State(stage: .reading, fraction: 0, foundBytes: 0)
    private var lastSent = Date.distantPast
    private var lastSentFraction = -1.0
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    /// Without an update for this long, the Lock Screen shows the scan as paused.
    private static let staleAfter: TimeInterval = 90

    func scanStarted(foundBytes: Int64, personWaiting: Bool) {
        latest = State(stage: .reading, fraction: 0, foundBytes: foundBytes)
        // A restarted scan keeps the card it already has and starts its bar again from zero.
        lastSent = .distantPast
        lastSentFraction = -1
        holdBackgroundTime()
        startTask?.cancel()
        startTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(personWaiting ? 0.4 : 2.5))
            guard !Task.isCancelled else { return }
            await self?.request()
        }
    }

    func progress(stage: State.Stage, fraction: Double, foundBytes: Int64) {
        let stageChanged = stage != latest.stage
        latest = State(stage: stage, fraction: max(latest.fraction, fraction), foundBytes: foundBytes)
        guard let activity else { return }
        let now = Date()
        guard stageChanged || (latest.fraction - lastSentFraction >= 0.02 && now.timeIntervalSince(lastSent) >= 1)
        else { return }
        lastSent = now
        lastSentFraction = latest.fraction
        let content = ActivityContent(state: latest, staleDate: now.addingTimeInterval(Self.staleAfter))
        Task { await activity.update(content) }
    }

    /// The scan ended. Shows what it found for a while when the person is away, and goes quietly when they
    /// are in Roomy and can already see the results.
    func scanFinished(foundBytes: Int64, items: Int) {
        startTask?.cancel()
        startTask = nil
        let done = State(stage: .done, fraction: 1, foundBytes: foundBytes, items: items)
        latest = done
        guard let activity else { releaseBackgroundTime(); return }
        self.activity = nil
        let away = UIApplication.shared.applicationState != .active
        let policy: ActivityUIDismissalPolicy = .after(Date().addingTimeInterval(away ? 15 * 60 : 4))
        Task { [weak self] in
            await activity.end(ActivityContent(state: done, staleDate: nil), dismissalPolicy: policy)
            self?.releaseBackgroundTime()
        }
    }

    /// The scan was stopped before it finished, say because photo access was turned off.
    func scanCancelled() {
        startTask?.cancel()
        startTask = nil
        latest.stage = .done
        releaseBackgroundTime()
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }

    /// Back in Roomy with no scan running: a finished scan's card on the Lock Screen has done its job.
    func appBecameActive(scanning: Bool) {
        guard !scanning, activity == nil else { return }
        Task { await Self.endAll() }
    }

    private func request() async {
        guard activity == nil else { return }
        // Cards left over from a scan iOS stopped, so there's only ever one.
        await Self.endAll()
        guard ActivityAuthorizationInfo().areActivitiesEnabled,
              UIApplication.shared.applicationState == .active,
              latest.stage != .done
        else { return }
        let now = Date()
        do {
            activity = try Activity.request(
                attributes: ScanActivityAttributes(startedAt: now),
                content: ActivityContent(state: latest, staleDate: now.addingTimeInterval(Self.staleAfter)),
                pushType: nil)
            lastSent = now
            lastSentFraction = latest.fraction
        } catch {
            activity = nil
        }
    }

    private static func endAll() async {
        for old in Activity<ScanActivityAttributes>.activities {
            await old.end(nil, dismissalPolicy: .immediate)
        }
    }

    private func holdBackgroundTime() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Roomy scan") { [weak self] in
            Task { @MainActor in self?.releaseBackgroundTime() }
        }
    }

    private func releaseBackgroundTime() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}

extension ScanActivityAttributes.ContentState.Stage {
    init(_ stage: ScanProgress.Stage) {
        switch stage {
        case .reading: self = .reading
        case .analysing: self = .analysing
        case .grouping: self = .grouping
        case .done: self = .done
        }
    }
}
