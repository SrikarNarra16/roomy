import SwiftUI
import RoomyCore

enum Route: Hashable {
    case groups
    case pile(PileKind)
    case deck(DeckSource)
    case months
    case wrapped
}

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var path: [Route] = []
    @State private var showSettings = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: Spacing.m) {
                    HomeHeader(streak: model.currentStreak) { showSettings = true }
                    if model.access == .limited { LimitedAccessBanner() }
                    HeroCard()
                    DailyDeckCard(memories: model.onThisDayCount) {
                        path.append(model.onThisDayCount > 0 ? .deck(.onThisDay) : .months)
                    }
                    pilesGrid
                    TimeMachineCard { path.append(.months) }
                    WrappedBanner { path.append(.wrapped) }
                    if !model.isPro { ProCard { showPaywall = true } }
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

    private var pilesGrid: some View {
        let columns = [GridItem(.flexible(), spacing: Spacing.m), GridItem(.flexible(), spacing: Spacing.m)]
        return LazyVGrid(columns: columns, spacing: Spacing.m) {
            PileCard(title: "Look-alikes", icon: "square.on.square", tint: .roomyMint,
                     count: model.result.groups.count, countLabel: "sets", bytes: model.pile(.similar)?.reclaimableBytes ?? 0,
                     loading: model.isScanning && model.scanStage != .done) { path.append(.groups) }
            pileCard(.blurry, "Blurry and dark", "camera.metering.unknown", .roomyGrape)
            pileCard(.expiredScreenshots, "Expired screenshots", "clock.badge.xmark", .roomyCoral)
            pileCard(.screenshots, "All screenshots", "rectangle.dashed", .roomySky)
            pileCard(.largeVideos, "Big videos", "film", .roomySun, label: "can shrink")
            pileCard(.livePhotos, "Live Photos", "livephoto", .roomyMint, label: "can shrink")
        }
    }

    private func pileCard(_ kind: PileKind, _ title: String, _ icon: String, _ tint: Color, label: String = "items") -> some View {
        let pile = model.pile(kind)
        let analysing = kind == .blurry || kind == .expiredScreenshots
        return PileCard(title: title, icon: icon, tint: tint, count: pile?.itemIds.count ?? 0,
                        countLabel: label == "can shrink" ? "items" : label, bytes: pile?.reclaimableBytes ?? 0,
                        bytesPrefix: label == "can shrink" ? "save up to" : nil,
                        loading: model.isScanning && (pile == nil || analysing)) {
            path.append(.pile(kind))
        }
    }
}

// MARK: - Hero

private struct HeroCard: View {
    @Environment(AppModel.self) private var model

    private enum Mode { case scanning, room, tidy, empty }

    private var mode: Mode {
        if model.reclaimable > 0 { return .room }
        if model.isScanning { return .scanning }
        return model.result.orderedIds.isEmpty ? .empty : .tidy
    }

    var body: some View {
        Card {
            HStack(spacing: Spacing.l) {
                ZStack {
                    StorageRing(used: usedFraction, reclaimable: reclaimFraction)
                    VStack(spacing: 0) {
                        Text("\(Int((usedFraction * 100).rounded()))%").font(.roomyNumber).foregroundStyle(Color.roomyInk)
                        Text("used").font(.caption).foregroundStyle(Color.roomyMuted)
                    }
                }
                .frame(width: 118, height: 118)

                VStack(alignment: .leading, spacing: 6) {
                    switch mode {
                    case .room:
                        Text("You can make").font(.subheadline).foregroundStyle(Color.roomyMuted)
                        SizeText(bytes: model.reclaimable, font: .roomyHero)
                            .foregroundStyle(Color.roomyInk)
                            .minimumScaleFactor(0.5).lineLimit(1)
                        Text("of room").font(.subheadline).foregroundStyle(Color.roomyMuted)
                    case .scanning:
                        Text("Looking for room").font(.subheadline).foregroundStyle(Color.roomyMuted)
                        Text("Scanning").font(.roomyTitle).foregroundStyle(Color.roomyInk)
                            .minimumScaleFactor(0.6).lineLimit(1)
                    case .tidy:
                        Label("All tidy", systemImage: "checkmark.seal.fill")
                            .font(.roomyTitle).foregroundStyle(Color.roomyInk)
                            .labelStyle(TidyLabelStyle())
                            .minimumScaleFactor(0.6).lineLimit(1)
                        Text("Nothing to clean right now. New look-alikes and screenshots show up here.")
                            .font(.subheadline).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    case .empty:
                        Text("No photos yet").font(.roomyTitle2).foregroundStyle(Color.roomyInk)
                        Text(model.access == .limited
                             ? "Roomy can't see any photos. Allow access to more photos to start cleaning."
                             : "Roomy will find room as your library grows.")
                            .font(.subheadline).foregroundStyle(Color.roomyMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if model.isScanning {
                        ProgressView(value: model.scanFraction).tint(.roomyMint).padding(.top, 4)
                        Text(stageText).font(.caption).foregroundStyle(Color.roomyMuted)
                    } else if model.storage.total > 0 {
                        Text(storageText).font(.caption).foregroundStyle(Color.roomyMuted)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var storageText: String {
        var text = "\(Format.bytes(model.storage.available)) free of \(Format.bytes(model.storage.total))"
        #if targetEnvironment(simulator)
        text += " on this Mac"   // the simulator reads the Mac's disk; a real iPhone shows its own
        #endif
        return text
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

/// Puts the mint seal after the words, so "All tidy" reads first.
private struct TidyLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.title
            configuration.icon.font(.title2).foregroundStyle(Color.roomyMint)
        }
    }
}

// MARK: - Header

private struct HomeHeader: View {
    let streak: Int
    let onSettings: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            RoomyMark().frame(width: 30, height: 30)
            Text("Roomy").font(.roomyTitle2).foregroundStyle(Color.roomyInk)
            Spacer()
            StreakChip(days: streak)
            Button(action: onSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.roomyInk)
                    .frame(width: 38, height: 38)
                    .background(Color.roomySurface2, in: Circle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Settings")
        }
        .padding(.top, Spacing.s)
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Cards

struct PileCard: View {
    let title: String
    let icon: String
    let tint: Color
    let count: Int
    var countLabel = "items"
    let bytes: Int64
    var bytesPrefix: String?
    var loading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 38, height: 38)
                        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Spacer()
                    if loading { ProgressView().controlSize(.small) }
                }
                Text(title).font(.roomyHeadline).foregroundStyle(Color.roomyInk).lineLimit(2, reservesSpace: true)
                if count == 0 && !loading {
                    Label("All clear", systemImage: "checkmark.circle.fill")
                        .font(.subheadline).foregroundStyle(Color.roomyMuted)
                        .labelStyle(AllClearLabelStyle())
                } else {
                    Text("\(count) \(countLabel)").font(.subheadline).foregroundStyle(Color.roomyMuted)
                        .contentTransition(.numericText(value: Double(count)))
                    HStack(spacing: 4) {
                        if let bytesPrefix { Text(bytesPrefix).font(.caption).foregroundStyle(Color.roomyMuted) }
                        SizeText(bytes: bytes, font: .roomyNumber).foregroundStyle(Color.roomyInk)
                    }
                }
            }
            .padding(Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous).stroke(Color.roomyLine, lineWidth: 0.5))
        }
        .buttonStyle(PressableStyle())
        .disabled(count == 0 && !loading)
        .accessibilityLabel("\(title), \(count) \(countLabel), \(Format.bytes(bytes))")
    }
}

private struct DailyDeckCard: View {
    let memories: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("On this day").font(.roomyTitle2).foregroundStyle(Color.roomyOnMint)
                    Text(subtitle)
                        .font(.subheadline).foregroundStyle(Color.roomyOnMint.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Spacing.s)
                ZStack {
                    Circle().fill(.white.opacity(0.92))
                    Image(systemName: memories > 0 ? "photo.stack.fill" : "clock.arrow.circlepath")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(Color.roomyMint)
                    if memories > 0 {
                        Text(memories > 99 ? "99+" : "\(memories)")
                            .font(.caption2.weight(.bold)).monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.roomyCoral, in: Capsule())
                            .offset(x: 20, y: -20)
                    }
                }
                .frame(width: 58, height: 58)
                .accessibilityHidden(true)
            }
            .padding(Spacing.m + 4)
            .background(
                LinearGradient(colors: [.roomyMint, .roomyMint.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("On this day. \(subtitle)")
    }

    private var subtitle: String {
        switch memories {
        case 0: "No photos from today in past years. Open the Time Machine to swipe through any month."
        case 1: "1 memory from today. Left to delete, right to keep."
        default: "\(memories) memories from today. Left to delete, right to keep."
        }
    }
}

private struct TimeMachineCard: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Card {
                HStack {
                    Image(systemName: "clock.arrow.circlepath").font(.title2).foregroundStyle(Color.roomySky)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Time Machine").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                        Text("Swipe through any month or year").font(.subheadline).foregroundStyle(Color.roomyMuted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Color.roomyMuted)
                }
            }
        }
        .buttonStyle(PressableStyle())
    }
}

private struct WrappedBanner: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your \(String(Calendar.current.component(.year, from: Date()))) in photos").font(.roomyHeadline)
                    Text("See your year, wrapped").font(.subheadline).opacity(0.8)
                }
                Spacer()
                Image(systemName: "gift.fill").font(.title2)
            }
            .foregroundStyle(.white)
            .padding(Spacing.m)
            .background(LinearGradient(colors: [.roomyGrape, .roomySky], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        }
        .buttonStyle(PressableStyle())
    }
}

private struct ProCard: View {
    @Environment(AppModel.self) private var model
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Card {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Roomy Pro").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                        Text("\(model.remaining(.smartGroup)) of \(Quota.freeSmartGroupsPerDay) free smart picks left today")
                            .font(.subheadline).foregroundStyle(Color.roomyMuted)
                    }
                    Spacer()
                    Text("See plans").font(.subheadline.weight(.semibold)).foregroundStyle(Color.roomyMint)
                }
            }
        }
        .buttonStyle(PressableStyle())
    }
}

private struct LimitedAccessBanner: View {
    @Environment(\.openURL) private var openURL
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Label("Roomy can only see some photos", systemImage: "info.circle").font(.roomyHeadline)
                Text("To clean your whole library, allow full access in Settings.")
                    .font(.subheadline).foregroundStyle(Color.roomyMuted)
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .font(.subheadline.weight(.semibold))
            }
        }
    }
}

struct StreakChip: View {
    let days: Int
    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill").foregroundStyle(days > 0 ? Color.roomyCoral : Color.roomyMuted)
            Text("\(days)").font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(Color.roomySurface2, in: Capsule())
        .accessibilityLabel("\(days) day streak")
    }
}

private struct PrivacyFooter: View {
    var body: some View {
        Label("Everything stays on your iPhone", systemImage: "lock.fill")
            .font(.footnote).foregroundStyle(Color.roomyMuted)
            .padding(.top, Spacing.s)
    }
}

/// A small mint tick before "All clear", so an empty pile reads as good news rather than an error.
private struct AllClearLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 4) {
            configuration.icon.foregroundStyle(Color.roomyMint)
            configuration.title
        }
    }
}
