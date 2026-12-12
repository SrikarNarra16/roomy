import SwiftUI
import RoomyCore

enum Route: Hashable {
    case groups
    case pile(PileKind)
    case deck(DeckSource)
    case months
    case wrapped
    case privatePhotos
    case tidy
}

/// Names, icons and nouns for each pile, shared by the home screen and the review screens.
extension PileKind {
    var title: String {
        switch self {
        case .similar: "Look-alikes"
        case .blurry: "Blurry and dark"
        case .screenshots: "Screenshots"
        case .expiredScreenshots: "Expired screenshots"
        case .largeVideos: "Big videos"
        case .livePhotos: "Live Photos"
        case .forwards: "Forwards"
        }
    }

    /// The order of the piles on the home screen: forwards sit with the other quick wins near the top.
    static let homeOrder: [PileKind] = [.similar, .blurry, .forwards, .screenshots, .expiredScreenshots, .largeVideos, .livePhotos]

    /// A one-line name for the home tiles, so they all line up.
    var shortTitle: String {
        self == .expiredScreenshots ? "Old screenshots" : title
    }

    /// One outlined SF Symbol family, so every tile reads the same.
    var icon: String {
        switch self {
        case .similar: "square.on.square"
        case .blurry: "camera.aperture"
        case .screenshots: "iphone"
        case .expiredScreenshots: "clock.badge.xmark"
        case .largeVideos: "video"
        case .livePhotos: "livephoto"
        case .forwards: "bubble.left.and.text.bubble.right"
        }
    }

    func noun(_ count: Int) -> String {
        switch self {
        case .similar: count == 1 ? "extra" : "extras"
        case .largeVideos: count == 1 ? "video" : "videos"
        case .screenshots, .expiredScreenshots: count == 1 ? "screenshot" : "screenshots"
        default: count == 1 ? "photo" : "photos"
        }
    }

    /// Videos and Live Photos shrink rather than go.
    var shrinks: Bool { self == .largeVideos || self == .livePhotos }
}

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The pushed screens on iPhone, and in narrow iPad windows (Slide Over, a third of Split View).
    @State private var path: [Route] = []
    /// The screens in the right-hand column when the window is wide enough for a sidebar.
    @State private var detailPath: [Route] = []
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var showRange = false
    @State private var showStorage = false
    @State private var appeared = false
    @State private var scrollY: CGFloat = 0
    /// True from a tap on Scan (or a pull to refresh) until that scan ends, for the haptic when it lands.
    @State private var waitingOnScan = false
    /// Room Roomy could free when the person asked for a scan, to say what the scan found.
    @State private var reclaimBeforeScan: Int64 = 0
    /// A short note under the header when a scan the person asked for ends: "Up to date" or what it found.
    @State private var scanNote: String?
    @Namespace private var zoom
    /// The deck the memories card opened, so only that one zooms out of the card.
    @State private var zoomedDeck: DeckSource?
    /// The full-screen scan, while it's open.
    @State private var theater: TheaterShow?

    private struct TheaterShow: Identifiable {
        let id = UUID()
        let startedAt = Date()
        let reclaimBefore: Int64
        let firstScan: Bool
    }

    private var collapsed: Bool { scrollY < -36 }
    /// Content has moved up under the clock and battery, so they need the frosted band behind them.
    private var underStatusBar: Bool { scrollY < -2 }
    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        Group {
            if wide { split } else { stack }
        }
        .overlay {
            if let show = theater {
                ScanTheater(startedAt: show.startedAt, reclaimBefore: show.reclaimBefore,
                            firstScan: show.firstScan) { stopped in closeTheater(stopped: stopped) }
                    .id(show.id)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 1.05)))
                    .zIndex(10)
            }
        }
        .onChange(of: sizeClass) { _, newValue in
            // Keep the open screen when the window is resized across the compact and regular widths.
            if newValue == .regular, !path.isEmpty { detailPath = path; path = [] }
            if newValue != .regular, !detailPath.isEmpty { path = detailPath; detailPath = [] }
        }
        .onChange(of: LinkRouter.shared.pending, initial: true) { _, link in open(link) }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .sheet(isPresented: $showRange) { ScanRangeSheet(current: model.scanRange) }
        .sheet(isPresented: $showStorage) { StorageSheet { show($0) } }
        .focusedSceneValue(\.homeActions, HomeActions(
            scan: scanNow,
            settings: { showSettings = true },
            storage: { if model.storage.total > 0 { showStorage = true } },
            open: { route in showSettings = false; showStorage = false; show(route) }))
        .task { model.scan() }
    }

    /// iPhone: one stack, with zoom transitions from the tiles.
    private var stack: some View {
        NavigationStack(path: $path) {
            home.navigationDestination(for: Route.self) { destination($0) }
        }
    }

    /// iPad and other wide windows: the home screen stays in a sidebar and each pile opens beside it.
    private var split: some View {
        NavigationSplitView(columnVisibility: $columns) {
            home
                .navigationSplitViewColumnWidth(min: 340, ideal: 400, max: 460)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            NavigationStack(path: $detailPath) {
                DetailPlaceholder()
                    .navigationDestination(for: Route.self) { destination($0) }
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private var home: some View {
        ZStack(alignment: .top) {
            scroll
            CompactTitleBar(backed: underStatusBar, visible: collapsed, scanDone: scanNote != nil,
                            onScan: scanNow) { showSettings = true }
            if let scanNote {
                ScanNote(text: scanNote)
                    .padding(.top, 52)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
        .onChange(of: model.isScanning) { was, now in
            // A scan the person asked for: a light tap when it lands, a richer one if it found room.
            guard was, !now, waitingOnScan else { return }
            // The full-screen scan is still showing and gives its own finish and haptic.
            guard theater == nil else { waitingOnScan = false; return }
            waitingOnScan = false
            let found = model.reclaimable - reclaimBeforeScan
            showScanNote(found > 0 ? "Found \(Format.bytes(found)) more" : "Up to date")
            // When results stream in, the summary already gives this tap; don't double it.
            guard !model.showsPartialResults else { return }
            if found > 0 { Haptics.success() } else { Haptics.tick() }
        }
    }

    /// Shows the note for a moment, then lets it slide away.
    private func showScanNote(_ text: String) {
        withAnimation(.roomySpring) { scanNote = text }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.8))
            guard scanNote == text else { return }
            withAnimation(.easeOut(duration: 0.3)) { scanNote = nil }
        }
    }

    /// Scans again now and shows it full screen, from the Scan button, Command-R, a widget or Siri.
    private func scanNow() { startScan(fullScreen: true) }

    /// Scans again now. A pull to refresh keeps the scan in place on the home screen; everything else opens the
    /// full-screen scan. If a scan is already running, the Scan button opens that one instead of starting another.
    private func startScan(fullScreen: Bool) {
        if model.isScanning {
            if fullScreen, theater == nil {
                Haptics.tick()
                waitingOnScan = true
                openTheater(reclaimBefore: model.showsPartialResults ? 0 : model.reclaimable)
            }
            return
        }
        Haptics.tick()
        withAnimation(.easeOut(duration: 0.2)) { scanNote = nil }
        reclaimBeforeScan = model.reclaimable
        waitingOnScan = true
        model.scan(force: true)
        // No scan started (no photo access): nothing to show.
        if fullScreen, model.isScanning { openTheater(reclaimBefore: reclaimBeforeScan) }
    }

    private func openTheater(reclaimBefore: Int64) {
        let show = TheaterShow(reclaimBefore: reclaimBefore, firstScan: model.showsPartialResults)
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.45, dampingFraction: 0.88)) {
            theater = show
        }
    }

    /// The full-screen scan closed: when it finished it has already said what it found, so the home screen
    /// stays quiet. When it was only hidden, the note under the header still comes when the scan ends.
    private func closeTheater(stopped: Bool) {
        if stopped || !model.isScanning { waitingOnScan = false }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.9)) {
            theater = nil
        }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .groups: GroupReviewView().zoomDestination(PileKind.similar, in: zoom, enabled: !wide)
        case .pile(let kind): PileReviewView(kind: kind).zoomDestination(kind, in: zoom, enabled: !wide)
        case .deck(let source):
            // Zooms out of the memories card when that's where it was opened from.
            DeckView(source: source).zoomDestination("memories", in: zoom, enabled: !wide && source == zoomedDeck)
        case .months: MonthPickerView { push(.deck($0)) }
        case .wrapped: WrappedView()
        case .privatePhotos: PrivatePhotosView()
        case .tidy: TidyView()
        }
    }

    /// Opens a screen from the home list. On a wide window it replaces whatever is in the right-hand column.
    private func show(_ route: Route) {
        if wide { detailPath = [route] } else { path.append(route) }
    }

    /// Opens a screen on top of the current one, like a month from Time Machine.
    private func push(_ route: Route) {
        if wide { detailPath.append(route) } else { path.append(route) }
    }

    private var scroll: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.m) {
                    HomeHeader(scanDone: scanNote != nil, onScan: scanNow) { showSettings = true }
                        .reportsScrollOffset(in: "home")
                        .opacity(collapsed ? 0 : 1)
                        .animation(.roomySnappy, value: collapsed)
                        .staggered(0, visible: $appeared)
                    if model.access == .limited { LimitedAccessCard().staggered(1, visible: $appeared) }
                    HeroSummary(scanned: scannedLine) { showStorage = true }
                        .staggered(1, visible: $appeared)

                    if let memory = model.homeMemory {
                        MemoriesCard(memory: memory) {
                            zoomedDeck = memory.source
                            show(.deck(memory.source))
                        }
                        .zoomSource("memories", in: zoom)
                        .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
                        .staggered(2, visible: $appeared)
                    }

                    if model.showsTidy {
                        Card(padding: 0) {
                            RowLink(systemImage: "sparkles", title: "Sunday tidy", subtitle: tidySubtitle) { show(.tidy) }
                        }
                        .transition(.opacity)
                        .staggered(3, visible: $appeared)
                    }

                    SectionHeader(title: "Clean up", actionTitle: model.scanRange.title()) { showRange = true }
                        .accessibilityHint("Choose which photos Roomy scans, by date")
                        .staggered(3, visible: $appeared)
                    piles.staggered(4, visible: $appeared)
                    LastScanLine().staggered(4, visible: $appeared)
                    if !model.privateIds.isEmpty {
                        Card(padding: 0) {
                            RowLink(systemImage: "lock.shield", title: "Private photos",
                                    subtitle: privateSubtitle) { show(.privatePhotos) }
                        }
                        .transition(.opacity)
                        .staggered(4, visible: $appeared)
                    }

                    SectionHeader(title: "Look back").staggered(5, visible: $appeared)
                    Card(padding: 0) {
                        VStack(spacing: 0) {
                            if model.homeMemory == nil {
                                RowLink(systemImage: "calendar", title: "On this day",
                                        subtitle: model.scanRange.reachesPastYears()
                                            ? "No photos from today in past years"
                                            : "Scan all time to find memories from past years") { show(.months) }
                                RowDivider()
                            }
                            RowLink(systemImage: "clock.arrow.circlepath", title: "Time Machine",
                                    subtitle: "Swipe through any month or year") { show(.months) }
                            RowDivider()
                            RowLink(systemImage: "sparkle", title: "Your \(String(year)) in photos",
                                    subtitle: "A short recap you can share") { show(.wrapped) }
                            RowDivider()
                            RowLink(systemImage: "person.crop.square", title: "Selfies",
                                    subtitle: selfieSubtitle) { show(.deck(.selfies)) }
                        }
                    }
                    .staggered(6, visible: $appeared)

                    if !model.isPro {
                        Card(padding: 0) {
                            RowLink(systemImage: "plus.circle", title: "Roomy Pro",
                                    subtitle: proSubtitle,
                                    trailing: model.store.freeTrialLength == nil ? "See plans" : "Try free") { showPaywall = true }
                        }
                        .staggered(7, visible: $appeared)
                    }

                    PrivacyFooter().staggered(8, visible: $appeared)
                }
                .padding(.horizontal, Spacing.m)
                .padding(.bottom, Spacing.xl)
                .animation(.roomyEntrance, value: model.homeMemory?.source)
            }
            .scrollIndicators(.hidden)
            .coordinateSpace(.named("home"))
            .onPreferenceChange(ScrollOffsetKey.self) { value in
                // iOS 18 and later read the offset straight from the scroll view below; this is the iOS 17 path.
                if #unavailable(iOS 18.0) { scrollY = value }
            }
            .readsScrollOffset { scrollY = $0 }
            .refreshable { startScan(fullScreen: false) }
    }

    private var year: Int { Calendar.current.component(.year, from: Date()) }

    /// What this week left behind, for the Sunday tidy row.
    private var tidySubtitle: String {
        let ids = model.tidyPicks.all
        return "\(ids.count) from this week · \(Format.bytes(model.bytes(of: ids)))"
    }

    /// How many photos of ID documents and cards the scan found, and what Roomy can do with them.
    private var privateSubtitle: String {
        let n = model.privateIds.count
        return "\(n) \(n == 1 ? "photo" : "photos") of IDs or cards you could hide"
    }

    /// What's left of the free 1 GB, then what Pro adds. Mentions the free trial only when the App Store offers
    /// one to this person.
    private var proSubtitle: String {
        let left = model.freeCleaningLeft ?? 0
        let allowance = FreeAllowance.line(left: left) + "."
        if let trial = model.store.freeTrialLength { return "\(allowance) Pro is free for \(trial), then yearly." }
        return "\(allowance) Pro clears the rest, with no limit."
    }

    /// How much of the library the last scan covered, for the line under the big number.
    private var scannedLine: String {
        let n = model.result.orderedIds.count
        let items = n == 1 ? "1 photo or video" : "\(n.formatted()) photos and videos"
        return model.scanRange.isAllTime ? items : "\(items) from \(model.scanRange.phrase())"
    }

    private var selfieSubtitle: String {
        let n = model.result.selfieIds.count
        return n == 0 ? "Swipe through your selfies" : "Swipe through \(n) \(n == 1 ? "selfie" : "selfies")"
    }

    /// Opens the screen a widget, Siri or a Shortcut asked for.
    private func open(_ link: RoomyLink?) {
        guard let link else { return }
        LinkRouter.shared.pending = nil
        showSettings = false
        showPaywall = false
        let target: [Route]
        switch link {
        case .home, .scan: target = []
        case .tidy: target = [.tidy]
        case .onThisDay: target = [.deck(.onThisDay)]
        case .selfies: target = [.deck(.selfies)]
        case .pile(let slug):
            if let kind = PileKind(slug: slug) { target = [kind == .similar ? .groups : .pile(kind)] } else { target = [] }
        }
        if wide { detailPath = target } else { path = target }
        if link == .scan { scanNow() }
    }

    /// The piles as one grouped list, each with a photo from the pile so you can see what's inside.
    private var piles: some View {
        Card(padding: 0) {
            VStack(spacing: 0) {
                ForEach(Array(PileKind.homeOrder.enumerated()), id: \.element) { index, kind in
                    if index > 0 { RowDivider(inset: Spacing.m + PileRow.thumb + RowLink.gap) }
                    PileRow(kind: kind, count: count(kind), bytes: model.pile(kind)?.reclaimableBytes ?? 0,
                            coverId: model.pile(kind)?.itemIds.first, loading: loading(kind)) {
                        show(kind == .similar ? .groups : .pile(kind))
                    }
                    .zoomSource(kind, in: zoom)
                }
            }
        }
    }

    private func count(_ kind: PileKind) -> Int {
        kind == .similar
            ? model.result.groups.reduce(0) { $0 + $1.deleteIds.count }
            : (model.pile(kind)?.itemIds.count ?? 0)
    }

    private func loading(_ kind: PileKind) -> Bool {
        guard model.isScanning else { return false }
        switch kind {
        case .similar: return model.scanStage != .done
        case .blurry, .expiredScreenshots, .forwards: return true
        default: return model.pile(kind) == nil
        }
    }
}

// MARK: - Header

private struct HomeHeader: View {
    let scanDone: Bool
    let onScan: () -> Void
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: Spacing.xs) {
            RoomyWordmark()
            Spacer()
            ScanButton(done: scanDone, action: onScan)
            CircleIconButton(systemImage: "gearshape", label: "Settings", action: onSettings)
        }
        .padding(.top, Spacing.xs)
    }
}

/// Scans the library again. It sinks when pressed, the arrow turns for as long as the scan runs,
/// and a mint check shows for a moment when it ends, even when nothing new turned up.
/// With Reduce Motion the arrow dims instead of turning.
private struct ScanButton: View {
    var size: CGFloat = 36
    let done: Bool
    let action: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                if done && !model.isScanning {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.roomyLink)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                } else if model.isScanning && !reduceMotion {
                    // Driven by the clock rather than a repeating animation, so it stops cleanly.
                    TimelineView(.animation) { context in
                        let turn = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 0.9) / 0.9
                        arrow.rotationEffect(.degrees(turn * 360))
                    }
                    .transition(.opacity)
                } else {
                    arrow
                        .opacity(model.isScanning ? 0.4 : 1)
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            .font(.system(size: size * 0.42, weight: .semibold))
            .frame(width: size, height: size)
            .background(done && !model.isScanning ? Color.roomyAccentSoft : Color.roomySurface2, in: Circle())
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 0.88))
        // Not .disabled: that would grey the turning arrow. A tap while scanning does nothing.
        .allowsHitTesting(!model.isScanning)
        .animation(.roomySpring, value: done)
        .animation(.roomySnappy, value: model.isScanning)
        .accessibilityLabel(model.isScanning ? "Scanning" : (done ? "Up to date" : "Scan again"))
        .accessibilityHint(model.isScanning ? "" : "Looks through your photos for new room to free")
    }

    private var arrow: some View {
        Image(systemName: "arrow.clockwise").foregroundStyle(Color.roomyInk)
    }
}

/// A small pill under the header when a scan the person asked for ends.
private struct ScanNote: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.roomyMint)
            Text(text).foregroundStyle(Color.roomyInk)
        }
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 34)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
            .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
            .accessibilityAddTraits(.updatesFrequently)
            .onAppear { UIAccessibility.post(notification: .announcement, argument: text) }
    }
}

/// When the library was last scanned, under the piles. Updates itself every half minute.
private struct LastScanLine: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            Text(text(now: context.date))
                .font(.footnote)
                .foregroundStyle(Color.roomyMuted)
                .contentTransition(.opacity)
                .animation(.roomySnappy, value: model.isScanning)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Spacing.xs)
        }
    }

    private func text(now: Date) -> String {
        if model.isScanning { return "Scanning now. Pull down any time to scan again." }
        guard let last = model.lastScan else { return "Pull down to scan again" }
        if now.timeIntervalSince(last) < 60 { return "Scanned just now" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Scanned \(formatter.localizedString(for: last, relativeTo: now))"
    }
}

/// The bar at the top of the home screen once it scrolls.
/// - `backed`: as soon as anything moves up under the clock, a frosted backing with a hairline fades in
///   behind the status bar and the header, so the time and battery never sit on top of content.
/// - `visible`: once the big header has gone, the name and the two buttons fade in on that backing.
private struct CompactTitleBar: View {
    let backed: Bool
    let visible: Bool
    let scanDone: Bool
    let onScan: () -> Void
    let onSettings: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Text("Roomy").font(.system(.headline, design: .serif)).foregroundStyle(Color.roomyInk)
            HStack(spacing: 0) {
                Spacer()
                ScanButton(size: 30, done: scanDone, action: onScan)
                CircleIconButton(systemImage: "gearshape", label: "Settings", size: 30, action: onSettings)
            }
        }
        .padding(.horizontal, Spacing.s)
        .frame(height: 52)
        .opacity(visible ? 1 : 0)
        .offset(y: visible || reduceMotion ? 0 : 6)
        .allowsHitTesting(visible)
        .accessibilityHidden(!visible)
        .frame(maxWidth: .infinity)
        .background(alignment: .top) {
            Rectangle()
                .fill(.bar)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.roomyLine).frame(height: Spacing.hairline) }
                .ignoresSafeArea(edges: .top)
                .opacity(backed ? 1 : 0)
                .allowsHitTesting(false)
        }
        .animation(.easeOut(duration: 0.2), value: backed)
        .animation(.roomySnappy, value: visible)
    }
}

// MARK: - Summary

/// The top of the home screen: one big number set straight on the page, the storage ring beside it,
/// and a single line about the device underneath. No card, so the number is the first thing you see.
private struct HeroSummary: View {
    /// "1,204 photos and videos from the last 3 months".
    let scanned: String
    /// Opens the storage view, from the ring or the storage line.
    let onStorage: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 52
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 76
    @State private var ringReady = false

    private enum Mode { case scanning, room, tidy, empty }

    private var mode: Mode {
        if model.reclaimable > 0 { return .room }
        if model.isScanning { return .scanning }
        return model.result.orderedIds.isEmpty ? .empty : .tidy
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.m))
                : AnyLayout(HStackLayout(alignment: .center, spacing: Spacing.m))
            layout {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(kicker).font(.subheadline).foregroundStyle(Color.roomyMuted)
                    headline
                    if let detail {
                        Text(detail).font(.subheadline).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                            .contentTransition(.opacity)
                    }
                }
                Spacer(minLength: 0)
                Button(action: onStorage) { ring }
                    .buttonStyle(PressableStyle(scale: 0.92))
                    .disabled(model.storage.total == 0)
            }

            if model.isScanning {
                progress.transition(.opacity)
            } else if model.storage.total > 0 {
                Button(action: onStorage) { storageLine }
                    .buttonStyle(PressableStyle())
                    .transition(.opacity)
            }
        }
        .padding(.horizontal, Spacing.xs)
        .padding(.top, Spacing.m)
        .padding(.bottom, Spacing.s)
        .accessibilityElement(children: .combine)
        .accessibilityAction(named: "Storage details", onStorage)
        .animation(.roomyEntrance, value: model.isScanning)
        .animation(.roomyEntrance, value: mode)
        // Light taps as a scan the person is waiting on moves to its next step, and when it finishes.
        .onChange(of: model.scanStage) { _, stage in
            guard model.isScanning, model.showsPartialResults, stage == .analysing || stage == .grouping else { return }
            Haptics.tick()
        }
        .onChange(of: model.isScanning) { was, now in
            guard was, !now, model.showsPartialResults else { return }
            if model.reclaimable > 0 { Haptics.success() } else { Haptics.tick() }
        }
    }

    /// How soon the device has to fill up before the home screen mentions it. Later than this, it's only in
    /// the storage view.
    static let forecastHorizon = 180

    private var ring: some View {
        ZStack {
            StorageRing(free: ringReady ? freeFraction : 0, reclaimable: ringReady ? reclaimFraction : 0)
            if model.isScanning {
                ScanSweep().transition(.opacity)
            }
            VStack(spacing: 0) {
                // What's free, not what's used, so the number grows as they clean.
                let percent = ringReady ? Int((freeFraction * 100).rounded()) : 0
                Text("\(percent)%")
                    .font(.footnote.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Color.roomyLink)
                    .contentTransition(.numericText(value: Double(percent)))
                    .animation(.roomySpring, value: percent)
                Text("free").font(.caption2).foregroundStyle(Color.roomyMuted)
            }
        }
        .frame(width: ringSize, height: ringSize)
        .onAppear {
            guard !ringReady else { return }
            withAnimation(.spring(response: 1.0, dampingFraction: 0.9).delay(0.2)) { ringReady = true }
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            ScanProgressBar(fraction: model.scanFraction)
            HStack(spacing: Spacing.s) {
                ScanSteps(step: step)
                Text(stageText)
                    .font(.footnote).foregroundStyle(Color.roomyMuted)
                    .contentTransition(.opacity)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                Spacer(minLength: Spacing.s)
                let percent = Int((model.scanFraction * 100).rounded(.down))
                Text("\(percent)%")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Color.roomyInk)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(percent)))
            }
            .animation(.roomySnappy, value: model.scanStage)
            .animation(.roomySnappy, value: Int(model.scanFraction * 100))
        }
    }

    /// The device's free space under a hairline, and when it fills up at the photo pace of late, if that's
    /// within six months. The room Roomy has made in all lives in Settings and the storage view.
    private var storageLine: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.s) {
                Text("\(Device.name) storage").foregroundStyle(Color.roomyMuted)
                Spacer()
                Text("\(Format.bytes(model.storage.available)) free of \(Format.bytes(model.storage.total))")
                    .foregroundStyle(Color.roomyInk).monospacedDigit()
                    .contentTransition(.numericText(value: Double(model.storage.available)))
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.roomyTertiary)
                    .accessibilityHidden(true)
            }
            if let forecast = model.spaceForecast, forecast.kind == .fullIn, forecast.days <= Self.forecastHorizon {
                Label("Full in \(SpaceForecast.phrase(days: forecast.days)) at your photo pace", systemImage: "hourglass")
                    .foregroundStyle(forecast.days <= 30 ? Color.roomyDanger : Color.roomyMuted)
                    .transition(.opacity)
            }
        }
        .font(.footnote)
        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
        .minimumScaleFactor(0.8)
        .padding(.top, Spacing.s)
        .overlay(alignment: .top) { Rectangle().fill(Color.roomyLine).frame(height: Spacing.hairline) }
        .contentShape(Rectangle())
        .animation(.roomySpring, value: model.storage.available)
    }

    /// Which of the three steps the scan is on, for the step dots.
    private var step: Int {
        switch model.scanStage {
        case .reading: 0
        case .analysing: 1
        case .grouping: 2
        case .done: 3
        }
    }

    @ViewBuilder private var headline: some View {
        switch mode {
        case .room:
            SizeText(bytes: model.reclaimable, font: .system(size: numberSize, weight: .semibold).monospacedDigit(),
                     tracking: -1.2)
                .foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.5)
        case .scanning:
            Text("Scanning").font(.system(size: numberSize, weight: .semibold)).tracking(-1.2)
                .foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.5)
        case .tidy:
            Text("All tidy").font(.system(size: numberSize, weight: .semibold)).tracking(-1.2)
                .foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.5)
        case .empty:
            Text("No photos yet").font(.roomyEditorialTitle).foregroundStyle(Color.roomyInk)
        }
    }

    private var kicker: String {
        switch mode {
        case .room: "You can free up"
        case .scanning: "Looking for room"
        case .tidy: "Your library is"
        case .empty: model.scanRange.isAllTime ? "Your library" : "In \(model.scanRange.phrase())"
        }
    }

    private var detail: String? {
        switch mode {
        case .room: model.isScanning ? "Found so far, still looking" : "Across \(scanned)"
        case .scanning: nil
        case .tidy: "Nothing to clear in \(scanned)"
        case .empty:
            if model.access == .limited { "Allow access to more photos to start" }
            else if !model.scanRange.isAllTime { "Try a longer range under Clean up" }
            else { "Roomy finds room as your library grows" }
        }
    }

    private var freeFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(max(Double(model.storage.available) / Double(model.storage.total), 0), 1)
    }

    private var reclaimFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(Double(model.reclaimable) / Double(model.storage.total), 1 - freeFraction)
    }

    private var stageText: String {
        switch model.scanStage {
        case .reading: "Reading your library"
        case .analysing: "Checking photos on your \(Device.name)"
        case .grouping: "Finding look-alikes"
        case .done: "Done"
        }
    }
}

// MARK: - On this day

/// A memory from past years, shown as the photo itself with a few words set over it. It sits under the
/// storage summary, like the website's mockup, and opens the swipe deck for those photos.
private struct MemoriesCard: View {
    let memory: HomeMemory
    let action: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .bottomLeading) {
                Color.roomySurface2
                    .aspectRatio(aspect, contentMode: .fit)
                    .overlay { if let id = cover { AssetImage(id: id).id(id).transition(.opacity) } }
                    .clipped()
                // A soft shade at the bottom so the words read on any photo, light or dark.
                LinearGradient(stops: [.init(color: .black.opacity(0), location: 0.35),
                                       .init(color: .black.opacity(0.62), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 2) {
                    Text(memory.kicker).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                        .contentTransition(.opacity)
                    Text(memory.title).font(.roomyEditorialTitle).foregroundStyle(.white)
                        .contentTransition(.numericText(value: Double(memory.ids.count)))
                    Text("Swipe left to clear, right to keep")
                        .font(.footnote).foregroundStyle(.white.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Spacing.m)
            }
            .clipShape(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .animation(.roomySpring, value: memory.ids.count)
            .animation(.easeOut(duration: 0.35), value: cover)
        }
        .buttonStyle(PressableStyle(scale: 0.985))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(memory.kicker), \(memory.title)")
        .accessibilityHint("Swipe through these photos. Left to clear, right to keep.")
        .accessibilityAddTraits(.isButton)
    }

    /// Wide on a phone, shorter on a roomy iPad column so it doesn't push the piles off screen.
    private var aspect: CGFloat {
        if typeSize.isAccessibilitySize { return 1 }
        return sizeClass == .regular ? 2.2 : 16.0 / 10.0
    }

    /// The newest photo that isn't a screenshot, since a face or a place reads better than a receipt.
    /// A screenshot only if there's nothing else.
    private var cover: String? {
        memory.ids.last { model.result.items[$0]?.isScreenshot == false } ?? memory.ids.last
    }
}

// MARK: - Piles

/// One cleaning pile as a row: a photo from the pile, its name and count, and how much room it makes.
private struct PileRow: View {
    let kind: PileKind
    let count: Int
    let bytes: Int64
    let coverId: String?
    let loading: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    static let thumb: CGFloat = 44

    var body: some View {
        Button(action: action) {
            HStack(spacing: RowLink.gap) {
                cover
                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.title).font(.body).foregroundStyle(isEmpty ? Color.roomyMuted : Color.roomyInk)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    status
                }
                Spacer(minLength: Spacing.s)
                if loading && count == 0 {
                    ProgressView().controlSize(.small)
                } else if count > 0 {
                    Text(Format.bytes(bytes))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(Color.roomyInk)
                        .contentTransition(.numericText(value: Double(bytes)))
                        .lineLimit(1)
                        .fixedSize()
                }
                if !isEmpty {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.roomyTertiary)
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, Spacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(scale: 1))
        .disabled(isEmpty)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var isEmpty: Bool { count == 0 && !loading }

    @ViewBuilder private var cover: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Spacing.cornerSmall, style: .continuous).fill(Color.roomySurface2)
            if let coverId, count > 0 {
                AssetImage(id: coverId)
                    .clipShape(RoundedRectangle(cornerRadius: Spacing.cornerSmall, style: .continuous))
                    .transition(.opacity)
            } else {
                Image(systemName: kind.icon)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(isEmpty ? Color.roomyTertiary : Color.roomyMuted)
            }
        }
        .frame(width: Self.thumb, height: Self.thumb)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var status: some View {
        if isEmpty {
            AllClearLabel()
        } else if count == 0 {
            Text("Checking…").font(.footnote).foregroundStyle(Color.roomyMuted)
        } else {
            Text("\(count.formatted()) \(kind.noun(count))\(kind.shrinks ? " to shrink" : "")")
                .font(.footnote).foregroundStyle(Color.roomyMuted)
                .lineLimit(typeSize.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.85)
                .contentTransition(.numericText(value: Double(count)))
        }
    }

    private var accessibilityText: String {
        if isEmpty { return "\(kind.title), all clear" }
        if count == 0 { return "\(kind.title), checking" }
        let size = kind.shrinks ? "saves \(Format.bytes(bytes))" : Format.bytes(bytes)
        return "\(kind.title), \(count) \(kind.noun(count)), \(size)"
    }
}

// MARK: - Small pieces

private struct LimitedAccessCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    var body: some View {
        Card {
            HStack(alignment: .top, spacing: RowLink.gap) {
                IconTile(systemImage: "photo.badge.exclamationmark")
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Roomy can see some of your photos").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    Text("Allow full access in Settings to clean your whole library.")
                        .font(.subheadline).foregroundStyle(Color.roomyMuted)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Spacing.l) { buttons }
                        VStack(alignment: .leading, spacing: Spacing.s) { buttons }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.roomyLink)
                    .padding(.top, Spacing.xs)
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("Choose photos") { model.chooseMorePhotos() }
        Button("Allow full access") {
            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
    }
}

/// The right-hand column on iPad before anything is picked.
private struct DetailPlaceholder: View {
    var body: some View {
        VStack(spacing: Spacing.m) {
            RoomyMark(color: .roomyTertiary).frame(width: 44, height: 44)
            Text("Pick a pile to start").font(.roomyEditorialTitle).foregroundStyle(Color.roomyInk)
            Text("Look-alikes, blurry shots, screenshots and big videos open here.")
                .font(.subheadline).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
        }
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct PrivacyFooter: View {
    var body: some View {
        Label("Everything stays on your \(Device.name)", systemImage: "lock")
            .font(.footnote)
            .foregroundStyle(Color.roomyMuted)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.m)
    }
}
