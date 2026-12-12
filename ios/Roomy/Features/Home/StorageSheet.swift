import SwiftUI
import Charts
import RoomyCore

/// The storage view that opens from the ring on the home screen: what fills the device, what the
/// photo library is made of, and what Roomy can free.
///
/// iOS keeps other apps' sizes private, so everything outside the photo library is one
/// "Apps and system" figure. iOS also doesn't say which photos are only in iCloud, so the view
/// says so rather than guess.
struct StorageSheet: View {
    /// Opens a pile or the look-alikes. The sheet closes first.
    let open: (Route) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var figures = LibraryFigures()
    /// Opens at full height; it can still be pulled down to half.
    @State private var detent = PresentationDetent.large
    /// The sheet's width. On iPad it's wide enough for two columns.
    @State private var width: CGFloat = 0

    private var twoColumns: Bool { width >= 720 }

    init(open: @escaping (Route) -> Void) {
        self.open = open
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if twoColumns {
                        // iPad: the device and what Roomy can free on the left, the library on the right.
                        HStack(alignment: .top, spacing: Spacing.l) {
                            VStack(alignment: .leading, spacing: Spacing.l) {
                                DeviceOverview(figures: figures, revealed: revealed, open: openRoute)
                                RoomyCanFree(open: openRoute)
                                FreedHistory(revealed: revealed)
                            }
                            .frame(maxWidth: .infinity, alignment: .top)
                            VStack(alignment: .leading, spacing: Spacing.l) {
                                library
                                notes
                            }
                            .frame(maxWidth: .infinity, alignment: .top)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: Spacing.l) {
                            DeviceOverview(figures: figures, revealed: revealed, open: openRoute)
                            library
                            RoomyCanFree(open: openRoute)
                            FreedHistory(revealed: revealed)
                            notes
                        }
                    }
                }
                .frame(maxWidth: 1100)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, twoColumns ? Spacing.l : Spacing.m)
                .padding(.top, Spacing.s)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .background(Color.roomyCanvas)
            .navigationTitle("Storage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { dismiss() }
                }
            }
        }
        .presentationDetents([.large, .medium], selection: $detent)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(Color.roomyCanvas)
        .pageSizedOnPad()
        .task(id: model.result.orderedIds.count) {
            figures = LibraryFigures(result: model.result)
        }
        .task {
            guard !revealed else { return }
            if reduceMotion {
                revealed = true
                return
            }
            try? await Task.sleep(for: .milliseconds(220))
            withAnimation(.spring(response: 0.9, dampingFraction: 0.86)) { revealed = true }
            Haptics.snap()
        }
    }

    @ViewBuilder private var library: some View {
        if figures.itemCount > 0 {
            LibraryKinds(figures: figures, revealed: revealed, caption: libraryCaption)
        }
        if figures.years.count > 1 {
            LibraryYears(figures: figures, revealed: revealed)
        }
    }

    @ViewBuilder private var notes: some View {
        StorageNote(systemImage: "icloud",
                    text: "iOS doesn't tell apps which photos are only in iCloud. Sizes here are the full originals, so with Optimize \(Device.name) Storage on, your \(Device.name) may hold less than this.")
        StorageNote(systemImage: "lock",
                    text: "Other apps' sizes are private to iOS, so they're counted together. Settings, General, \(Device.name) Storage lists each app.")
    }

    private var libraryCaption: String {
        model.scanRange.isAllTime ? "Your whole library" : "Photos and videos from \(model.scanRange.phrase())"
    }

    private func openRoute(_ route: Route) {
        Haptics.tick()
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            open(route)
        }
    }
}

// MARK: - Figures

/// The photo library split by kind and by year. Built once per scan, not on every redraw.
struct LibraryFigures {
    struct Kind: Identifiable {
        let id: String
        let title: String
        let systemImage: String
        var count = 0
        var bytes: Int64 = 0
    }

    struct Year: Identifiable {
        let id: Int
        var count = 0
        var bytes: Int64 = 0
    }

    private(set) var kinds: [Kind] = []
    private(set) var years: [Year] = []
    private(set) var bytes: Int64 = 0
    private(set) var itemCount = 0

    init() {}

    /// Each item goes in one kind only, checked in this order: video, screenshot, Live Photo,
    /// selfie, burst, then plain photo. Kinds with nothing in them are left out. So the kinds add up to the library.
    init(result: ScanResult) {
        let burstIds = Set(result.groups.filter { $0.kind == .burst }.flatMap(\.ids))
        var byKind: [String: Kind] = [:]
        for kind in Self.order { byKind[kind.id] = kind }
        var byYear: [Int: Year] = [:]
        let calendar = Calendar.current

        for id in result.orderedIds {
            guard let item = result.items[id] else { continue }
            let key: String
            if item.kind == .video { key = "videos" }
            else if item.isScreenshot { key = "screenshots" }
            else if item.isLivePhoto { key = "live" }
            else if result.selfieIds.contains(id) { key = "selfies" }
            else if burstIds.contains(id) { key = "bursts" }
            else { key = "photos" }
            byKind[key]?.count += 1
            byKind[key]?.bytes += item.bytes

            let year = calendar.component(.year, from: Date(timeIntervalSince1970: TimeInterval(item.createdAt)))
            byYear[year, default: Year(id: year)].count += 1
            byYear[year, default: Year(id: year)].bytes += item.bytes

            bytes += item.bytes
            itemCount += 1
        }
        kinds = Self.order.compactMap { byKind[$0.id] }.filter { $0.count > 0 }
        years = byYear.values.sorted { $0.id < $1.id }
    }

    private static let order: [Kind] = [
        Kind(id: "photos", title: "Photos", systemImage: "photo"),
        Kind(id: "videos", title: "Videos", systemImage: "video"),
        Kind(id: "live", title: "Live Photos", systemImage: "livephoto"),
        Kind(id: "screenshots", title: "Screenshots", systemImage: "iphone"),
        Kind(id: "selfies", title: "Selfies", systemImage: "person.crop.square"),
        Kind(id: "bursts", title: "Bursts", systemImage: "square.stack.3d.down.right"),
    ]

    /// Each kind's colour from the storage palette, so it reads in light and dark.
    static func color(_ id: String) -> Color {
        switch id {
        case "photos": StoragePalette.photos
        case "videos": StoragePalette.videos
        case "live": StoragePalette.live
        case "screenshots": StoragePalette.screenshots
        case "selfies": StoragePalette.selfies
        default: StoragePalette.bursts
        }
    }
}

// MARK: - Colours

/// One set of colours for every ring, legend and detail in the storage view. Each has a light and a
/// dark value, picked to stay apart from each other and readable on both card colours.
enum StoragePalette {
    static let photos = Color(light: 0x2F6FDB, dark: 0x6EA8FF)
    /// Pale mint beside the free part, so the room Roomy can make reads as "nearly free".
    static let canFree = Color.roomyMintPale
    static let other = Color(light: 0xD98A1C, dark: 0xF2B35C)
    /// Free space is mint, like the home screen's ring.
    static let free = Color.roomyMint
    static let videos = Color(light: 0x7A5AE0, dark: 0xA98BFF)
    static let live = Color(light: 0xD94F7A, dark: 0xFF8AB0)
    static let screenshots = Color(light: 0x1593B8, dark: 0x5CC8F0)
    static let selfies = Color(light: 0x6E9B1E, dark: 0xB5D65C)
    static let bursts = Color(light: 0xC0602A, dark: 0xFF9966)
}

// MARK: - Ring and legend

/// One coloured part of a ring.
struct RingSlice: Identifiable {
    let id: String
    let title: String
    let bytes: Int64
    let color: Color
    var count: Int?
}

/// A donut chart whose slices lift when tapped. Tiny slices get a small minimum arc so they can be
/// seen and tapped; the legend keeps the true share.
private struct SliceRing<Center: View>: View {
    let slices: [RingSlice]
    let revealed: Bool
    @Binding var selected: String?
    @ViewBuilder var center: Center
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var angle: Double?

    /// Smallest share of the ring a slice is drawn at.
    private static var minimumShare: Double { 0.025 }

    var body: some View {
        ZStack {
            Chart(slices) { slice in
                SectorMark(angle: .value("Size", revealed ? shown(slice) : 1),
                           innerRadius: .ratio(0.64),
                           outerRadius: .ratio(selected == slice.id ? 1 : 0.9),
                           angularInset: 1.5)
                    .cornerRadius(4)
                    .foregroundStyle(slice.color)
                    .opacity(selected == nil || selected == slice.id ? 1 : 0.28)
            }
            .chartLegend(.hidden)
            .chartAngleSelection(value: $angle)
            center
                .allowsHitTesting(false)
                .padding(.horizontal, Spacing.l)
        }
        .onChange(of: angle) { old, new in
            guard revealed, let new, let id = slice(at: new) else { return }
            if old == nil {
                // A new touch: tapping the open slice closes it.
                pick(selected == id ? nil : id)
            } else if id != selected {
                // Dragging round the ring moves from slice to slice.
                pick(id)
            }
        }
        .accessibilityHidden(true)
    }

    private var total: Double { max(Double(slices.reduce(0) { $0 + $1.bytes }), 1) }

    private func shown(_ slice: RingSlice) -> Double {
        max(Double(slice.bytes), total * Self.minimumShare)
    }

    /// The slice under a point on the ring, from the running total of drawn sizes.
    private func slice(at value: Double) -> String? {
        var running = 0.0
        for slice in slices {
            running += shown(slice)
            if value <= running { return slice.id }
        }
        return slices.last?.id
    }

    private func pick(_ id: String?) {
        Haptics.tick()
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.72)) { selected = id }
    }
}

/// The rows under a ring: colour, name, share and size. Tapping a row opens its detail under it.
private struct SliceLegend<Detail: View>: View {
    let slices: [RingSlice]
    @Binding var selected: String?
    @ViewBuilder let detail: (String) -> Detail
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var total: Double { max(Double(slices.reduce(0) { $0 + $1.bytes }), 1) }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(slices) { slice in
                if slice.id != slices.first?.id { RowDivider() }
                VStack(alignment: .leading, spacing: 0) {
                    Button { toggle(slice.id) } label: { row(slice) }
                        .buttonStyle(.plain)
                    if selected == slice.id {
                        detail(slice.id)
                            .padding(.leading, 22)
                            .padding(.bottom, Spacing.m)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                    }
                }
                .clipped()
            }
        }
    }

    private func row(_ slice: RingSlice) -> some View {
        let open = selected == slice.id
        return HStack(spacing: Spacing.s) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(slice.color)
                .frame(width: open ? 14 : 10, height: 10)
            Text(slice.title).foregroundStyle(Color.roomyInk)
                .fontWeight(open ? .semibold : .regular)
            if let count = slice.count {
                Text(count.formatted()).foregroundStyle(Color.roomyMuted).monospacedDigit()
            }
            Spacer(minLength: Spacing.s)
            Text(percent(slice.bytes, of: total)).foregroundStyle(Color.roomyMuted).monospacedDigit()
            Text(Format.bytes(slice.bytes)).foregroundStyle(Color.roomyInk).monospacedDigit()
                .frame(minWidth: 64, alignment: .trailing)
            Image(systemName: "chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.roomyTertiary)
                .rotationEffect(.degrees(open ? 180 : 0))
        }
        .font(.subheadline)
        .padding(.vertical, 11)
        .opacity(selected == nil || open ? 1 : 0.45)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(slice.title), \(Format.bytes(slice.bytes)), \(percent(slice.bytes, of: total))")
        .accessibilityHint(open ? "Hides the details" : "Shows the details")
        .accessibilityAddTraits(.isButton)
    }

    private func toggle(_ id: String) {
        Haptics.tick()
        withAnimation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.8)) {
            selected = selected == id ? nil : id
        }
    }
}

/// The few lines that open under a legend row.
private struct SliceDetail<Extra: View>: View {
    let text: String
    @ViewBuilder var extra: Extra

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(text).font(.footnote).foregroundStyle(Color.roomyMuted)
                .fixedSize(horizontal: false, vertical: true)
            extra
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension SliceDetail where Extra == EmptyView {
    init(text: String) {
        self.text = text
        self.extra = EmptyView()
    }
}

/// A small coloured line inside a detail, like "Videos 1.2 GB".
private struct MiniRow: View {
    let color: Color
    let title: String
    let bytes: Int64

    var body: some View {
        HStack(spacing: Spacing.s) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).foregroundStyle(Color.roomyInk)
            Spacer(minLength: Spacing.s)
            Text(Format.bytes(bytes)).foregroundStyle(Color.roomyMuted).monospacedDigit()
        }
        .font(.footnote)
    }
}

// MARK: - Device

/// The device ring, split into photos, what Roomy can free, apps and system, and free space,
/// with the three headline figures and a legend that opens each part.
private struct DeviceOverview: View {
    let figures: LibraryFigures
    let revealed: Bool
    let open: (Route) -> Void
    @Environment(AppModel.self) private var model
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 210
    @State private var selected: String?

    var body: some View {
        let slices = self.slices
        VStack(spacing: Spacing.l) {
            SliceRing(slices: slices, revealed: revealed, selected: $selected) { center(slices) }
                .frame(width: ringSize, height: ringSize)
                .frame(maxWidth: .infinity)
                .padding(.top, Spacing.s)
            HStack(spacing: Spacing.s) {
                figure("Used", model.storage.used)
                figure("Free", model.storage.available)
                figure("Total", model.storage.total)
            }
            if let forecast = forecastText {
                Label(forecast, systemImage: "hourglass")
                    .font(.footnote).foregroundStyle(Color.roomyMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            SliceLegend(slices: slices, selected: $selected) { id in detail(id) }
        }
        .padding(Spacing.m)
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
            .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
    }

    private var freeFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(max(Double(model.storage.available) / Double(model.storage.total), 0), 1)
    }

    /// When the device fills up at the photo pace of late, in plain words, with what it can't see.
    private var forecastText: String? {
        guard let forecast = model.spaceForecast else { return nil }
        switch forecast.kind {
        case .fullIn:
            let month = Format.bytes(forecast.bytesPerDay * 30)
            let when = forecast.days >= 730
                ? "your free space lasts \(SpaceForecast.phrase(days: forecast.days))"
                : "your \(Device.name) is full in \(SpaceForecast.phrase(days: forecast.days))"
            return "You've added about \(month) of photos and videos a month lately. At that pace, \(when). Apps grow too, so it may come sooner."
        case .notGrowing:
            return "Your photo library has barely grown lately, so it isn't what's filling your \(Device.name)."
        case .notEnoughHistory:
            return "Roomy needs about 4 weeks of photos to tell when your \(Device.name) fills up."
        case .needsLongerRange:
            return "Scan the last 3 months or more to see when your \(Device.name) fills up."
        }
    }

    private var library: Int64 { min(figures.bytes, model.storage.used) }
    private var canFree: Int64 { min(model.reclaimable, library) }

    /// Four parts that add up to the device: none of them overlap.
    private var slices: [RingSlice] {
        [
            RingSlice(id: "photos", title: "Photos to keep", bytes: library - canFree, color: StoragePalette.photos),
            RingSlice(id: "other", title: model.scanRange.isAllTime ? "Apps and system" : "Everything else",
                      bytes: max(model.storage.used - library, 0), color: StoragePalette.other),
            // Next to Free, so what Roomy can clear sits beside the room it becomes.
            RingSlice(id: "free-up", title: "Roomy can free", bytes: canFree, color: StoragePalette.canFree),
            RingSlice(id: "free", title: "Free", bytes: model.storage.available, color: StoragePalette.free),
        ].filter { $0.bytes > 0 }
    }

    @ViewBuilder private func center(_ slices: [RingSlice]) -> some View {
        if let slice = slices.first(where: { $0.id == selected }) {
            let total = Double(slices.reduce(0) { $0 + $1.bytes })
            VStack(spacing: 2) {
                Text(slice.title).font(.footnote.weight(.medium))
                    // The two mints are too light to read as small text, so they use the text mint.
                    .foregroundStyle(slice.id == "free" || slice.id == "free-up" ? Color.roomyLink : slice.color)
                    .lineLimit(1).minimumScaleFactor(0.7)
                SizeText(bytes: slice.bytes, font: .system(size: 28, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.roomyInk)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(percent(slice.bytes, of: total)).font(.caption).foregroundStyle(Color.roomyMuted)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
            .id(slice.id)
        } else {
            VStack(spacing: 2) {
                CountUpText(value: revealed ? freeFraction * 100 : 0) { "\(Int($0.rounded()))%" }
                    .font(.system(size: 36, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.roomyLink)
                Text("free").font(.footnote).foregroundStyle(Color.roomyMuted)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Int((freeFraction * 100).rounded())) percent of your \(Device.name) storage is free")
        }
    }

    private func figure(_ title: String, _ bytes: Int64) -> some View {
        VStack(spacing: 2) {
            CountUpText(value: revealed ? Double(bytes) : 0) { Format.bytes(Int64($0)) }
                .font(.roomyNumber)
                .foregroundStyle(Color.roomyInk)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundStyle(Color.roomyMuted)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title), \(Format.bytes(bytes))")
    }

    @ViewBuilder private func detail(_ id: String) -> some View {
        switch id {
        case "photos":
            SliceDetail(text: "Your photo library takes \(Format.bytes(library)) across \(figures.itemCount.formatted()) items\(model.scanRange.isAllTime ? "" : " from \(model.scanRange.phrase())"). This part is what's left after what Roomy can free.") {
                ForEach(figures.kinds) { kind in
                    MiniRow(color: LibraryFigures.color(kind.id), title: kind.title, bytes: kind.bytes)
                }
            }
        case "free-up":
            SliceDetail(text: "Room Roomy found in your library. Nothing goes until you choose to clear it, and cleared photos stay in Recently Deleted for 30 days.") {
                ForEach(piles, id: \.kind) { pile in
                    Button {
                        open(pile.kind == .similar ? .groups : .pile(pile.kind))
                    } label: {
                        HStack(spacing: Spacing.s) {
                            Image(systemName: pile.kind.icon).font(.footnote).foregroundStyle(Color.roomyLink).frame(width: 18)
                            Text(pile.kind.shortTitle).foregroundStyle(Color.roomyInk)
                            Spacer(minLength: Spacing.s)
                            Text(Format.bytes(pile.reclaimableBytes)).foregroundStyle(Color.roomyMuted).monospacedDigit()
                            Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(Color.roomyTertiary)
                        }
                        .font(.footnote)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle(haptic: false))
                }
            }
        case "other":
            SliceDetail(text: model.scanRange.isAllTime
                ? "Apps and their data, iOS itself, caches and other files. iOS keeps each app's size private, so Roomy can only show the total. To see every app, open Settings, then General, then \(Device.name) Storage."
                : "Apps, iOS, caches, and photos outside \(model.scanRange.phrase()), which this scan didn't cover. Scan all time to split your photos out. To see every app, open Settings, then General, then \(Device.name) Storage.")
        default:
            SliceDetail(text: "Space ready for new photos, apps and updates. iOS counts some room it can clear by itself, like caches, so this can be a little more than Settings shows. Large iOS updates need several GB free.")
        }
    }

    private var piles: [Pile] {
        PileKind.allCases.compactMap { model.pile($0) }
            .filter { $0.reclaimableBytes > 0 && !$0.itemIds.isEmpty }
            .sorted { $0.reclaimableBytes > $1.reclaimableBytes }
    }
}

private func percent(_ bytes: Int64, of total: Double) -> String {
    let value = Double(bytes) / max(total, 1) * 100
    if value > 0, value < 1 { return "<1%" }
    return "\(Int(value.rounded()))%"
}

// MARK: - Library by kind

private struct LibraryKinds: View {
    let figures: LibraryFigures
    let revealed: Bool
    let caption: String
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 200
    @State private var selected: String?

    private var slices: [RingSlice] {
        figures.kinds.map { RingSlice(id: $0.id, title: $0.title, bytes: $0.bytes, color: LibraryFigures.color($0.id), count: $0.count) }
    }

    var body: some View {
        let slices = self.slices
        StorageSection(title: "Photo library", caption: caption) {
            SliceRing(slices: slices, revealed: revealed, selected: $selected) { center }
                .frame(width: ringSize, height: ringSize)
                .frame(maxWidth: .infinity)
            SliceLegend(slices: slices, selected: $selected) { id in
                SliceDetail(text: Self.about(id))
            }
        }
    }

    @ViewBuilder private var center: some View {
        if let kind = figures.kinds.first(where: { $0.id == selected }) {
            VStack(spacing: 2) {
                Text(kind.title).font(.footnote.weight(.medium)).foregroundStyle(LibraryFigures.color(kind.id))
                    .lineLimit(1).minimumScaleFactor(0.7)
                SizeText(bytes: kind.bytes, font: .system(size: 26, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.roomyInk)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(items(kind.count)).font(.caption).foregroundStyle(Color.roomyMuted)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
            .id(kind.id)
        } else {
            VStack(spacing: 2) {
                Text("In total").font(.footnote).foregroundStyle(Color.roomyMuted)
                SizeText(bytes: figures.bytes, font: .system(size: 26, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.roomyInk)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(items(figures.itemCount)).font(.caption).foregroundStyle(Color.roomyMuted)
            }
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
        }
    }

    private func items(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count.formatted()) items"
    }

    private static func about(_ id: String) -> String {
        switch id {
        case "videos": "Videos take the most room for each minute. Roomy can shrink big ones and keep them."
        case "live": "Each Live Photo keeps a short video beside the still. Roomy can turn ones you don't play into plain photos."
        case "screenshots": "Screenshots pile up fast, and old ones are usually safe to clear."
        case "selfies": "Photos in your Selfies album, which iOS fills from the front camera."
        case "bursts": "Photos from bursts. Roomy suggests keeping the best of each one."
        default: "Still photos that aren't screenshots, selfies, bursts or Live Photos."
        }
    }
}

// MARK: - Library by year

private struct LibraryYears: View {
    let figures: LibraryFigures
    let revealed: Bool
    @State private var hovered: String?
    @State private var selected: String?

    var body: some View {
        StorageSection(title: "By year", caption: caption) {
            Chart(figures.years) { year in
                BarMark(x: .value("Year", label(year.id)),
                        y: .value("Size", revealed ? Double(year.bytes) : 0))
                    .cornerRadius(4)
                    .foregroundStyle(selected == nil || selected == label(year.id) ? Color.roomyMint : Color.roomyMint.opacity(0.3))
            }
            .chartXSelection(value: $hovered)
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine().foregroundStyle(Color.roomyLine)
                    AxisValueLabel {
                        if let bytes = value.as(Double.self) {
                            Text(Format.bytes(Int64(bytes))).font(.caption2).foregroundStyle(Color.roomyMuted)
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisValueLabel {
                        if let text = value.as(String.self) {
                            Text(text).font(.caption2).foregroundStyle(Color.roomyMuted)
                        }
                    }
                }
            }
            .frame(height: 180)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(figures.years.map { "\($0.id), \(Format.bytes($0.bytes))" }.joined(separator: "; "))
        }
        .onChange(of: hovered) { _, value in
            guard let value, value != selected else { return }
            Haptics.tick()
            withAnimation(.roomySnappy) { selected = value }
        }
    }

    /// Short years ("’19") when there are many, so the labels don't crowd.
    private func label(_ year: Int) -> String {
        figures.years.count > 6 ? "’" + String(String(year).suffix(2)) : String(year)
    }

    private var caption: String {
        if let selected, let year = figures.years.first(where: { label($0.id) == selected }) {
            return "\(year.id): \(year.count.formatted()) \(year.count == 1 ? "item" : "items"), \(Format.bytes(year.bytes))"
        }
        guard let biggest = figures.years.max(by: { $0.bytes < $1.bytes }) else { return "" }
        return "Biggest year: \(biggest.id), \(Format.bytes(biggest.bytes))"
    }
}

// MARK: - What Roomy can free

private struct RoomyCanFree: View {
    let open: (Route) -> Void
    @Environment(AppModel.self) private var model

    private var piles: [Pile] {
        PileKind.allCases.compactMap { model.pile($0) }
            .filter { $0.reclaimableBytes > 0 && !$0.itemIds.isEmpty }
            .sorted { $0.reclaimableBytes > $1.reclaimableBytes }
    }

    var body: some View {
        let list = piles
        let largest = Double(list.first?.reclaimableBytes ?? 1)
        StorageSection(title: "Roomy can free",
                       caption: list.isEmpty ? "Nothing to clear right now" : "Up to \(Format.bytes(model.reclaimable)) in all. Tap a pile to clear it.") {
            if !list.isEmpty {
                VStack(spacing: 0) {
                    ForEach(list, id: \.kind) { pile in
                        if pile.kind != list.first?.kind { RowDivider() }
                        Button {
                            open(pile.kind == .similar ? .groups : .pile(pile.kind))
                        } label: {
                            row(pile, share: Double(pile.reclaimableBytes) / max(largest, 1))
                        }
                        .buttonStyle(PressableStyle(haptic: false))
                    }
                }
            }
        }
    }

    private func row(_ pile: Pile, share: Double) -> some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: pile.kind.icon)
                .font(.subheadline).foregroundStyle(Color.roomyLink)
                .frame(width: 34, height: 34)
                .background(Color.roomyAccentSoft, in: RoundedRectangle(cornerRadius: Spacing.cornerSmall, style: .continuous))
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(pile.kind.shortTitle).font(.subheadline.weight(.medium)).foregroundStyle(Color.roomyInk)
                    Spacer(minLength: Spacing.s)
                    Text(Format.bytes(pile.reclaimableBytes)).font(.subheadline).monospacedDigit()
                        .foregroundStyle(Color.roomyInk)
                }
                GeometryReader { geo in
                    Capsule().fill(Color.roomySurface2)
                        .overlay(alignment: .leading) {
                            Capsule().fill(Color.roomyMint).frame(width: max(geo.size.width * share, 4))
                        }
                }
                .frame(height: 4)
                Text("\(pile.itemIds.count.formatted()) \(pile.kind.noun(pile.itemIds.count))\(pile.kind.shrinks ? " to shrink" : "")")
                    .font(.caption).foregroundStyle(Color.roomyMuted)
            }
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Color.roomyTertiary)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pile.kind.title), \(Format.bytes(pile.reclaimableBytes)), \(pile.itemIds.count) \(pile.kind.noun(pile.itemIds.count))")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Freed with Roomy

private struct FreedHistory: View {
    let revealed: Bool
    @Environment(AppModel.self) private var model

    private struct Day: Identifiable {
        let id: Date
        let bytes: Int64
    }

    /// The last 30 days, with empty days left in so the gaps show.
    private var days: [Day] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let byDay = Dictionary(model.freedLog.map { ($0.day, $0.bytes) }, uniquingKeysWith: +)
        return (0..<30).reversed().compactMap { back in
            guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            return Day(id: date, bytes: byDay[AppModel.dayString(date)] ?? 0)
        }
    }

    var body: some View {
        StorageSection(title: "Freed with Roomy", caption: caption) {
            HStack(alignment: .firstTextBaseline) {
                CountUpText(value: revealed ? Double(model.totalFreed) : 0) { Format.bytes(Int64($0)) }
                    .font(.system(size: 30, weight: .semibold).monospacedDigit())
                    .foregroundStyle(model.totalFreed > 0 ? Color.roomyLink : Color.roomyInk)
                Text("so far").font(.subheadline).foregroundStyle(Color.roomyMuted)
            }
            if !model.freedLog.isEmpty {
                Chart(days) { day in
                    BarMark(x: .value("Day", day.id, unit: .day),
                            y: .value("Freed", revealed ? Double(day.bytes) : 0))
                        .cornerRadius(2)
                        .foregroundStyle(Color.roomyMint)
                }
                .chartYAxis(.hidden)
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day, count: 7)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                            .font(.caption2)
                            .foregroundStyle(Color.roomyMuted)
                    }
                }
                .frame(height: 90)
                .accessibilityHidden(true)
            }
        }
    }

    private var caption: String {
        if model.totalFreed == 0 { return "Clear a pile and it shows up here" }
        let thisMonth = days.reduce(Int64(0)) { $0 + $1.bytes }
        return thisMonth > 0 ? "\(Format.bytes(thisMonth)) in the last 30 days" : "Nothing in the last 30 days"
    }
}

// MARK: - Pieces

/// A titled card for one part of the storage view.
private struct StorageSection<Content: View>: View {
    let title: String
    var caption: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                if let caption, !caption.isEmpty {
                    Text(caption).font(.footnote).foregroundStyle(Color.roomyMuted)
                        .contentTransition(.opacity)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            content
        }
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
            .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
    }
}

/// A plain note with an icon, for what iOS doesn't let Roomy see.
private struct StorageNote: View {
    let systemImage: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: Spacing.s) {
            Image(systemName: systemImage).font(.footnote).foregroundStyle(Color.roomyMuted).frame(width: 20)
            Text(text).font(.footnote).foregroundStyle(Color.roomyMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Spacing.xs)
    }
}

/// A number that counts up from where it was to its new value, then stays put.
/// Reduce Motion shows the value straight away.
struct CountUpText: View {
    let value: Double
    var duration: Double = 0.9
    let format: (Double) -> String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var from: Double = 0
    @State private var to: Double = 0
    @State private var start = Date.distantPast
    @State private var running = false

    init(value: Double, duration: Double = 0.9, format: @escaping (Double) -> String) {
        self.value = value
        self.duration = duration
        self.format = format
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !running)) { context in
            Text(format(current(at: context.date)))
        }
        .accessibilityLabel(format(value))
        .onAppear { from = value; to = value }
        .onChange(of: value) { _, new in
            guard !reduceMotion else { from = new; to = new; return }
            from = current(at: Date())
            to = new
            start = Date()
            running = true
        }
        .task(id: to) {
            guard running else { return }
            try? await Task.sleep(for: .seconds(duration))
            running = false
        }
    }

    private func current(at date: Date) -> Double {
        guard running else { return to }
        let t = min(max(date.timeIntervalSince(start) / duration, 0), 1)
        let eased = 1 - pow(1 - t, 3)
        return from + (to - from) * eased
    }
}
