import Foundation
import Photos
import RoomyCore

/// A set of look-alikes (photos, videos or a burst) with the shot Roomy suggests keeping.
struct SimilarGroup: Identifiable, Hashable, Sendable {
    enum Kind: Sendable { case photos, videos, burst }
    let id: String
    let kind: Kind
    /// Every item in the group, best first.
    let ids: [String]
    let keepId: String
    let deleteIds: [String]
    let reclaimableBytes: Int64
}

/// Everything a scan found. Only ids and numbers; images are loaded on demand.
struct ScanResult: Sendable {
    var items: [String: MediaItem] = [:]
    /// Library order, newest first (burst frames that Photos hides are not in here).
    var orderedIds: [String] = []
    var groups: [SimilarGroup] = []
    var piles: [PileKind: Pile] = [:]
    var screenshotKinds: [String: ScreenshotRules.Kind] = [:]
    /// Photos saved from chats whose text makes them a greeting, meme or quote.
    var forwardKinds: [String: Forwards.Kind] = [:]
    /// Photos and screenshots that show an ID document or card. Offered for the Hidden album, never deleted.
    var privateKinds: [String: PrivateDocs.Kind] = [:]
    var libraryBytes: Int64 = 0
    var selfieIds: Set<String> = []
    /// Why each suggested item was suggested, in plain words with the numbers and limits behind it.
    /// Shown in test builds so a real-phone test can say exactly what went wrong.
    var reasons: [String: String] = [:]
    /// Photos Roomy couldn't look at because neither the original nor a preview was on the phone.
    var unreadable = 0

    /// Room the piles could make, counting each item once and at its own size. A video that is both a
    /// look-alike and large counts as a delete, since deleting frees more than compressing.
    var reclaimableBytes: Int64 {
        var seen = Set<String>()
        var sum: Int64 = 0
        let order: [PileKind] = [.similar, .blurry, .forwards, .screenshots, .expiredScreenshots, .largeVideos, .livePhotos]
        for kind in order {
            guard let pile = piles[kind] else { continue }
            for id in pile.itemIds where seen.insert(id).inserted {
                sum += Self.saving(of: items[id], in: kind)
            }
        }
        return sum
    }

    /// What clearing one item from a pile saves: the whole file, half a large video, or a Live Photo's video part.
    static func saving(of item: MediaItem?, in kind: PileKind) -> Int64 {
        guard let item else { return 0 }
        switch kind {
        case .largeVideos: return Int64(Double(item.bytes) * Piles.compressionSavingRatio)
        case .livePhotos: return item.livePhotoVideoBytes
        default: return item.bytes
        }
    }

    /// Takes items out of the suggestions but keeps them in the library, for photos the person just
    /// favourited or chose to keep forever.
    mutating func unsuggest(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        groups = groups.compactMap { g in
            let deletes = g.deleteIds.filter { !ids.contains($0) }
            let members = g.ids.filter { !ids.contains($0) || $0 == g.keepId }
            guard !deletes.isEmpty, members.count >= 2 else { return nil }
            return SimilarGroup(id: g.id, kind: g.kind, ids: members, keepId: g.keepId, deleteIds: deletes,
                                reclaimableBytes: deletes.reduce(0) { $0 + (items[$1]?.bytes ?? 0) })
        }
        for (kind, pile) in piles where kind != .similar {
            let left = pile.itemIds.filter { !ids.contains($0) }
            guard left.count != pile.itemIds.count else { continue }
            piles[kind] = Pile(kind: kind, itemIds: left, reclaimableBytes: left.reduce(0) { $0 + Self.saving(of: items[$1], in: kind) })
        }
        if piles[.similar] != nil {
            piles[.similar] = Pile(kind: .similar, itemIds: groups.flatMap(\.deleteIds),
                                   reclaimableBytes: groups.reduce(0) { $0 + $1.reclaimableBytes })
        }
        for id in ids { reasons.removeValue(forKey: id) }
    }

    /// Every item suggested anywhere, for checks after a change.
    var suggestedIds: Set<String> {
        Set(piles.values.flatMap(\.itemIds)).union(groups.flatMap(\.deleteIds))
    }

    /// Removes deleted or replaced items everywhere, so the UI updates without a rescan.
    mutating func remove(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        let inLibrary = Set(orderedIds)
        for id in ids {
            if let item = items[id], inLibrary.contains(id) { libraryBytes -= item.bytes }
        }
        orderedIds.removeAll { ids.contains($0) }
        selfieIds.subtract(ids)
        for id in ids { reasons.removeValue(forKey: id); privateKinds.removeValue(forKey: id) }
        groups = groups.compactMap { g in
            let keep = g.ids.filter { !ids.contains($0) }
            guard keep.count >= 2, !ids.contains(g.keepId) else { return nil }
            let deletes = g.deleteIds.filter { !ids.contains($0) }
            guard !deletes.isEmpty else { return nil }
            return SimilarGroup(id: g.id, kind: g.kind, ids: keep, keepId: g.keepId, deleteIds: deletes,
                                reclaimableBytes: deletes.reduce(0) { $0 + (items[$1]?.bytes ?? 0) })
        }
        for (kind, pile) in piles {
            let left = pile.itemIds.filter { !ids.contains($0) }
            piles[kind] = Pile(kind: kind, itemIds: left, reclaimableBytes: left.reduce(0) { $0 + Self.saving(of: items[$1], in: kind) })
        }
        if piles[.similar] != nil {
            piles[.similar] = Pile(kind: .similar, itemIds: groups.flatMap(\.deleteIds),
                                   reclaimableBytes: groups.reduce(0) { $0 + $1.reclaimableBytes })
        }
        for id in ids { items.removeValue(forKey: id) }
    }
}

struct ScanProgress: Sendable {
    enum Stage: Sendable { case reading, analysing, grouping, done }
    var stage: Stage
    var fraction: Double
    var partial: ScanResult?
    /// How many photos and videos this scan covers, for "Reading 2,340 of 18,240".
    var total: Int = 0
}

/// Reads the library, analyses it on the phone and builds the piles. Runs off the main thread.
struct ScanEngine {
    /// Photos taken within this many seconds of each other are compared for look-alikes.
    static let photoGapSec: Int64 = 90
    static let videoGapSec: Int64 = 600
    /// Cosine distance between Vision feature prints below which two shots count as look-alikes.
    /// Starting value; tune on real libraries in testing (phase 6).
    static let similarThreshold = 0.12
    /// Fallback when there's no feature print: difference hashes this many bits apart or closer are look-alikes.
    static let hashThreshold = 6
    /// Largest group shown at once, so nobody is asked to review thousands in one go.
    static let maxGroupSize = 50

    let cache: AnalysisCache
    let keepForever: Set<String>
    /// Only photos taken in this range are read and analysed.
    var range: ScanRange = .allTime

    /// One photo or video to measure.
    private struct Job {
        let asset: PHAsset
        let item: MediaItem
        let wantFeature: Bool
        let wantFaces: Bool
    }

    /// How often partial results go to the screen while a scan runs.
    static let updateInterval: Duration = .milliseconds(300)

    func run(update: @escaping @Sendable (ScanProgress) -> Void) async -> ScanResult {
        var result = ScanResult()
        let clock = ContinuousClock()
        var lastUpdate = clock.now

        // 1. Read the library, newest first. Sizes come from the cache when a photo hasn't changed since the
        //    last scan; the rest are read several at a time. The quick piles fill in while this runs.
        let fetch = PhotoLibrary.fetchAll(range: range)
        var ordered: [PHAsset] = []
        ordered.reserveCapacity(fetch.count)
        fetch.enumerateObjects { a, _, _ in ordered.append(a) }
        var assets: [String: PHAsset] = [:]
        assets.reserveCapacity(ordered.count)
        result.items.reserveCapacity(ordered.count)
        result.orderedIds.reserveCapacity(ordered.count)
        let total = max(ordered.count, 1)
        let knownSizes = await cache.sizeSnapshot()
        var freshSizes: [String: CachedSize] = [:]
        for start in stride(from: 0, to: ordered.count, by: 400) {
            if Task.isCancelled { return result }
            let chunk = Array(ordered[start..<min(start + 400, ordered.count)])
            for (asset, size) in zip(chunk, Self.readSizes(chunk, cached: knownSizes)) {
                let item = PhotoLibrary.mediaItem(for: asset, keepForever: keepForever,
                                                  total: size.total, pairedVideo: size.pairedVideo)
                if let fresh = size.fresh { freshSizes[item.id] = fresh }
                assets[item.id] = asset
                result.items[item.id] = item
                result.orderedIds.append(item.id)
                result.libraryBytes += item.bytes
            }
            if clock.now - lastUpdate > Self.updateInterval {
                lastUpdate = clock.now
                Self.buildFastPiles(&result)
                update(ScanProgress(stage: .reading, fraction: Self.readShare * Double(result.orderedIds.count) / Double(total),
                                    partial: result, total: ordered.count))
            }
        }
        await cache.storeSizes(freshSizes)
        let readItems = result.items
        result.selfieIds = Self.selfieIds().filter { readItems[$0] != nil }
        let all = result.orderedIds.compactMap { result.items[$0] }
        Self.buildFastPiles(&result)
        lastUpdate = clock.now
        update(ScanProgress(stage: .analysing, fraction: Self.readShare, partial: result, total: ordered.count))

        // 2. Work out which items need a feature print: only those taken close in time to another.
        let photoCandidates = Self.neighbours(all.filter { $0.kind == .photo }, gap: Self.photoGapSec)
        let videoCandidates = Self.neighbours(all.filter { $0.kind == .video }, gap: Self.videoGapSec)

        // 3. Analyse, newest first, a few at a time, reusing the cache.
        let jobs = all.compactMap { item -> Job? in
            let isPhoto = item.kind == .photo
            let wantFeature = isPhoto ? photoCandidates.contains(item.id) : videoCandidates.contains(item.id)
            guard isPhoto || wantFeature, let asset = assets[item.id] else { return nil }
            return Job(asset: asset, item: item, wantFeature: wantFeature, wantFaces: wantFeature && isPhoto)
        }
        var analyses: [String: Analysis] = [:]
        analyses.reserveCapacity(jobs.count)
        await analyseAll(jobs) { item, analysis, done in
            if let analysis {
                analyses[item.id] = analysis
                if let raw = analysis.screenshotKind, let kind = ScreenshotRules.Kind(rawValue: raw), kind != .none {
                    result.screenshotKinds[item.id] = kind
                }
                if let raw = analysis.forwardKind, let kind = Forwards.Kind(rawValue: raw), kind != .none {
                    result.forwardKinds[item.id] = kind
                }
                if let raw = analysis.privateKind, let kind = PrivateDocs.Kind(rawValue: raw), kind != .none {
                    result.privateKinds[item.id] = kind
                }
            } else if item.kind == .photo {
                result.unreadable += 1
            }
            if clock.now - lastUpdate > Self.updateInterval {
                lastUpdate = clock.now
                Self.buildQualityPiles(&result, analyses: analyses)
                let share = Double(done) / Double(max(jobs.count, 1))
                update(ScanProgress(stage: .analysing, fraction: Self.readShare + Self.analyseShare * share, partial: result, total: ordered.count))
            }
        }
        if Task.isCancelled { return result }
        Self.buildQualityPiles(&result, analyses: analyses)

        // 4. Group look-alikes and bursts and pick the best shot in each.
        update(ScanProgress(stage: .grouping, fraction: Self.readShare + Self.analyseShare, partial: result, total: ordered.count))
        var groups: [SimilarGroup] = []
        var reasons = result.reasons
        let byId = result.items
        groups += group(all.filter { photoCandidates.contains($0.id) }, kind: .photos, gap: Self.photoGapSec,
                        analyses: analyses, items: byId, reasons: &reasons)
        groups += group(all.filter { videoCandidates.contains($0.id) }, kind: .videos, gap: Self.videoGapSec,
                        analyses: analyses, items: byId, reasons: &reasons)
        result.reasons = reasons
        groups += await bursts(ordered, result: &result)
        if Task.isCancelled { return result }
        result.groups = groups.sorted { $0.reclaimableBytes > $1.reclaimableBytes }
        result.piles[.similar] = Pile(kind: .similar, itemIds: result.groups.flatMap(\.deleteIds),
                                      reclaimableBytes: result.groups.reduce(0) { $0 + $1.reclaimableBytes })

        // A date range only sees part of the library, so the cache keeps everything that still exists.
        let keep = range.isAllTime ? Set(result.items.keys) : PhotoLibrary.allIds().union(result.items.keys)
        await cache.prune(keeping: keep)
        await cache.save()
        update(ScanProgress(stage: .done, fraction: 1, partial: result, total: ordered.count))
        return result
    }

    /// Share of the progress bar for reading the library, then for analysing; grouping takes the rest.
    static let readShare = 0.15
    static let analyseShare = 0.75

    // MARK: - Steps

    /// File sizes for a batch of assets, from the cache where possible and otherwise read in parallel.
    private static func readSizes(_ assets: [PHAsset], cached: [String: CachedSize])
        -> [(total: Int64, pairedVideo: Int64, fresh: CachedSize?)] {
        typealias Size = (total: Int64, pairedVideo: Int64, fresh: CachedSize?)
        var out = [Size](repeating: (0, 0, nil), count: assets.count)
        guard !assets.isEmpty else { return out }
        out.withUnsafeMutableBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            DispatchQueue.concurrentPerform(iterations: assets.count) { i in
                base[i] = PhotoLibrary.sizes(of: assets[i], cached: cached[assets[i].localIdentifier])
            }
        }
        return out
    }

    /// Large videos, Live Photos and screenshots only need what Photos already knows, so they come first.
    private static func buildFastPiles(_ result: inout ScanResult) {
        let all = result.orderedIds.compactMap { result.items[$0] }
        result.piles[.largeVideos] = Piles.largeVideos(all)
        result.piles[.livePhotos] = Piles.livePhotos(all)
        result.piles[.screenshots] = Piles.screenshots(all)
    }

    /// Measures items a few at a time and hands each answer back as it arrives, roughly newest first.
    private func analyseAll(_ jobs: [Job], onEach: (MediaItem, Analysis?, _ done: Int) -> Void) async {
        guard !jobs.isEmpty else { return }
        let width = Analyzer.parallelWidth
        await withTaskGroup(of: (Int, Analysis?).self) { group in
            var next = 0
            while next < min(width, jobs.count) {
                let index = next, job = jobs[index]
                group.addTask {
                    (index, await analyse(job.asset, item: job.item, wantFeature: job.wantFeature, wantFaces: job.wantFaces))
                }
                next += 1
            }
            var done = 0
            for await (index, analysis) in group {
                done += 1
                onEach(jobs[index].item, analysis, done)
                // When cancelled, let the photos already started finish and start no more.
                guard !Task.isCancelled, next < jobs.count else { continue }
                let nextIndex = next, job = jobs[nextIndex]
                group.addTask {
                    (nextIndex, await analyse(job.asset, item: job.item, wantFeature: job.wantFeature, wantFaces: job.wantFaces))
                }
                next += 1
            }
        }
    }

    private func analyse(_ asset: PHAsset, item: MediaItem, wantFeature: Bool, wantFaces: Bool) async -> Analysis? {
        let modified = PhotoLibrary.modified(asset)
        let wantForwardText = Forwards.isCandidate(item)
        let wantPrivateCheck = item.kind == .photo
        if let cached = await cache.get(item.id, modified: modified),
           !wantFeature || cached.feature != nil || cached.dhashBits != nil,
           !item.isScreenshot || cached.screenshotKind != nil,
           !wantForwardText || cached.forwardKind != nil,
           !wantPrivateCheck || cached.privateKind != nil {
            return cached
        }
        guard let basic = await Analyzer.basicInBackground(asset, wantFeature: wantFeature, wantFaces: wantFaces,
                                                           isScreenshot: item.isScreenshot,
                                                           wantForwardText: wantForwardText,
                                                           wantPrivateCheck: wantPrivateCheck) else { return nil }
        var analysis = basic.0
        analysis.modified = modified
        // Apple's aesthetics model is slower, so it runs for look-alikes (to pick the best shot) and for
        // photos that would otherwise be called blurry or dark (so a good-looking shot is never suggested).
        let mightBeFlagged = !item.isScreenshot
            && (Self.blurReason(analysis, item: item) != nil || Self.darkReason(analysis) != nil)
        if wantFaces || mightBeFlagged, let a = await Analyzer.aesthetics(basic.1) {
            analysis.aesthetics = a.score
            analysis.isUtility = a.isUtility
        }
        await cache.set(item.id, analysis)
        return analysis
    }

    /// Why a photo would be called blurry, or nil if it wouldn't. Favours keeping: any missing signal,
    /// a sharp area, a good aesthetics score, or a preview too small to judge all mean "not blurry".
    static func blurReason(_ a: Analysis, item: MediaItem) -> String? {
        guard a.lowRes != true, a.version >= 2,
              Blur.isBlurry(sharpness: a.sharpness, sharpestArea: a.sharpestArea, aesthetics: a.aesthetics) else { return nil }
        var parts = ["Blurry: sharpness \(Int(a.sharpness)) (flagged under \(Int(Blur.blurryBelow)))",
                     "sharpest area \(Int(a.sharpestArea ?? 0)) (flagged under \(Int(Blur.sharpestAreaBelow)))"]
        if let s = a.aesthetics { parts.append(String(format: "Apple look score %.2f (kept at %.2f or more)", s, Blur.goodLookingAtLeast)) }
        return parts.joined(separator: ", ")
    }

    /// Why a photo would be called an accidental dark shot, or nil.
    static func darkReason(_ a: Analysis) -> String? {
        guard a.version >= 2, Blur.isAccidentallyDark(brightness: a.brightness, highlights: a.highlights) else { return nil }
        if let s = a.aesthetics, s >= Blur.goodLookingAtLeast { return nil }
        return String(format: "Very dark: brightness %.1f%% (flagged under %.0f%%), bright spots %.2f%% (night shots have %.1f%% or more)",
                      a.brightness * 100, Blur.darkBelow * 100, (a.highlights ?? 0) * 100, Blur.nightHighlightsAtLeast * 100)
    }

    private static func buildQualityPiles(_ result: inout ScanResult, analyses: [String: Analysis]) {
        var found: [String: String] = [:]
        let items = result.items
        let blurry = result.orderedIds.compactMap { id -> MediaItem? in
            guard let m = items[id], m.kind == .photo, !m.isProtected, !m.isScreenshot,
                  let a = analyses[id], !a.isUtility,
                  let reason = darkReason(a) ?? blurReason(a, item: m) else { return nil }
            found[id] = reason
            return m
        }
        result.reasons.merge(found) { _, new in new }
        result.piles[.blurry] = Pile(kind: .blurry, itemIds: blurry.map(\.id), reclaimableBytes: blurry.reduce(0) { $0 + $1.bytes })
        let now = Int64(Date().timeIntervalSince1970)
        let expired = result.orderedIds.compactMap { id -> MediaItem? in
            guard let m = result.items[id], !m.isProtected, let kind = result.screenshotKinds[id],
                  ScreenshotRules.isExpired(kind, createdAt: m.createdAt, now: now) else { return nil }
            return m
        }
        result.piles[.expiredScreenshots] = Pile(kind: .expiredScreenshots, itemIds: expired.map(\.id),
                                                 reclaimableBytes: expired.reduce(0) { $0 + $1.bytes })
        // A forwarded photo of an ID card is private, not clutter, so it never goes in the one-tap pile.
        let forwardKinds = result.forwardKinds.filter { result.privateKinds[$0.key] == nil }
        let forwards = Forwards.pile(result.orderedIds.compactMap { items[$0] }, kinds: forwardKinds)
        result.piles[.forwards] = forwards
        for id in forwards.itemIds {
            guard let m = items[id], result.reasons[id] == nil else { continue }
            let what = result.forwardKinds[id] == .greeting ? "greeting words" : "a few short lines of text, like a meme or quote"
            result.reasons[id] = "Forward: \(m.width)x\(m.height), no location, \(what)"
        }
    }

    private func group(_ items: [MediaItem], kind: SimilarGroup.Kind, gap: Int64,
                       analyses: [String: Analysis], items byId: [String: MediaItem],
                       reasons: inout [String: String]) -> [SimilarGroup] {
        var vectors: [String: [Float]] = [:]
        var hashes: [String: UInt64] = [:]
        for m in items {
            vectors[m.id] = analyses[m.id]?.featureVector
            hashes[m.id] = analyses[m.id]?.dhash
        }
        /// How alike two shots are, in words, or nil if they don't count as look-alikes.
        func likeness(_ a: String, _ b: String) -> String? {
            if kind == .videos, let ma = byId[a], let mb = byId[b] {
                let longer = max(ma.durationSec, mb.durationSec), shorter = min(ma.durationSec, mb.durationSec)
                if longer > 0, shorter / longer < 0.85 { return nil }
            }
            // Vision's feature print when both shots have one; otherwise the simpler difference hash.
            if let va = vectors[a], let vb = vectors[b], va.count == vb.count, !va.isEmpty {
                let d = cosineDistance(va, vb)
                return d < Self.similarThreshold
                    ? String(format: "Vision distance %.3f (look-alike under %.2f)", d, Self.similarThreshold) : nil
            }
            if let ha = hashes[a], let hb = hashes[b] {
                let d = hamming(ha, hb)
                return d <= Self.hashThreshold ? "Picture hash \(d) bits apart (look-alike at \(Self.hashThreshold) or fewer)" : nil
            }
            return nil
        }
        let clusters = clusterSimilar(items.map { Clusterable(id: $0.id, createdAt: $0.createdAt) }, maxGapSec: gap) {
            likeness($0, $1) != nil
        }
        var groups: [SimilarGroup] = []
        for chunk in clusters.flatMap({ $0.chunked(Self.maxGroupSize) }) {
            // Clusters link A to C through B even when A and C differ. Only suggest deleting shots that look
            // like the one being kept; the rest get another try as a group of their own.
            var remaining = chunk
            while remaining.count >= 2 {
                guard let g = makeGroup(remaining, kind: kind, analyses: analyses, items: byId) else { break }
                let close = g.deleteIds.filter { likeness(g.keepId, $0) != nil }
                if close.isEmpty {
                    remaining.removeAll { $0 == g.keepId }
                    continue
                }
                let members = Set(close + [g.keepId])
                groups.append(SimilarGroup(id: g.id, kind: g.kind, ids: g.ids.filter { members.contains($0) },
                                           keepId: g.keepId, deleteIds: close,
                                           reclaimableBytes: close.reduce(0) { $0 + (byId[$1]?.bytes ?? 0) }))
                for id in close {
                    let seconds = abs((byId[id]?.createdAt ?? 0) - (byId[g.keepId]?.createdAt ?? 0))
                    let sharp = analyses[id].map { String(format: ", sharpness %.0f vs %.0f for the kept shot", $0.sharpness, analyses[g.keepId]?.sharpness ?? 0) } ?? ""
                    reasons[id] = "Look-alike of the kept shot, \(seconds)s apart. " + (likeness(g.keepId, id) ?? "") + sharp
                }
                remaining.removeAll { members.contains($0) }
            }
        }
        return groups
    }

    private func makeGroup(_ ids: [String], kind: SimilarGroup.Kind, analyses: [String: Analysis],
                           items: [String: MediaItem]) -> SimilarGroup? {
        let candidates = ids.compactMap { id -> BestShot.Candidate? in
            guard let m = items[id] else { return nil }
            // Videos have no sharpness signal, so resolution and recency decide.
            return BestShot.Candidate(item: m, signals: analyses[id]?.signals ?? QualitySignals(sharpness: 100))
        }
        guard candidates.count >= 2 else { return nil }
        let pick = BestShot.pick(candidates)
        guard !pick.deleteIds.isEmpty else { return nil }
        let best = candidates.map(\.item.id).sorted { (pick.scores[$0] ?? 0) > (pick.scores[$1] ?? 0) }
        let ordered = [pick.keepId] + best.filter { $0 != pick.keepId }
        return SimilarGroup(id: ids[0], kind: kind, ids: ordered, keepId: pick.keepId, deleteIds: pick.deleteIds,
                            reclaimableBytes: pick.deleteIds.reduce(0) { $0 + (items[$1]?.bytes ?? 0) })
    }

    /// Bursts: Photos shows one frame but keeps them all. Frames the person picked in Photos are protected.
    private func bursts(_ assets: [PHAsset], result: inout ScanResult) async -> [SimilarGroup] {
        let options = PHFetchOptions()
        options.includeAllBurstAssets = true
        var groups: [SimilarGroup] = []
        for rep in assets where rep.representsBurst {
            guard let burstId = rep.burstIdentifier else { continue }
            let frames = PHAsset.fetchAssets(withBurstIdentifier: burstId, options: options)
            guard frames.count >= 2 else { continue }
            var ids: [String] = []
            var analyses: [String: Analysis] = [:]
            var jobs: [Job] = []
            var frameAssets: [PHAsset] = []
            frames.enumerateObjects { a, _, _ in frameAssets.append(a) }
            for frame in frameAssets {
                var item = PhotoLibrary.mediaItem(for: frame, keepForever: keepForever)
                if frame.burstSelectionTypes.contains(.userPick) { item.keepForever = true }
                result.items[item.id] = item
                ids.append(item.id)
                jobs.append(Job(asset: frame, item: item, wantFeature: false, wantFaces: true))
            }
            await analyseAll(jobs) { item, analysis, _ in
                if let analysis { analyses[item.id] = analysis }
            }
            for chunk in ids.chunked(Self.maxGroupSize) {
                if let g = makeGroup(chunk, kind: .burst, analyses: analyses, items: result.items) { groups.append(g) }
            }
            if Task.isCancelled { break }
        }
        return groups
    }

    // MARK: - Helpers

    /// Ids of items that have another item within `gap` seconds.
    static func neighbours(_ items: [MediaItem], gap: Int64) -> Set<String> {
        let sorted = items.sorted { $0.createdAt < $1.createdAt }
        var out = Set<String>()
        for i in sorted.indices.dropFirst() where sorted[i].createdAt - sorted[i - 1].createdAt <= gap {
            out.insert(sorted[i].id)
            out.insert(sorted[i - 1].id)
        }
        return out
    }

    static func selfieIds() -> Set<String> {
        let albums = PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: .smartAlbumSelfPortraits, options: nil)
        var ids = Set<String>()
        albums.enumerateObjects { album, _, _ in
            PHAsset.fetchAssets(in: album, options: nil).enumerateObjects { a, _, _ in ids.insert(a.localIdentifier) }
        }
        return ids
    }
}

extension Array {
    func chunked(_ size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map { Array(self[$0..<Swift.min($0 + size, count)]) }
    }
}
