import Foundation
import Observation
import Photos
import PhotosUI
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
    /// Which photos scans look at, by date. Saved between launches.
    private(set) var scanRange: ScanRange
    /// Whether results show while a scan runs: on the first scan and after the range changes, when the
    /// person is waiting on it. A routine rescan keeps the last results on screen until the new ones are
    /// complete, so the counts don't drop and climb back.
    private(set) var showsPartialResults = true
    /// What the running scan has found so far, for the full-screen scan. Filled on every scan, also when the
    /// home screen keeps showing the last results.
    private(set) var scanLive = ScanLive()
    private(set) var storage = DeviceStorage.current()

    // Progress the person has made
    private(set) var totalFreed: Int64
    /// Room freed on each day with a cleanup, oldest first, for the storage view's chart. Kept to 90 days.
    private(set) var freedLog: [FreedDay] = []
    private(set) var streak: Int
    /// Room freed without Pro, counted against the free 1 GB. Kept across reinstalls (see FreeAllowanceStore).
    private(set) var freeCleaningUsed: Int64
    private(set) var reviewedToday: Int

    // Settings
    var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.onboarded) } }
    var hapticsOn: Bool { didSet { defaults.set(hapticsOn, forKey: Keys.haptics) } }
    var cloudProvider: String { didSet { defaults.set(cloudProvider, forKey: Keys.cloud) } }
    /// Whether the Sunday tidy reminder is on. Off until the person turns it on.
    private(set) var tidyReminderOn: Bool
    private(set) var keepForever: Set<String>
    /// Photos the person said aren't private, so the private-photo finder leaves them out.
    private(set) var notPrivate: Set<String>

    let store = Store()

    @ObservationIgnored private var lastCleanDay: String
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var scanWorker: Task<ScanResult, Never>?
    /// Bumped for every scan, so results from a scan that was replaced are ignored.
    @ObservationIgnored private var scanGeneration = 0
    /// Something asked for a fresh scan while one was running; it starts as soon as that one ends.
    @ObservationIgnored private var rescanWhenDone = false
    /// Deleted, favourited or kept-forever while a scan was running, so they're taken out of its results too.
    @ObservationIgnored private var removedDuringScan = Set<String>()
    @ObservationIgnored private var unsuggestedDuringScan = Set<String>()
    @ObservationIgnored private let cache = AnalysisCache()
    /// The scan's progress on the Lock Screen and in the Dynamic Island.
    @ObservationIgnored private let liveActivity = ScanLiveActivity()
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var libraryChanged = false
    /// Roomy's own deletes, favourites and compressions also notify the change watcher. Those are already
    /// reflected in the results, so they shouldn't force a full rescan.
    @ObservationIgnored private var ownChanges = 0
    @ObservationIgnored private var ownChangesUntil = Date.distantPast
    @ObservationIgnored private var watcher: PhotoLibrary.ChangeWatcher?

    private enum Keys {
        static let onboarded = "onboarded", haptics = "haptics", cloud = "cloudProvider", keep = "keepForever"
        static let freed = "totalFreed", streak = "streak", lastClean = "lastCleanDay"
        static let reviewed = "reviewedToday", reviewedDay = "reviewedDay", range = "scanRange"
        static let freedLog = "freedLog", notPrivate = "notPrivate", tidyReminder = "tidyReminder"
    }

    init() {
        hasOnboarded = defaults.bool(forKey: Keys.onboarded)
        hapticsOn = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        cloudProvider = defaults.string(forKey: Keys.cloud) ?? "iCloud"
        keepForever = Set(defaults.stringArray(forKey: Keys.keep) ?? [])
        notPrivate = Set(defaults.stringArray(forKey: Keys.notPrivate) ?? [])
        tidyReminderOn = defaults.bool(forKey: Keys.tidyReminder)
        if let data = defaults.data(forKey: Keys.range), let range = try? JSONDecoder().decode(ScanRange.self, from: data) {
            scanRange = range
        } else {
            scanRange = .allTime
        }
        totalFreed = Int64(defaults.integer(forKey: Keys.freed))
        freeCleaningUsed = FreeAllowanceStore.load()
        if let data = defaults.data(forKey: Keys.freedLog), let log = try? JSONDecoder().decode([FreedDay].self, from: data) {
            freedLog = log
        }
        streak = defaults.integer(forKey: Keys.streak)
        lastCleanDay = defaults.string(forKey: Keys.lastClean) ?? ""
        let today = Self.dayString(Date())
        reviewedToday = defaults.string(forKey: Keys.reviewedDay) == today ? defaults.integer(forKey: Keys.reviewed) : 0
        refreshAccess()
        startWatching()
    }

    /// Notes changes made in Photos while Roomy is open or in the background. Roomy's own deletes also land
    /// here, but those are already reflected, so the flag only triggers a rescan the next time the app opens.
    private func startWatching() {
        guard watcher == nil, access == .full || access == .limited else { return }
        watcher = PhotoLibrary.ChangeWatcher { [weak self] in
            Task { @MainActor in
                // A change during a scan counts too: the scan may already have read past it.
                guard let self, self.ownChanges == 0, Date() > self.ownChangesUntil else { return }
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
        liveActivity.appBecameActive(scanning: isScanning)
        refreshAccess()
        // Prices that failed to load offline get another try; otherwise just re-check access (renewals, refunds).
        Task { if store.loadState == .failed { await store.load() } else { await store.refresh() } }
        guard hasOnboarded else { return }
        if access == .denied || access == .unknown {
            // Access was turned off in Settings: forget what the last scan found, here and in the widgets.
            stopScanning()
            if !result.orderedIds.isEmpty {
                result = ScanResult()
                publishWidgets()
            }
            return
        }
        startWatching()
        if before != access {
            // Different photos are visible now (say limited to full), so start over rather than show old ones.
            libraryChanged = false
            scan(restart: true)
        } else {
            // Edits made in Photos mean the old results are stale.
            let stale = libraryChanged
            libraryChanged = false
            scan(force: stale)
        }
    }

    /// Stops the scan the person is watching. The last full results stay on screen.
    func cancelScan() {
        stopScanning()
        scanStage = .done
    }

    /// Stops a running scan and drops its results.
    private func stopScanning() {
        guard isScanning else { return }
        scanGeneration += 1
        scanWorker?.cancel()
        scanTask?.cancel()
        scanWorker = nil
        isScanning = false
        rescanWhenDone = false
        liveActivity.scanCancelled()
    }

    /// Lets the person add photos to a limited selection without leaving the app.
    func chooseMorePhotos() {
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }),
              let root = scene.keyWindow?.rootViewController else { return }
        var top = root
        while let presented = top.presentedViewController { top = presented }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: top) { [weak self] _ in
            // A different set of photos is visible now, so start over.
            Task { @MainActor in self?.scan(restart: true) }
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
    /// - Parameters:
    ///   - force: scan even if the last scan was moments ago. If a scan is running, another follows it.
    ///   - restart: stop a running scan and start again now, for when what to scan has changed.
    func scan(force: Bool = false, restart: Bool = false) {
        guard access == .full || access == .limited else { return }
        if isScanning {
            if restart {
                scanWorker?.cancel()
                scanTask?.cancel()
                isScanning = false
            } else {
                if force { rescanWhenDone = true }
                return
            }
        } else if !force && !restart, let lastScan, Date().timeIntervalSince(lastScan) < 300 {
            return
        }
        rescanWhenDone = false
        removedDuringScan = []
        unsuggestedDuringScan = []
        scanGeneration += 1
        let generation = scanGeneration
        // Show results as they come on the first scan and when the range changed; otherwise keep the old ones.
        showsPartialResults = restart || result.orderedIds.isEmpty
        if restart { result = ScanResult() }
        isScanning = true
        scanFraction = 0
        scanStage = .reading
        scanLive = ScanLive()
        // On a rescan the newest photos are already known, so the full-screen scan has photos to show at once.
        scanLive.recentIds = Array(result.orderedIds.prefix(30))
        storage = DeviceStorage.current()
        liveActivity.scanStarted(foundBytes: showsPartialResults ? 0 : result.reclaimableBytes, personWaiting: showsPartialResults)
        let engine = ScanEngine(cache: cache, keepForever: keepForever, range: scanRange)
        // The heavy work runs on a background task and streams progress back.
        // This outer task stays on the main actor, so `self` is never touched
        // from concurrent code (safe under Swift 6 strict concurrency).
        let (updates, continuation) = AsyncStream<ScanProgress>.makeStream(bufferingPolicy: .bufferingNewest(1))
        let worker = Task.detached(priority: .utility) {
            let final = await engine.run { continuation.yield($0) }
            continuation.finish()
            return final
        }
        scanWorker = worker
        scanTask = Task { [weak self] in
            for await progress in updates {
                guard let self, generation == self.scanGeneration else { break }
                self.apply(progress)
            }
            let final = await worker.value
            guard let self, generation == self.scanGeneration, !Task.isCancelled else { return }
            self.result = self.reconciled(final)
            self.scanLive.update(from: self.result, total: self.result.orderedIds.count)
            self.isScanning = false
            self.scanStage = .done
            self.scanFraction = 1
            self.lastScan = Date()
            self.scanWorker = nil
            self.liveActivity.scanFinished(foundBytes: self.result.reclaimableBytes, items: self.result.orderedIds.count)
            self.publishWidgets()
            if self.rescanWhenDone { self.scan(force: true) }
        }
    }

    /// Shows only photos from `range` from now on, and scans again.
    func setScanRange(_ range: ScanRange) {
        guard range != scanRange else { return }
        scanRange = range
        if let data = try? JSONEncoder().encode(range) { defaults.set(data, forKey: Keys.range) }
        scan(restart: true)
    }

    private func apply(_ progress: ScanProgress) {
        guard isScanning else { return }
        scanStage = progress.stage
        scanFraction = max(scanFraction, progress.fraction)
        if let partial = progress.partial {
            let seen = reconciled(partial)
            scanLive.update(from: seen, total: progress.total)
            if showsPartialResults { result = seen }
        }
        liveActivity.progress(stage: .init(progress.stage), fraction: scanFraction, foundBytes: result.reclaimableBytes)
    }

    /// A scan's results, minus anything deleted, favourited or kept forever since the scan started.
    private func reconciled(_ scanned: ScanResult) -> ScanResult {
        var r = scanned
        r.remove(removedDuringScan)
        r.unsuggest(unsuggestedDuringScan)
        return r
    }

    func clearCache() async {
        await cache.clear()
        scan(restart: true)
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
        if isScanning { removedDuringScan.formUnion(removed) }
        storage = DeviceStorage.current()
        totalFreed += freed
        defaults.set(Int(totalFreed), forKey: Keys.freed)
        if !hasPlan, freed > 0 {
            freeCleaningUsed += freed
            FreeAllowanceStore.save(freeCleaningUsed)
        }
        logFreed(freed)
        bumpStreak()
        publishWidgets()
    }

    private func logFreed(_ bytes: Int64) {
        guard bytes > 0 else { return }
        let today = Self.dayString(Date())
        if let last = freedLog.indices.last, freedLog[last].day == today {
            freedLog[last].bytes += bytes
        } else {
            freedLog.append(FreedDay(day: today, bytes: bytes))
        }
        if freedLog.count > 90 { freedLog.removeFirst(freedLog.count - 90) }
        if let data = try? JSONEncoder().encode(freedLog) { defaults.set(data, forKey: Keys.freedLog) }
    }

    /// Counts swipe-deck decisions for the daily streak.
    func noteReviewed(_ count: Int = 1) {
        reviewedToday += count
        defaults.set(reviewedToday, forKey: Keys.reviewed)
        defaults.set(Self.dayString(Date()), forKey: Keys.reviewedDay)
        if reviewedToday >= 10 { bumpStreak() }
    }

    /// Takes back one swipe-deck decision that was undone, so an undo and a second swipe count once.
    func noteUnreviewed() {
        guard reviewedToday > 0, defaults.string(forKey: Keys.reviewedDay) == Self.dayString(Date()) else { return }
        reviewedToday -= 1
        defaults.set(reviewedToday, forKey: Keys.reviewed)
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
        result.unsuggest([id])
        if isScanning { unsuggestedDuringScan.insert(id) }
        publishWidgets()
    }

    func favorite(_ id: String) async {
        await performingOwnChanges { await PhotoLibrary.setFavorite(id, true) }
        if var item = result.items[id] { item.isFavorite = true; result.items[id] = item }
        removeFromSuggestions(id)
    }

    /// Takes back a favourite made in the swipe deck. It comes back into the piles on the next scan.
    func unfavorite(_ id: String) async {
        await performingOwnChanges { await PhotoLibrary.setFavorite(id, false) }
        if var item = result.items[id] { item.isFavorite = false; result.items[id] = item }
    }

    // MARK: - Private photos

    /// Photos of ID documents and cards the scan found, newest first, leaving out any the person kept.
    var privateIds: [String] {
        PrivateDocs.ids(result.privateKinds.keys.compactMap { result.items[$0] }, kinds: result.privateKinds,
                        notPrivate: notPrivate)
    }

    func privateKind(_ id: String) -> PrivateDocs.Kind { result.privateKinds[id] ?? .none }

    /// Moves photos to the Hidden album. Free, and not counted against the free 1 GB, because it moves photos
    /// rather than freeing room. Returns how many were hidden.
    @discardableResult
    func hide(_ ids: [String]) async -> Int {
        let unique = Array(Set(ids))
        guard !unique.isEmpty else { return 0 }
        let hidden = await performingOwnChanges { await PhotoLibrary.setHidden(unique) }
        guard !hidden.isEmpty else { return 0 }
        // Scans don't read the Hidden album, so the photos leave the results as they would on the next scan.
        let gone = Set(hidden)
        result.remove(gone)
        if isScanning { removedDuringScan.formUnion(gone) }
        publishWidgets()
        return hidden.count
    }

    /// The person says these aren't private, so the finder stops offering them.
    func markNotPrivate(_ ids: [String]) {
        notPrivate.formUnion(ids)
        defaults.set(Array(notPrivate), forKey: Keys.notPrivate)
    }

    // MARK: - Sunday tidy

    /// This week's look-alike extras and screenshots, at most 60, for the Sunday tidy. Cached, and worked out
    /// again when the hour or the results change.
    var tidyPicks: WeeklyTidy.Picks {
        let shots = result.piles[.screenshots]?.itemIds ?? []
        let deletes = result.groups.reduce(0) { $0 + $1.deleteIds.count }
        let hour = Int(Date().timeIntervalSince1970 / 3600)
        let key = "\(hour)-\(result.orderedIds.count)-\(result.orderedIds.first ?? "")-\(shots.count)-\(deletes)-\(keepForever.count)"
        if key == tidyKey { return tidyCached }
        let picks = WeeklyTidy.pick(screenshots: shots, lookAlikes: result.groups.flatMap(\.deleteIds),
                                    items: result.items, now: Int64(Date().timeIntervalSince1970))
        tidyKey = key
        tidyCached = picks
        return picks
    }
    @ObservationIgnored private var tidyKey = ""
    @ObservationIgnored private var tidyCached = WeeklyTidy.Picks()

    /// Whether home shows the Sunday tidy now: from Saturday to Monday, when this week left something to clear.
    var showsTidy: Bool {
        guard lastScan != nil, !(isScanning && showsPartialResults) else { return false }
        return WeeklyTidy.showsOn(weekday: Calendar.current.component(.weekday, from: Date())) && !tidyPicks.isEmpty
    }

    /// Turns the Sunday reminder on or off. Returns false when notifications are off for Roomy in Settings.
    @discardableResult
    func setTidyReminder(_ on: Bool) async -> Bool {
        if on {
            let scheduled = await TidyReminder.enable()
            tidyReminderOn = scheduled
        } else {
            TidyReminder.disable()
            tidyReminderOn = false
        }
        defaults.set(tidyReminderOn, forKey: Keys.tidyReminder)
        return tidyReminderOn == on
    }

    // MARK: - Free scan, paid clean

    var isPro: Bool { store.isPro }

    /// Pro or its free trial: clearing has no limit.
    var hasPlan: Bool { store.plan != nil }

    /// What's left of the free 1 GB, or nil with Pro, where there's no limit to show.
    var freeCleaningLeft: Int64? { hasPlan ? nil : FreeAllowance.left(used: freeCleaningUsed) }

    /// Clearing (deleting, compressing, making stills) is open with Pro, or while some of the free 1 GB is left.
    /// Scanning never needs either.
    var canClear: Bool { Tier.allows(.clear, plan: store.plan, freeLeft: freeCleaningLeft ?? 0) }

    /// Whether clearing this much room can go ahead now.
    func mayClear(_ bytes: Int64) -> Bool {
        Tier.clearable(bytes: bytes, plan: store.plan, freeLeft: freeCleaningLeft ?? 0)
    }

    /// Clears `ids` straight away when Pro or the free allowance covers them, and returns nil. Otherwise
    /// returns the plans to show, with the clear ready to carry on if the person starts Pro, and, when some of
    /// the free 1 GB is left, the choice to clear just what fits in it.
    /// `size` is the room each item would free: its size for a delete, the expected saving for a compression.
    func requestClear(_ ids: [String], size: (String) -> Int64, reason: String,
                      run: @escaping ([String]) -> Void) -> PendingClear? {
        let total = ids.reduce(Int64(0)) { $0 + max(0, size($1)) }
        if mayClear(total) {
            run(ids)
            return nil
        }
        let left = freeCleaningLeft ?? 0
        let fit = FreeAllowance.fit(ids, left: left, size: size)
        let partial: PendingClear.Partial? = fit.ids.isEmpty ? nil : PendingClear.Partial(
            title: "Clear \(fit.ids.count) for free (\(Format.bytes(fit.bytes)))",
            action: { run(fit.ids) })
        let allowance = left > 0
            ? "You have \(Format.bytes(left)) of free cleaning left, and this is \(Format.bytes(total))."
            : "You've used your free \(Format.bytes(FreeAllowance.limit)) of cleaning."
        return PendingClear(reason: "\(reason) \(allowance)", partial: partial) { run(ids) }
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

    /// The home screen's memories card: today in past years, or the nearest thing to it. Cached like
    /// `onThisDayIds`, and worked out again when the day or the library changes.
    var homeMemory: HomeMemory? {
        let key = "\(Self.dayString(Date()))-\(result.orderedIds.count)-\(result.orderedIds.first ?? "")-\(result.orderedIds.last ?? "")"
        if key == homeMemoryKey { return homeMemoryCached }
        let memory = HomeMemory.pick(in: result)
        homeMemoryKey = key
        homeMemoryCached = memory
        return memory
    }
    @ObservationIgnored private var homeMemoryKey = ""
    @ObservationIgnored private var homeMemoryCached: HomeMemory?

    /// When the device fills up at the pace the photo library has grown lately. Nil until a scan is done.
    /// Cached, and worked out again when the day, the library or the free space changes.
    var spaceForecast: SpaceForecast.Result? {
        guard lastScan != nil, !(isScanning && showsPartialResults), storage.total > 0 else { return nil }
        let key = "\(Self.dayString(Date()))-\(result.orderedIds.count)-\(result.orderedIds.first ?? "")-\(storage.available / 50_000_000)-\(scanRange.hashValue)"
        if key == forecastKey { return forecastCached }
        let now = Date()
        let items = result.orderedIds.compactMap { result.items[$0] }
        let forecast = SpaceForecast.make(items, freeBytes: storage.available, now: Int64(now.timeIntervalSince1970),
                                          coveredDays: scanRange.recentDaysCovered(now: now))
        forecastKey = key
        forecastCached = forecast
        return forecast
    }
    @ObservationIgnored private var forecastKey = ""
    @ObservationIgnored private var forecastCached: SpaceForecast.Result?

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

/// Room freed on one day ("yyyy-MM-dd" in the person's time zone).
struct FreedDay: Codable, Hashable, Sendable {
    let day: String
    var bytes: Int64
}

/// What a running scan has found so far: how far it has read, the room found and each pile's count, with a
/// few of the newest photos to show. Kept small, because it changes several times a second.
struct ScanLive: Equatable {
    var read = 0
    var total = 0
    var foundBytes: Int64 = 0
    var pileCounts: [PileKind: Int] = [:]
    /// The photo the scan last put in each pile, to show as it lands there.
    var pileCovers: [PileKind: String] = [:]
    /// The newest photos and videos read, for the moving rows.
    var recentIds: [String] = []

    mutating func update(from result: ScanResult, total: Int) {
        read = result.orderedIds.count
        self.total = max(total, read)
        foundBytes = result.reclaimableBytes
        for kind in PileKind.allCases {
            let ids = result.piles[kind]?.itemIds ?? []
            pileCounts[kind] = ids.count
            pileCovers[kind] = ids.last
        }
        // Fill up to 30 and then keep them, so the rows don't reshuffle while they move. On a rescan the rows
        // start with the last scan's newest photos, and a shorter partial list never replaces them.
        if recentIds.count < 30, read > recentIds.count {
            recentIds = Array(result.orderedIds.prefix(30))
        }
    }
}
