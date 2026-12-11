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
                    if model.access == .limited { LimitedAccessBanner() }
                    HeroCard()
                    DailyDeckCard { path.append(.deck(.onThisDay)) }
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
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        RoomyMark().frame(width: 26)
                        Text("Roomy").font(.roomyTitle2)
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    StreakChip(days: model.currentStreak)
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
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

    var body: some View {
        Card {
            HStack(spacing: Spacing.l) {
                ZStack {
                    StorageRing(used: usedFraction, reclaimable: reclaimFraction)
                    VStack(spacing: 0) {
                        Text("\(Int((usedFraction * 100).rounded()))%").font(.roomyNumber)
                        Text("used").font(.caption).foregroundStyle(Color.roomyMuted)
                    }
                }
                .frame(width: 118, height: 118)

                VStack(alignment: .leading, spacing: 6) {
                    Text(model.isScanning && model.reclaimable == 0 ? "Looking for room…" : "You can make")
                        .font(.subheadline).foregroundStyle(Color.roomyMuted)
                    SizeText(bytes: model.reclaimable, font: .roomyHero)
                        .minimumScaleFactor(0.6).lineLimit(1)
                    Text("of room").font(.subheadline).foregroundStyle(Color.roomyMuted)
                    if model.isScanning {
                        ProgressView(value: model.scanFraction).tint(.roomyMint).padding(.top, 4)
                        Text(stageText).font(.caption).foregroundStyle(Color.roomyMuted)
                    } else if model.storage.total > 0 {
                        Text("\(Format.bytes(model.storage.available)) free of \(Format.bytes(model.storage.total))")
                            .font(.caption).foregroundStyle(Color.roomyMuted)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var usedFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return Double(model.storage.used) / Double(model.storage.total)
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
                    Text("All clear").font(.subheadline).foregroundStyle(Color.roomyMuted)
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
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("On this day").font(.roomyTitle2).foregroundStyle(Color.roomyOnMint)
                    Text("Swipe through today's memories. Left to delete, right to keep.")
                        .font(.subheadline).foregroundStyle(Color.roomyOnMint.opacity(0.75))
                }
                Spacer()
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(Color.roomyOnMint)
            }
            .padding(Spacing.m + 4)
            .background(
                LinearGradient(colors: [.roomyMint, .roomyMint.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        }
        .buttonStyle(PressableStyle())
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
        .padding(.horizontal, 10).padding(.vertical, 5)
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
