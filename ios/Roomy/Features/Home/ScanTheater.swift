import SwiftUI
import RoomyCore

/// The full-screen scan the Scan button opens. Real photos from the library stream past under a mint beam,
/// the ring fills with the scan's real progress while the room found so far counts up, and each pile's tile
/// lights up with a light tap as the scan drops photos into it. When the scan ends the ring closes with a
/// ripple, says what it found, and hands back to the home screen.
///
/// Nothing here runs on a timer: every number and the ring come from the scan itself. A quick rescan, where
/// the cache already knows nearly everything, is over in about a second; a first scan plays out in full.
/// With Reduce Motion the rows stand still, the beam and ripple are left out, and changes fade.
struct ScanTheater: View {
    /// When this view opened, to tell a quick rescan from a long scan.
    let startedAt: Date
    /// Room Roomy could free before the scan, to say what it added.
    let reclaimBefore: Int64
    /// No results before this scan (a first scan or a new range), so the finish says the total, not the change.
    let firstScan: Bool
    /// Called once when this view should go: `stopped` is true when the person stopped the scan.
    let onClose: (_ stopped: Bool) -> Void

    init(startedAt: Date, reclaimBefore: Int64, firstScan: Bool, onClose: @escaping (_ stopped: Bool) -> Void) {
        self.startedAt = startedAt
        self.reclaimBefore = reclaimBefore
        self.firstScan = firstScan
        self.onClose = onClose
    }

    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 210
    @State private var entered = false
    @State private var finished = false
    @State private var ripple: CGFloat = 0
    @State private var closing = false
    @State private var lastTap = Date.distantPast

    /// Six tiles, two by three. Old screenshots are a part of Screenshots, so they don't get their own.
    static let chipKinds = PileKind.homeOrder.filter { $0 != .expiredScreenshots }

    /// A scan this short counts as a quick rescan: a short finish, no lingering.
    static let quickScan: TimeInterval = 2.5

    var body: some View {
        ZStack {
            Color.roomyCanvas.ignoresSafeArea()
            // A soft mint light behind the ring, brighter while the scan runs.
            RadialGradient(colors: [Color.roomyMint.opacity(finished ? 0.10 : 0.16), Color.roomyMint.opacity(0)],
                           center: .center, startRadius: 0, endRadius: 300)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            GeometryReader { geo in
                let fit = Fit(height: geo.size.height, wide: verticalSizeClass == .compact, ringSize: ringSize)
                VStack(spacing: 0) {
                    topBar
                    if fit.wide {
                        // iPhone on its side: the ring on the left, the piles and progress on the right.
                        HStack(spacing: Spacing.l) {
                            ring(fit.ring)
                            VStack(spacing: Spacing.s) {
                                Spacer(minLength: 0)
                                piles
                                footer
                            }
                        }
                    } else {
                        Spacer(minLength: Spacing.s)
                        if fit.rows > 0 {
                            PhotoRiver(ids: model.scanLive.recentIds, rows: fit.rows, tile: fit.tile, moving: !finished)
                                .frame(height: CGFloat(fit.rows) * fit.tile + CGFloat(fit.rows - 1) * PhotoRiver.gap)
                                .padding(.horizontal, -Spacing.l)
                                .opacity(finished ? 0.35 : 1)
                            Spacer(minLength: fit.gap)
                        }
                        ring(fit.ring)
                        Spacer(minLength: fit.gap)
                        piles
                        Spacer(minLength: fit.gap)
                        footer
                    }
                }
                .padding(.horizontal, Spacing.l)
                .padding(.bottom, Spacing.s)
                .frame(maxWidth: fit.wide ? 760 : 560, maxHeight: .infinity)
                .frame(maxWidth: .infinity)
            }
            .opacity(entered ? 1 : 0)
            .scaleEffect(entered || reduceMotion ? 1 : 0.96)
        }
        .contentShape(Rectangle())
        .onTapGesture { if finished { close() } }
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.86)) {
                entered = true
            }
            if !model.isScanning { finish() }
        }
        .onChange(of: model.isScanning) { _, scanning in if !scanning { finish() } }
        .onChange(of: model.scanLive.pileCounts) { old, new in
            // A light tap as photos land in a pile, at most a few a second so it never buzzes.
            guard !finished, new.contains(where: { $0.value > (old[$0.key] ?? 0) }),
                  Date().timeIntervalSince(lastTap) > 0.22 else { return }
            lastTap = Date()
            Haptics.tick()
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
    }

    /// How much fits: three rows of photos and a big ring on taller screens, less on an iPhone SE, and the ring
    /// beside the piles when the phone is on its side.
    private struct Fit {
        let wide: Bool
        let rows: Int
        let tile: CGFloat
        let ring: CGFloat
        let gap: CGFloat

        init(height: CGFloat, wide: Bool, ringSize: CGFloat) {
            self.wide = wide
            if wide {
                rows = 0; tile = 0; ring = min(max(height - 90, 150), 200); gap = Spacing.s
            } else if height >= 740 {
                rows = 3; tile = 54; ring = min(ringSize, height >= 860 ? 260 : 210); gap = Spacing.m
            } else if height >= 600 {
                rows = 2; tile = 48; ring = 170; gap = Spacing.s
            } else {
                rows = 0; tile = 0; ring = 160; gap = Spacing.s
            }
        }
    }

    // MARK: - Parts

    private var topBar: some View {
        HStack {
            HStack(spacing: Spacing.s) {
                RoomyMark().frame(width: 22, height: 22)
                Text(finished ? "Scan done" : "Scanning")
                    .font(.roomyWordmark).foregroundStyle(Color.roomyInk)
                    .contentTransition(.opacity)
            }
            Spacer()
            CircleIconButton(systemImage: "chevron.down", label: finished ? "Close" : "Hide, the scan keeps going") { close() }
        }
        .padding(.top, Spacing.s)
    }

    private var live: ScanLive { model.scanLive }

    private func ring(_ diameter: CGFloat) -> some View {
        let fraction = finished ? 1 : model.scanFraction
        return ZStack {
            Circle().stroke(Color.roomySurface2, lineWidth: 12)
            Circle()
                .trim(from: 0, to: max(fraction, 0.001))
                .stroke(Color.roomyMint, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(reduceMotion ? nil : .spring(response: 0.7, dampingFraction: 0.9), value: fraction)
            if !finished {
                ScanSweep(lineWidth: 12, period: 1.4).transition(.opacity)
            }
            // One ripple out of the ring when the scan lands.
            if !reduceMotion {
                Circle()
                    .stroke(Color.roomyMint, lineWidth: 2)
                    .scaleEffect(1 + 0.45 * ripple)
                    .opacity(finished ? Double(1 - ripple) * 0.8 : 0)
                    .allowsHitTesting(false)
            }
            center
                .padding(.horizontal, 28)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(finished ? finishLine : "Scanning, \(Int((model.scanFraction * 100).rounded())) percent")
        .accessibilityValue(finished ? "" : "\(Format.bytes(live.foundBytes)) found so far")
    }

    @ViewBuilder private var center: some View {
        VStack(spacing: 4) {
            if finished {
                Image(systemName: foundSomething ? "sparkles" : "checkmark")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.roomyMint)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            } else {
                Text(stageWord)
                    .font(.caption.weight(.medium)).foregroundStyle(Color.roomyMuted)
                    .contentTransition(.opacity)
            }
            SizeText(bytes: finished ? model.reclaimable : live.foundBytes,
                     font: .system(size: 34, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.5)
            Text(finished ? finishCaption : "found so far")
                .font(.caption).foregroundStyle(finished && foundSomething && !firstScan ? Color.roomyLink : Color.roomyMuted)
                .lineLimit(2).minimumScaleFactor(0.8)
                .contentTransition(.opacity)
        }
        .multilineTextAlignment(.center)
    }

    private var piles: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Self.chipKinds, id: \.self) { kind in
                PileChip(kind: kind, count: live.pileCounts[kind] ?? 0, cover: live.pileCovers[kind], finished: finished)
            }
        }
    }

    private var footer: some View {
        VStack(spacing: Spacing.s) {
            HStack(spacing: Spacing.s) {
                ScanSteps(step: finished ? 3 : step)
                Text(stageLine)
                    .font(.footnote).foregroundStyle(Color.roomyMuted)
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
                Spacer(minLength: Spacing.s)
                let percent = finished ? 100 : Int((model.scanFraction * 100).rounded(.down))
                Text("\(percent)%")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Color.roomyInk).monospacedDigit()
                    .contentTransition(.numericText(value: Double(percent)))
            }
            .animation(.roomySnappy, value: model.scanStage)
            ScanProgressBar(fraction: finished ? 1 : model.scanFraction, height: 5)
            Button(finished ? "Back to home" : "Stop scan") {
                if finished { close() } else { stop() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(finished ? Color.roomyInk : Color.roomyMuted)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
            .accessibilityHint(finished ? "" : "Stops this scan and keeps your last results")
        }
    }

    // MARK: - Words

    private var step: Int {
        switch model.scanStage {
        case .reading: 0
        case .analysing: 1
        case .grouping: 2
        case .done: 3
        }
    }

    private var stageWord: String {
        switch model.scanStage {
        case .reading: "Reading"
        case .analysing: "Checking"
        case .grouping: "Grouping"
        case .done: "Done"
        }
    }

    /// The same steps the Live Activity names, with the count while reading.
    private var stageLine: String {
        if finished {
            return live.read == 1 ? "Checked 1 photo or video" : "Checked \(live.read.formatted()) photos and videos"
        }
        switch model.scanStage {
        case .reading:
            return live.total > 0 ? "Reading \(live.read.formatted()) of \(live.total.formatted())" : "Reading your library"
        case .analysing: return "Checking each photo on this \(Device.name)"
        case .grouping: return "Finding look-alikes"
        case .done: return "Done"
        }
    }

    private var foundSomething: Bool { firstScan ? model.reclaimable > 0 : model.reclaimable > reclaimBefore }

    private var finishCaption: String {
        if firstScan { return model.reclaimable > 0 ? "you can free up" : "your library is tidy" }
        return foundSomething ? "\(Format.bytes(model.reclaimable - reclaimBefore)) more than before" : "up to date"
    }

    private var finishLine: String {
        if firstScan {
            return model.reclaimable > 0 ? "Scan done. \(Format.bytes(model.reclaimable)) you can free up." : "Scan done. Your library is tidy."
        }
        return foundSomething ? "Scan done. Found \(Format.bytes(model.reclaimable - reclaimBefore)) more." : "Scan done. Up to date."
    }

    // MARK: - Actions

    /// The scan ended: close the ring, say what it found, then hand back. A quick rescan lingers less.
    private func finish() {
        guard !finished, !closing else { return }
        let quick = Date().timeIntervalSince(startedAt) < Self.quickScan
        withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .spring(response: 0.5, dampingFraction: 0.78)) {
            finished = true
        }
        if !reduceMotion {
            withAnimation(.easeOut(duration: 0.9)) { ripple = 1 }
        }
        if foundSomething { Haptics.success() } else { Haptics.tick() }
        let hold: Double = quick ? 0.8 : 1.6
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(hold))
            close()
        }
    }

    private func stop() {
        Haptics.tick()
        closing = true
        model.cancelScan()
        onClose(true)
    }

    private func close() {
        guard !closing else { return }
        closing = true
        onClose(false)
    }
}

// MARK: - Photo river

/// Three rows of the library's newest photos drifting past at different speeds, with a mint beam sweeping
/// across them, like the scan reading each one. Still when Reduce Motion is on or the scan is done.
private struct PhotoRiver: View {
    let ids: [String]
    let rows: Int
    let tile: CGFloat
    let moving: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let gap: CGFloat = 8
    /// Points a second for each row; the middle row runs the other way.
    private static let speeds: [Double] = [20, -30, 14]

    var body: some View {
        GeometryReader { geo in
            let lines = Self.split(ids, into: rows)
            TimelineView(.animation(minimumInterval: nil, paused: reduceMotion || !moving)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                VStack(spacing: Self.gap) {
                    ForEach(0..<rows, id: \.self) { r in
                        row(lines[r], offset: t * Self.speeds[r % Self.speeds.count], width: geo.size.width)
                    }
                }
                .overlay(alignment: .leading) {
                    if moving && !reduceMotion { beam(t: t, width: geo.size.width) }
                }
            }
        }
        .mask {
            LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                                   .init(color: .black, location: 0.88), .init(color: .clear, location: 1)],
                           startPoint: .leading, endPoint: .trailing)
        }
        .animation(.easeOut(duration: 0.4), value: ids)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// One row, repeated so it fills the width and loops without a seam.
    private func row(_ items: [String], offset: Double, width: CGFloat) -> some View {
        let n = max(items.count, 6)
        let unit = CGFloat(n) * (tile + Self.gap)
        let copies = Int((width / unit).rounded(.up)) + 2
        var x = CGFloat(offset).truncatingRemainder(dividingBy: unit)
        if x > 0 { x -= unit }
        return HStack(spacing: Self.gap) {
            ForEach(0..<(copies * n), id: \.self) { i in
                tile(items.isEmpty ? nil : items[i % n % items.count])
            }
        }
        .offset(x: x)
        .frame(width: width, alignment: .leading)
        .clipped()
    }

    private func tile(_ id: String?) -> some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.roomySurface2)
            .overlay { if let id { AssetImage(id: id).transition(.opacity) } }
            .frame(width: tile, height: tile)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    /// A soft band of mint light passing left to right, with a bright edge.
    private func beam(t: Double, width: CGFloat) -> some View {
        let period = 2.2
        let phase = t.truncatingRemainder(dividingBy: period) / period
        let band: CGFloat = 90
        return ZStack {
            LinearGradient(colors: [Color.roomyMint.opacity(0), Color.roomyMint.opacity(0.32), Color.roomyMint.opacity(0)],
                           startPoint: .leading, endPoint: .trailing)
            Rectangle().fill(Color.roomyMint.opacity(0.9)).frame(width: 2)
        }
        .frame(width: band)
        .offset(x: -band + (width + band) * CGFloat(phase))
    }

    /// Deals the photos into rows in turn, so neighbours in time sit in different rows.
    static func split(_ ids: [String], into count: Int) -> [[String]] {
        var rows = Array(repeating: [String](), count: max(count, 1))
        for (i, id) in ids.enumerated() { rows[i % rows.count].append(id) }
        return rows
    }
}

// MARK: - Pile chips

/// A pile filling up: its icon, or the newest photo that landed in it, the name and the count. It glows
/// mint and the photo drops in each time the count goes up.
private struct PileChip: View {
    let kind: PileKind
    let count: Int
    let cover: String?
    let finished: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(Color.roomySurface2)
                Image(systemName: kind.icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.roomyMuted)
                if let cover, count > 0 {
                    AssetImage(id: cover)
                        .clipShape(Circle())
                        .id(cover)
                        .transition(reduceMotion ? .opacity
                                    : .asymmetric(insertion: .scale(scale: 1.7).combined(with: .opacity), removal: .opacity))
                }
            }
            .frame(width: 30, height: 30)
            .clipShape(Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(kind.shortTitle)
                    .font(.footnote.weight(.medium)).foregroundStyle(Color.roomyInk)
                    .lineLimit(1).minimumScaleFactor(0.75)
                Text(countText)
                    .font(.caption).monospacedDigit()
                    .foregroundStyle(count > 0 ? Color.roomyLink : Color.roomyMuted)
                    .contentTransition(.numericText(value: Double(count)))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(lit ? Color.roomyMint : Color.roomyLine, lineWidth: lit ? 1.5 : Spacing.hairline))
        .scaleEffect(lit && !reduceMotion ? 1.035 : 1)
        .animation(.roomySpring, value: cover)
        .animation(.roomySnappy, value: count)
        .onChange(of: count) { old, new in
            guard new > old else { return }
            withAnimation(.roomySnappy) { lit = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(380))
                withAnimation(.roomySpring) { lit = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.title), \(countText)")
    }

    private var countText: String {
        if count > 0 { return count.formatted() }
        return finished ? "All clear" : "Looking"
    }
}
