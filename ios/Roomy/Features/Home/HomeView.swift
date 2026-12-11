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
    @State private var path: [Route] = []
    @State private var showSettings = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: Spacing.m) {
                    HomeHeader(streak: model.currentStreak) { showSettings = true }
                    if model.access == .limited { LimitedAccessCard() }
                    HeroCard()
                    MemoriesCard(ids: model.onThisDayIds) {
                        path.append(model.onThisDayCount > 0 ? .deck(.onThisDay) : .months)
                    }

                    SectionHeader(title: "Clean up")
                    pilesGrid

                    SectionHeader(title: "Look back")
                    Card(padding: 0) {
                        VStack(spacing: 0) {
                            RowLink(systemImage: "clock.arrow.circlepath", title: "Time Machine",
                                    subtitle: "Swipe through any month or year") { path.append(.months) }
                            RowDivider()
                            RowLink(systemImage: "gift", title: "Your \(String(year)) in photos",
                                    subtitle: "Your year, wrapped") { path.append(.wrapped) }
                        }
                    }

                    if !model.isPro {
                        Card(padding: 0) {
                            RowLink(systemImage: "sparkles", title: "Roomy Pro",
                                    subtitle: "\(model.remaining(.smartGroup)) of \(Quota.freeSmartGroupsPerDay) free smart picks left today",
                                    trailing: "See plans") { showPaywall = true }
                        }
                    }

                    PrivacyFooter()
                }
                .padding(.horizontal, Spacing.m)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .background(Color.roomyCanvas.ignoresSafeArea())
            .refreshable { model.scan(force: true) }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .groups: GroupReviewView()
                case .pile(let kind): PileReviewView(kind: kind)
                case .deck(let source): DeckView(source: source)
                case .months: MonthPickerView { path.append(.deck($0)) }
                case .wrapped: WrappedView()
                }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .task { model.scan() }
    }

    private var year: Int { Calendar.current.component(.year, from: Date()) }

    private var pilesGrid: some View {
        let columnCount = typeSize.isAccessibilitySize ? 1 : 2
        let columns = Array(repeating: GridItem(.flexible(), spacing: Spacing.m, alignment: .top), count: columnCount)
        return LazyVGrid(columns: columns, spacing: Spacing.m) {
            ForEach(PileKind.allCases, id: \.self) { kind in
                PileTile(kind: kind, count: count(kind), bytes: model.pile(kind)?.reclaimableBytes ?? 0,
                         loading: loading(kind)) {
                    path.append(kind == .similar ? .groups : .pile(kind))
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
                        StorageRing(used: usedFraction, reclaimable: reclaimFraction)
                        VStack(spacing: 0) {
                            Text("\(Int((usedFraction * 100).rounded()))%")
                                .font(.roomyNumber).foregroundStyle(Color.roomyInk)
                            Text("full").font(.caption).foregroundStyle(Color.roomyMuted)
                        }
                    }
                    .frame(width: 96, height: 96)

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
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: model.scanFraction).tint(.roomyMint)
                        Text(stageText).font(.footnote).foregroundStyle(Color.roomyMuted)
                    }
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
            model.access == .limited ? "Allow access to more photos to start" : "Roomy finds room as your library grows"
        }
    }

    private var deviceName: String {
        #if targetEnvironment(simulator)
        "Mac storage"   // the simulator can only see the Mac's disk
        #else
        "iPhone storage"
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
        case .analysing: "Checking photos on your iPhone"
        case .grouping: "Finding look-alikes"
        case .done: "Done"
        }
    }
}

// MARK: - On this day

private struct MemoriesCard: View {
    let ids: [String]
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
        ids.isEmpty ? "Swipe through any month in the Time Machine" : "Swipe left to clear, right to keep"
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
    @ScaledMetric(relativeTo: .headline) private var height: CGFloat = 136

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    IconTile(systemImage: kind.icon, muted: isEmpty)
                    Spacer()
                    if loading { ProgressView().controlSize(.small) }
                }
                Spacer(minLength: Spacing.s)
                Text(kind.title)
                    .font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    .lineLimit(2, reservesSpace: !typeSize.isAccessibilitySize)
                    .multilineTextAlignment(.leading)
                    .padding(.bottom, Spacing.xs)
                status
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, minHeight: typeSize.isAccessibilitySize ? nil : height, alignment: .leading)
            .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        }
        .buttonStyle(PressableStyle())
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
    @Environment(\.openURL) private var openURL
    var body: some View {
        Card {
            HStack(alignment: .top, spacing: Spacing.m) {
                IconTile(systemImage: "photo.badge.exclamationmark")
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("Roomy can see some of your photos").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    Text("Allow full access in Settings to clean your whole library.")
                        .font(.subheadline).foregroundStyle(Color.roomyMuted)
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.roomyLink)
                    .padding(.top, Spacing.xs)
                }
            }
        }
    }
}

private struct PrivacyFooter: View {
    var body: some View {
        Label("Everything stays on your iPhone", systemImage: "lock.fill")
            .font(.footnote)
            .foregroundStyle(Color.roomyMuted)
            .frame(maxWidth: .infinity)
            .padding(.top, Spacing.s)
    }
}
