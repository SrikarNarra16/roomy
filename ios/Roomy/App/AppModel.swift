import Foundation
import Observation
import Photos
import SwiftUI
import UIKit
import WidgetKit
import RoomyCore

/// App-wide state: permission, the latest scan, the free allowance, streaks and settings.
@MainActor
@Observable
final class AppModel {
    enum Access { case unknown, full, limited, denied }

    // Permission and scan
    private(set) var access: Access = .unknown
    private(set) var result = ScanResult()
    private(set) var isScanning = false
    private(set) var scanFraction = 0.0
    private(set) var scanStage: ScanProgress.Stage = .reading
    private(set) var lastScan: Date?
    private(set) var storage = DeviceStorage.current()

    // Progress the person has made
    private(set) var totalFreed: Int64
    private(set) var streak: Int
    private(set) var reviewedToday: Int

    // Settings
    var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.onboarded) } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: Keys.haptics) } }
    var cloudProvider: String { didSet { defaults.set(cloudProvider, forKey: Keys.cloud) } }
    private(set) var keepForever: Set<String>

    let store = Store()

    @ObservationIgnored private var quota: QuotaState
    @ObservationIgnored private var lastCleanDay: String
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private let cache = AnalysisCache()
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var libraryChanged = false
    /// Roomy's own deletes, favourites and compressions also notify the change watcher. Those are already
    /// reflected in the results, so they shouldn't force a full rescan.
    @ObservationIgnored private var ownChanges = 0
    @ObservationIgnored private var ownChangesUntil = Date.distantPast
    @ObservationIgnored private var watcher: PhotoLibrary.ChangeWatcher?

    private enum Keys {
        static let onboarded = "onboarded", haptics = "haptics", cloud = "cloudProvider", keep = "keepForever"
        static let quota = "quota", freed = "totalFreed", streak = "streak", lastClean = "lastCleanDay"
        static let reviewed = "reviewedToday", reviewedDay = "reviewedDay"
    }

    init() {
        hasOnboarded = defaults.bool(forKey: Keys.onboarded)
        hapticsOn = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        cloudProvider = defaults.string(forKey: Keys.cloud) ?? "iCloud"
        keepForever = Set(defaults.stringArray(forKey: Keys.keep) ?? [])
        totalFreed = Int64(defaults.integer(forKey: Keys.freed))
        streak = defaults.integer(forKey: Keys.streak)
        lastCleanDay = defaults.string(forKey: Keys.lastClean) ?? ""
        let today = Self.dayString(Date())
        reviewedToday = defaults.string(forKey: Keys.reviewedDay) == today ? defaults.integer(forKey: Keys.reviewed) : 0
        if let data = defaults.data(forKey: Keys.quota), let q = try? JSONDecoder().decode(QuotaState.self, from: data) {
            quota = q
        } else {
            quota = QuotaState(day: today)
        }
        refreshAccess()
        startWatching()
    }

    /// Notes changes made in Photos while Roomy is open or in the background. Roomy's own deletes also land
    /// here, but those are already reflected, so the flag only triggers a rescan the next time the app opens.
    private func startWatching() {
        guard watcher == nil, access == .full || access == .limited else { return }
        watcher = PhotoLibrary.ChangeWatcher { [weak self] in
            Task { @MainActor in
                guard let self, !self.isScanning, self.ownChanges == 0, Date() > self.ownChangesUntil else { return }
                self.libraryChanged = true
            }
        }
    }

    /// Runs a change Roomy makes itself, so the change watcher doesn't treat it as an edit made in Photos.
    func performingOwnChanges<T>(_ work: () async throws -> T) async rethrows -> T {
        ownChanges += 1
        defer {
            ownChanges -= 1
            ownChangesUntil = Date().addingTimeInterval(3)
        }
        return try await work()
    }

    // MARK: - Permission

    /// The app came to the front: catch up on anything that changed while it was away.
    func becameActive() {
        let before = access
        refreshAccess()
        // Prices that failed to load offline get another try; otherwise just re-check access (renewals, refunds).
        Task { if store.loadState == .failed { await store.load() } else { await store.refresh() } }
        guard hasOnboarded else { return }
        // A change in photo access (say limited to full) or edits made in Photos mean the old results are stale.
        let stale = before != access || libraryChanged
        libraryChanged = false
        scan(force: stale)
    }

    /// Lets the person add photos to a limited selection without leaving the app.
    func chooseMorePhotos() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }),
              let root = scene.keyWindow?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { [weak self] _ in
            Task { @MainActor in self?.scan(force: true) }
        }
    }

    func refreshAccess() {
        access = switch PhotoLibrary.status {
        case .authorized: .full
        case .limited: .limited
        case .denied, .restricted: .denied
        default: .unknown
        }
    }

    func requestAccess() async {
        _ = await PhotoLibrary.requestAccess()
        refreshAccess()
        startWatching()
        if access == .full || access == .limited { scan(force: true) }
    }

    // MARK: - Scanning

    /// Starts a scan unless one is running. Results stream in as they're found.
    func scan(force: Bool = false) {
        guard access == .full || access == .limited, !isScanning else { return }
        if !force, let lastScan, Date().timeIntervalSince(lastScan) < 300 { return }
        isScanning = true
        scanFraction = 0
        storage = DeviceStorage.current()
        let engine = ScanEngine(cache: cache, keepForever: keepForever)
        // The heavy work runs on a background task and streams progress back.
        // This outer task stays on the main actor, so `self` is never touched
        // from concurrent code (safe under Swift 6 strict concurrency).
        let (updates, continuation) = AsyncStream<ScanProgress>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let worker = Task.detached(priority: .utility) {
            let final = await engine.run { continuation.yield($0) }
            continuation.finish()
            return final
        }
        scanTask = Task { [weak self] in
            for await progress in updates {
                self?.apply(progress)
            }
            let final = await worker.value
            guard let self else { return }
            self.result = final
            self.isScanning = false
            self.scanFraction = 1
            self.lastScan = Date()
            self.publishWidgets()
        }
    }

    private func apply(_ progress: ScanProgress) {
        guard isScanning else { return }
        scanStage = progress.stage
        scanFraction = max(scanFraction, progress.fraction)
        if let partial = progress.partial { result = partial }
    }

    func clearCache() async {
        await cache.clear()
        scan(force: true)
    }

    // MARK: - Deleting

    /// Deletes through the system dialog. Returns the bytes freed, or nil if the person cancelled.
    @discardableResult
    func delete(_ ids: [String]) async -> Int64? {
        let unique = Array(Set(ids))
        guard !unique.isEmpty else { return 0 }
        guard let deleted = await performingOwnChanges({ await PhotoLibrary.delete(ids: unique) }) else { return nil }
        // Anything already deleted elsewhere is dropped from the suggestions but not counted as room made.
        let bytes = deleted.reduce(Int64(0)) { $0 + (result.items[$1]?.bytes ?? 0) }
        recordCleanup(freed: bytes, removed: Set(unique))
        return bytes
    }

    /// Records space saved by compression or Live Photo conversion (originals already deleted by MediaTools).
    func recordReplacement(removed: [String], saved: Int64) {
        recordCleanup(freed: saved, removed: Set(removed))
        scan(force: true)
    }

    #if DEBUG
    /// Test builds only: every reason the last scan had for suggesting this item.
    func explain(_ id: String) -> [String] {
        guard let item = result.items[id] else { return ["Not in the last scan"] }
        var lines: [String] = []
        let piles = result.piles.filter { $0.value.itemIds.contains(id) }.map { "\($0.key)" }.sorted()
        if !piles.isEmpty { lines.append("Piles: " + piles.joined(separator: ", ")) }
        if let reason = result.reasons[id] { lines.append(reason) }
        if item.isScreenshot {
            let kind = result.screenshotKinds[id].map { " Text reads as: \($0.rawValue)." } ?? ""
            lines.append("Photos marks this as a screenshot." + kind)
        }
        if item.kind == .video {
            lines.append("Video, \(Format.bytes(item.bytes)), \(Int(item.durationSec))s long")
        }
        if item.isLivePhoto {
            lines.append("Live Photo, moving part \(Format.bytes(item.livePhotoVideoBytes))")
        }
        if result.selfieIds.contains(id) { lines.append("In Photos' Selfies album") }
        if keepForever.contains(id) { lines.append("Kept forever, so never suggested") }
        return piles.isEmpty && result.reasons[id] == nil ? [] : lines
    }
    #endif

    private func recordCleanup(freed: Int64, removed: Set<String>) {
        result.remove(removed)
        storage = DeviceStorage.current()
        totalFreed += freed
        defaults.set(Int(totalFreed), forKey: Keys.freed)
        bumpStreak()
        publishWidgets()
    }

    /// Counts swipe-deck decisions for the daily streak.
    func noteReviewed(_ count: Int = 1) {
        reviewedToday += count
        defaults.set(reviewedToday, forKey: Keys.reviewed)
        defaults.set(Self.dayString(Date()), forKey: Keys.reviewedDay)
        if reviewedToday >= 10 { bumpStreak() }
    }

    private func bumpStreak() {
        let today = Self.dayString(Date())
        guard lastCleanDay != today else { return }
        streak = lastCleanDay == Self.yesterday() ? streak + 1 : 1
        lastCleanDay = today
        defaults.set(streak, forKey: Keys.streak)
        defaults.set(today, forKey: Keys.lastClean)
        publishWidgets()
    }

    /// The streak as shown: it lapses after a missed day.
    var currentStreak: Int {
        let today = Self.dayString(Date())
        return (lastCleanDay == today || lastCleanDay == Self.yesterday()) ? streak : 0
    }

    // MARK: - Keep forever and favourites

    func toggleKeepForever(_ id: String) {
        if keepForever.contains(id) { keepForever.remove(id) } else { keepForever.insert(id) }
        defaults.set(Array(keepForever), forKey: Keys.keep)
        if var item = result.items[id] {
            item.keepForever = keepForever.contains(id)
            result.items[id] = item
        }
        if keepForever.contains(id) { removeFromSuggestions(id) }
    }

    func clearKeepForever() {
        keepForever = []
        defaults.set([String](), forKey: Keys.keep)
        scan(force: true)
    }

    private func removeFromSuggestions(_ id: String) {
        for (kind, pile) in result.piles where pile.itemIds.contains(id) {
            var p = pile
            p.itemIds.removeAll { $0 == id }
            let bytes = result.items[id]?.bytes ?? 0
            p.reclaimableBytes = max(p.reclaimableBytes - (kind == .largeVideos ? bytes / 2 : bytes), 0)
            result.piles[kind] = p
        }
        result.groups = result.groups.compactMap { g in
            guard g.deleteIds.contains(id) else { return g }
            let deletes = g.deleteIds.filter { $0 != id }
            guard !deletes.isEmpty else { return nil }
            return SimilarGroup(id: g.id, kind: g.kind, ids: g.ids, keepId: g.keepId, deleteIds: deletes,
                                reclaimableBytes: g.reclaimableBytes - (result.items[id]?.bytes ?? 0))
        }
    }

    func favorite(_ id: String) async {
        await performingOwnChanges { await PhotoLibrary.setFavorite(id, true) }
        if var item = result.items[id] { item.isFavorite = true; result.items[id] = item }
        removeFromSuggestions(id)
    }

    // MARK: - Free allowance

    var isPro: Bool { store.isPro }

    func remaining(_ feature: Quota.Feature) -> Int {
        Quota.remaining(quota, today: Self.dayString(Date()), feature: feature, isPro: isPro)
    }

    /// Uses up part of today's free allowance. Returns false when there isn't enough left.
    func consume(_ feature: Quota.Feature, count: Int = 1) -> Bool {
        guard count > 0 else { return true }
        guard let next = Quota.consume(quota, today: Self.dayString(Date()), feature: feature, count: count, isPro: isPro) else {
            return false
        }
        quota = next
        if let data = try? JSONEncoder().encode(next) { defaults.set(data, forKey: Keys.quota) }
        return true
    }

    // MARK: - Widgets

    @ObservationIgnored private var lastSnapshot: WidgetSnapshot?
    @ObservationIgnored private var memoryImageId: String?

    /// Shares counts with the home screen widgets and refreshes them when something changed.
    func publishWidgets() {
        let piles = PileKind.allCases.map { kind -> WidgetSnapshot.PileStat in
            let count = kind == .similar
                ? result.groups.reduce(0) { $0 + $1.deleteIds.count }
                : (result.piles[kind]?.itemIds.count ?? 0)
            return .init(slug: kind.slug, title: kind.shortTitle, icon: kind.icon,
                         count: count, bytes: result.piles[kind]?.reclaimableBytes ?? 0)
        }
        var snapshot = WidgetSnapshot(reclaimable: reclaimable, piles: piles, onThisDayCount: onThisDayCount,
                                      onThisDayDay: Self.dayString(Date()), streak: currentStreak,
                                      updated: lastSnapshot?.updated ?? Date())
        guard snapshot != lastSnapshot else { return }
        snapshot.updated = Date()
        snapshot.save()
        lastSnapshot = snapshot
        Task { await writeMemoryImage() }
    }

    /// Saves one picture from today's memories for the On This Day widget, big enough for an iPad medium widget.
    private func writeMemoryImage() async {
        guard let url = WidgetSnapshot.memoryImageURL else { WidgetCenter.shared.reloadAllTimelines(); return }
        let ids = onThisDayIds
        let pick = ids.isEmpty ? nil : ids[ids.count / 2]
        if pick != memoryImageId {
            memoryImageId = pick
            if let pick, let image = await Thumbnails.shared.image(for: pick, size: CGSize(width: 360, height: 360), scale: 2),
               let data = image.jpegData(compressionQuality: 0.8) {
                try? data.write(to: url, options: .atomic)
            } else {
                try? FileManager.default.removeItem(at: url)
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: - Derived

    var reclaimable: Int64 { result.reclaimableBytes }

    func pile(_ kind: PileKind) -> Pile? { result.piles[kind] }

    /// Photos taken on today's date in past years, oldest first. Cached, because the home screen asks often.
    var onThisDayIds: [String] {
        let key = "\(Self.dayString(Date()))-\(result.orderedIds.count)-\(result.orderedIds.first ?? "")"
        if key == onThisDayKey { return onThisDayCached }
        let ids = DeckSource.onThisDay.ids(in: result)
        onThisDayKey = key
        onThisDayCached = ids
        return ids
    }
    var onThisDayCount: Int { onThisDayIds.count }
    @ObservationIgnored private var onThisDayKey = ""
    @ObservationIgnored private var onThisDayCached: [String] = []

    func bytes(of ids: some Sequence<String>) -> Int64 { ids.reduce(0) { $0 + (result.items[$1]?.bytes ?? 0) } }

    var cloudPlans: [CloudPlan] { cloudProvider == "Google" ? CloudPlans.googleOne : CloudPlans.iCloud }

    /// Calendar yesterday, so the streak survives days that are 23 or 25 hours long.
    static func yesterday(from date: Date = Date()) -> String {
        dayString(Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date.addingTimeInterval(-86_400))
    }

    static func dayString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}
