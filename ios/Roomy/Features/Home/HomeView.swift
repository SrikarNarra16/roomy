import SwiftUI
import RoomyCore

enum Route: Hashable {
    case groups
    case pile(PileKind)
    case deck(DeckSource)
    case months
    case wrapped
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
        }
    }

    /// A one-line name for the home tiles, so all six line up.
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
    /// The pushed screens on iPhone, and in narrow iPad windows (Slide Over, a third of Split View).
    @State private var path: [Route] = []
    /// The screens in the right-hand column when the window is wide enough for a sidebar.
    @State private var detailPath: [Route] = []
    @State private var columns: NavigationSplitViewVisibility = .all
    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var showRange = false
    @State private var appeared = false
    @State private var scrollY: CGFloat = 0
    @Namespace private var zoom

    private var collapsed: Bool { scrollY < -36 }
    private var wide: Bool { sizeClass == .regular }

    var body: some View {
        Group {
            if wide { split } else { stack }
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
            StatusBarBlur()
            CompactTitleBar(visible: collapsed) { showSettings = true }
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
    }

    @ViewBuilder private func destination(_ route: Route) -> some View {
        switch route {
        case .groups: GroupReviewView().zoomDestination(PileKind.similar, in: zoom, enabled: !wide)
        case .pile(let kind): PileReviewView(kind: kind).zoomDestination(kind, in: zoom, enabled: !wide)
        case .deck(.onThisDay): DeckView(source: .onThisDay).zoomDestination("memories", in: zoom, enabled: !wide)
        case .deck(let source): DeckView(source: source)
        case .months: MonthPickerView { push(.deck($0)) }
        case .wrapped: WrappedView()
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
                VStack(spacing: Spacing.m) {
                    HomeHeader(streak: model.currentStreak) { showSettings = true }
                        .reportsScrollOffset(in: "home")
                        .opacity(collapsed ? 0 : 1)
                        .animation(.roomySnappy, value: collapsed)
                        .staggered(0, visible: $appeared)
                    if model.access == .limited { LimitedAccessCard().staggered(1, visible: $appeared) }
                    HeroCard().staggered(1, visible: $appeared)
                    Card(padding: 0) {
                        RowLink(systemImage: "calendar", title: model.scanRange.title(),
                                subtitle: rangeSubtitle, trailing: "Change") { showRange = true }
                    }
                    .accessibilityHint("Choose which photos Roomy scans, by date")
                    .staggered(1, visible: $appeared)
                    MemoriesCard(ids: model.onThisDayIds,
                                 hint: model.scanRange.reachesPastYears() ? nil : "Scan all time to find memories from past years") {
                        show(model.onThisDayCount > 0 ? .deck(.onThisDay) : .months)
                    }
                    .zoomSource("memories", in: zoom)
                    .staggered(2, visible: $appeared)

                    SectionHeader(title: "Clean up").staggered(3, visible: $appeared)
                    pilesGrid

                    SectionHeader(title: "Look back").staggered(10, visible: $appeared)
                    Card(padding: 0) {
                        VStack(spacing: 0) {
                            RowLink(systemImage: "clock.arrow.circlepath", title: "Time Machine",
                                    subtitle: "Swipe through any month or year") { show(.months) }
                            RowDivider()
                            RowLink(systemImage: "gift", title: "Your \(String(year)) in photos",
                                    subtitle: "Your year, wrapped") { show(.wrapped) }
                            RowDivider()
                            RowLink(systemImage: "person.crop.square", title: "Selfies",
                                    subtitle: selfieSubtitle) { show(.deck(.selfies)) }
                        }
                    }
                    .staggered(11, visible: $appeared)

                    if !model.isPro {
                        Card(padding: 0) {
                            RowLink(systemImage: "sparkles", title: "Roomy Pro",
                                    subtitle: "\(model.remaining(.smartGroup)) of \(Quota.freeSmartGroupsPerDay) free smart picks left today",
                                    trailing: "See plans") { showPaywall = true }
                        }
                        .staggered(12, visible: $appeared)
                    }

                    PrivacyFooter().staggered(13, visible: $appeared)
                }
                .padding(.horizontal, Spacing.m)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .coordinateSpace(.named("home"))
            .onPreferenceChange(ScrollOffsetKey.self) { scrollY = $0 }
            .refreshable { model.scan(force: true) }
    }

    private var year: Int { Calendar.current.component(.year, from: Date()) }

    private var rangeSubtitle: String {
        let n = model.result.orderedIds.count
        if model.isScanning && model.showsPartialResults { return "Photos to scan, by date taken" }
        return n == 1 ? "1 photo or video scanned" : "\(n.formatted()) photos and videos scanned"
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
        case .home: target = []
        case .onThisDay: target = [.deck(.onThisDay)]
        case .selfies: target = [.deck(.selfies)]
        case .pile(let slug):
            if let kind = PileKind(slug: slug) { target = [kind == .similar ? .groups : .pile(kind)] } else { target = [] }
        }
        if wide { detailPath = target } else { path = target }
    }

    private var pilesGrid: some View {
        // Two tiles side by side in every sidebar and phone width; one at the largest text sizes.
        let columns = Layout.tileColumns(accessibilityText: typeSize.isAccessibilitySize)
        return LazyVGrid(columns: columns, spacing: Spacing.m) {
            ForEach(Array(PileKind.allCases.enumerated()), id: \.element) { index, kind in
                PileTile(kind: kind, count: count(kind), bytes: model.pile(kind)?.reclaimableBytes ?? 0,
                         loading: loading(kind)) {
                    show(kind == .similar ? .groups : .pile(kind))
                }
                .zoomSource(kind, in: zoom)
                .staggered(4 + index, visible: $appeared)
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
        case .blurry, .expiredScreenshots: return true
        default: return model.pile(kind) == nil
        }
    }
}

// MARK: - Header

private struct HomeHeader: View {
    let streak: Int
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: Spacing.s) {
            RoomyMark().frame(width: 28, height: 28)
            Text("Roomy").font(.roomyTitle2).foregroundStyle(Color.roomyInk)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if streak > 0 { StreakChip(days: streak) }
            CircleIconButton(systemImage: "gearshape", label: "Settings", action: onSettings)
        }
        .padding(.top, Spacing.s)
    }
}

/// Fades in once the big header has scrolled away: a frosted bar with the name and the settings button.
private struct CompactTitleBar: View {
    let visible: Bool
    let onSettings: () -> Void

    var body: some View {
        ZStack {
            Text("Roomy").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
            HStack {
                Spacer()
                CircleIconButton(systemImage: "gearshape", label: "Settings", size: 32, action: onSettings)
            }
        }
        .padding(.horizontal, Spacing.m)
        .frame(height: 44)
        .background {
            Rectangle().fill(.bar)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.roomyLine).frame(height: 0.5) }
                .ignoresSafeArea(edges: .top)
        }
        .opacity(visible ? 1 : 0)
        .offset(y: visible ? 0 : -8)
        .animation(.roomySnappy, value: visible)
        .allowsHitTesting(visible)
        .accessibilityHidden(!visible)
    }
}

struct StreakChip: View {
    let days: Int
    var body: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "flame.fill").foregroundStyle(Color.roomyMint)
            Text("\(days)").foregroundStyle(Color.roomyInk).monospacedDigit()
        }
        .font(.system(.subheadline, design: .rounded).weight(.semibold))
        .padding(.horizontal, 12)
        .frame(height: 36)
        .background(Color.roomySurface, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(days) day cleaning streak")
    }
}

// MARK: - Hero

private struct HeroCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var ringReady = false

    private enum Mode { case scanning, room, tidy, empty }

    private var mode: Mode {
        if model.reclaimable > 0 { return .room }
        if model.isScanning { return .scanning }
        return model.result.orderedIds.isEmpty ? .empty : .tidy
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.m) {
                let layout = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.m))
                    : AnyLayout(HStackLayout(spacing: Spacing.l))
                layout {
                    ZStack {
                        StorageRing(used: ringReady ? usedFraction : 0, reclaimable: ringReady ? reclaimFraction : 0)
                        if model.isScanning {
                            ScanSweep().transition(.opacity)
                        }
                        VStack(spacing: 0) {
                            let percent = ringReady ? Int((usedFraction * 100).rounded()) : 0
                            Text("\(percent)%")
                                .font(.roomyNumber).foregroundStyle(Color.roomyInk)
                                .contentTransition(.numericText(value: Double(percent)))
                            Text("full").font(.caption).foregroundStyle(Color.roomyMuted)
                        }
                    }
                    .frame(width: 96, height: 96)
                    .onAppear {
                        guard !ringReady else { return }
                        withAnimation(.spring(response: 1.0, dampingFraction: 0.9).delay(0.2)) { ringReady = true }
                    }

                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(kicker).font(.subheadline).foregroundStyle(Color.roomyMuted)
                        headline
                        if let detail {
                            Text(detail).font(.subheadline).foregroundStyle(Color.roomyMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 0)
                }

                if model.isScanning {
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
                    .transition(.opacity)
                } else if model.storage.total > 0 {
                    Rectangle().fill(Color.roomyLine).frame(height: 0.5)
                    HStack {
                        Text(deviceName).foregroundStyle(Color.roomyMuted)
                        Spacer()
                        Text("\(Format.bytes(model.storage.available)) free of \(Format.bytes(model.storage.total))")
                            .foregroundStyle(Color.roomyInk).monospacedDigit()
                    }
                    .font(.subheadline)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(0.8)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .animation(.roomyEntrance, value: model.isScanning)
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
            SizeText(bytes: model.reclaimable, font: .roomyDisplay)
                .foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.6)
        case .scanning:
            Text("Scanning").font(.roomyDisplay).foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.6)
        case .tidy:
            Text("All tidy").font(.roomyDisplay).foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.6)
        case .empty:
            Text("No photos").font(.roomyTitle2).foregroundStyle(Color.roomyInk)
        }
    }

    private var kicker: String {
        switch mode {
        case .room: "Ready to clear"
        case .scanning: "Looking for room"
        case .tidy: "Your library is"
        case .empty: "Nothing here yet"
        }
    }

    private var detail: String? {
        switch mode {
        case .room: "Pick a pile below to start"
        case .scanning: nil
        case .tidy: "Nothing to clear right now"
        case .empty:
            if model.access == .limited { "Allow access to more photos to start" }
            else if !model.scanRange.isAllTime { "No photos from \(model.scanRange.phrase()). Try a longer range below." }
            else { "Roomy finds room as your library grows" }
        }
    }

    private var deviceName: String {
        #if targetEnvironment(simulator)
        "Mac storage"   // the simulator can only see the Mac's disk
        #else
        "\(Device.name) storage"
        #endif
    }

    private var usedFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(max(Double(model.storage.used) / Double(model.storage.total), 0), 1)
    }

    private var reclaimFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(Double(model.reclaimable) / Double(model.storage.total), usedFraction)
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

private struct MemoriesCard: View {
    let ids: [String]
    /// Said instead of the usual line when the scan range can't reach past years.
    var hint: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Card {
                HStack(spacing: Spacing.m) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("ON THIS DAY")
                            .font(.caption.weight(.semibold)).tracking(0.6)
                            .foregroundStyle(Color.roomyLink)
                        Text(title).font(.roomyTitle2).foregroundStyle(Color.roomyInk)
                        Text(subtitle).font(.subheadline).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: Spacing.s)
                    if ids.isEmpty {
                        IconTile(systemImage: "clock.arrow.circlepath", size: 56)
                    } else {
                        PhotoStack(ids: Array(ids.suffix(3)))
                    }
                }
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var title: String {
        switch ids.count {
        case 0: "No memories today"
        case 1: "1 memory"
        default: "\(ids.count) memories"
        }
    }

    private var subtitle: String {
        if !ids.isEmpty { return "Swipe left to clear, right to keep" }
        return hint ?? "Swipe through any month in the Time Machine"
    }
}

/// Up to three photos fanned out like prints on a table.
private struct PhotoStack: View {
    let ids: [String]

    var body: some View {
        ZStack {
            ForEach(Array(ids.enumerated()), id: \.element) { index, id in
                let fromTop = ids.count - 1 - index
                AssetImage(id: id)
                    .frame(width: 60, height: 60)
                    .clipShape(RoundedRectangle(cornerRadius: Spacing.cornerSmall, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: Spacing.cornerSmall, style: .continuous)
                        .stroke(Color.roomySurface, lineWidth: 2))
                    .rotationEffect(.degrees(Double(fromTop) * -8))
                    .offset(x: CGFloat(fromTop) * -10)
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
            }
        }
        .frame(width: 84, height: 72)
        .accessibilityHidden(true)
    }
}

// MARK: - Piles

/// One cleaning pile. Every tile is the same size, with the status line in the same place.
private struct PileTile: View {
    let kind: PileKind
    let count: Int
    let bytes: Int64
    let loading: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var height: CGFloat = 128

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    IconTile(systemImage: kind.icon, muted: isEmpty)
                    Spacer()
                    if loading { ProgressView().controlSize(.small).tint(Color.roomyMint) }
                }
                Spacer(minLength: Spacing.s)
                Text(kind.shortTitle)
                    .font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    .lineLimit(typeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.85)
                    .padding(.bottom, 2)
                status
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : height, alignment: .leading)
            .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        }
        .buttonStyle(PressableStyle(scale: 0.96))
        .disabled(isEmpty)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
    }

    private var isEmpty: Bool { count == 0 && !loading }

    @ViewBuilder private var status: some View {
        if isEmpty {
            AllClearLabel()
        } else if count == 0 {
            Text("Checking…").font(.subheadline).foregroundStyle(Color.roomyMuted)
        } else {
            let size = Text(kind.shrinks ? "save \(Format.bytes(bytes))" : Format.bytes(bytes))
                .foregroundStyle(Color.roomyInk).fontWeight(.semibold)
            Text("\(count) \(kind.noun(count))  \(size)")
                .font(.subheadline)
                .foregroundStyle(Color.roomyMuted)
                .lineLimit(1).minimumScaleFactor(0.8)
                .contentTransition(.numericText(value: Double(count)))
        }
    }

    private var accessibilityText: String {
        if isEmpty { return "\(kind.title), all clear" }
        if count == 0 { return "\(kind.title), checking" }
        return "\(kind.title), \(count) \(kind.noun(count)), \(Format.bytes(bytes))"
    }
}

// MARK: - Small pieces

private struct LimitedAccessCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    var body: some View {
        Card {
            HStack(alignment: .top, spacing: Spacing.m) {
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
        ContentUnavailableView {
            Label("Pick a pile to start", systemImage: "square.grid.2x2")
        } description: {
            Text("Look-alikes, blurry shots, screenshots and big videos open here.")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct PrivacyFooter: View {
    var body: some View {
        Label("Everything stays on your \(Device.name)", systemImage: "lock.fill")
            .font(.footnote)
            .foregroundStyle(Color.roomyMuted)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.s)
    }
}
