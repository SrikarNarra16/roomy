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
    /// The zoom transition's namespace, from the home screen (iOS 18 and later).
    let zoom: Namespace.ID
    /// Opens a pile or the look-alikes. The sheet closes first.
    let open: (Route) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var figures = LibraryFigures()

    init(zoom: Namespace.ID, open: @escaping (Route) -> Void) {
        self.zoom = zoom
        self.open = open
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    DeviceOverview(figures: figures, revealed: revealed)
                    if figures.itemCount > 0 {
                        LibraryKinds(figures: figures, revealed: revealed, caption: libraryCaption)
                    }
                    if figures.years.count > 1 {
                        LibraryYears(figures: figures, revealed: revealed)
                    }
                    RoomyCanFree(open: openRoute)
                    FreedHistory(revealed: revealed)
                    StorageNote(systemImage: "icloud",
                                text: "iOS doesn't tell apps which photos are only in iCloud. Sizes here are the full originals, so with Optimize \(Device.name) Storage on, your \(Device.name) may hold less than this.")
                    StorageNote(systemImage: "lock",
                                text: "Other apps' sizes are private to iOS, so they're counted together. Settings, General, \(Device.name) Storage lists each app.")
                }
                .padding(.horizontal, Spacing.m)
                .padding(.top, Spacing.s)
                .padding(.bottom, Spacing.xl)
            }
            .scrollIndicators(.hidden)
            .background(Color.roomyCanvas)
            .navigationTitle("Storage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton { dismiss() }
                }
            }
        }
        .zoomDestination("storage", in: zoom)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(28)
        .presentationBackground(Color.roomyCanvas)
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

    /// Each item goes in one kind only, checked in this order: video, screenshot, selfie, burst,
    /// Live Photo, then plain photo. So the kinds add up to the library.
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
            else if result.selfieIds.contains(id) { key = "selfies" }
            else if burstIds.contains(id) { key = "bursts" }
            else if item.isLivePhoto { key = "live" }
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

    /// Theme colours only, so the chart reads in light and dark.
    static func color(_ id: String) -> Color {
        switch id {
        case "photos": .roomyInk
        case "videos": .roomyMint
        case "live": .roomyMint.opacity(0.45)
        case "screenshots": .roomyMuted
        case "selfies": .roomyInk.opacity(0.4)
        default: .roomyTertiary
        }
    }
}

// MARK: - Device

/// The big ring, the three headline figures, and one bar for everything on the device.
private struct DeviceOverview: View {
    let figures: LibraryFigures
    let revealed: Bool
    @Environment(AppModel.self) private var model
    @ScaledMetric(relativeTo: .largeTitle) private var ringSize: CGFloat = 148
    @State private var selected: String?

    private struct Segment: Identifiable {
        let id: String
        let title: String
        let bytes: Int64
        let color: Color
    }

    var body: some View {
        VStack(spacing: Spacing.l) {
            ring
            HStack(spacing: Spacing.s) {
                figure("Used", model.storage.used)
                figure("Free", model.storage.available)
                figure("Total", model.storage.total)
            }
            bar
        }
        .padding(Spacing.m)
        .background(Color.roomySurface, in: RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Spacing.corner, style: .continuous)
            .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
    }

    private var usedFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(max(Double(model.storage.used) / Double(model.storage.total), 0), 1)
    }

    private var reclaimFraction: Double {
        guard model.storage.total > 0 else { return 0 }
        return min(Double(model.reclaimable) / Double(model.storage.total), usedFraction)
    }

    private var ring: some View {
        ZStack {
            StorageRing(used: revealed ? usedFraction : 0, reclaimable: revealed ? reclaimFraction : 0, lineWidth: 14)
            VStack(spacing: 2) {
                CountUpText(value: revealed ? usedFraction * 100 : 0) { "\(Int($0.rounded()))%" }
                    .font(.system(size: 34, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Color.roomyInk)
                Text("used").font(.footnote).foregroundStyle(Color.roomyMuted)
            }
        }
        .frame(width: ringSize, height: ringSize)
        .frame(maxWidth: .infinity)
        .padding(.top, Spacing.s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Int((usedFraction * 100).rounded())) percent of your \(Device.name) storage is used")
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

    /// Photos, what Roomy can free, apps and system, and free space, as one bar across the device.
    private var segments: [Segment] {
        let used = model.storage.used
        let library = min(figures.bytes, used)
        let canFree = min(model.reclaimable, library)
        return [
            Segment(id: "photos", title: model.scanRange.isAllTime ? "Photo library" : "Scanned photos",
                    bytes: library - canFree, color: .roomyInk),
            Segment(id: "free-up", title: "Roomy can free", bytes: canFree, color: .roomyMint),
            Segment(id: "other", title: model.scanRange.isAllTime ? "Apps and system" : "Everything else",
                    bytes: max(used - library, 0), color: .roomyTertiary),
            Segment(id: "free", title: "Free", bytes: model.storage.available, color: .roomySurface2),
        ].filter { $0.bytes > 0 }
    }

    private var bar: some View {
        let parts = segments
        let total = max(Double(parts.reduce(0) { $0 + $1.bytes }), 1)
        return VStack(alignment: .leading, spacing: Spacing.m) {
            GeometryReader { geo in
                let gap: CGFloat = 2
                let width = max(geo.size.width - gap * CGFloat(max(parts.count - 1, 0)), 0)
                HStack(spacing: gap) {
                    ForEach(parts) { part in
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(part.color)
                            .frame(width: segmentWidth(part, in: width, total: total))
                            .opacity(selected == nil || selected == part.id ? 1 : 0.35)
                            .contentShape(Rectangle())
                            .onTapGesture { toggle(part.id) }
                    }
                }
            }
            .frame(height: 22)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            .accessibilityHidden(true)

            VStack(spacing: Spacing.s) {
                ForEach(parts) { part in
                    Button { toggle(part.id) } label: {
                        HStack(spacing: Spacing.s) {
                            Circle().fill(part.color).frame(width: 10, height: 10)
                                .overlay(Circle().strokeBorder(Color.roomyLine, lineWidth: part.id == "free" ? 1 : 0))
                            Text(part.title).foregroundStyle(Color.roomyInk)
                            Spacer(minLength: Spacing.s)
                            Text(percent(part.bytes, of: total)).foregroundStyle(Color.roomyMuted).monospacedDigit()
                            Text(Format.bytes(part.bytes)).foregroundStyle(Color.roomyInk).monospacedDigit()
                                .frame(minWidth: 64, alignment: .trailing)
                        }
                        .font(.subheadline)
                        .opacity(selected == nil || selected == part.id ? 1 : 0.4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(part.title), \(Format.bytes(part.bytes)), \(percent(part.bytes, of: total))")
                }
            }
        }
        .animation(.roomySpring, value: selected)
    }

    /// Before the reveal the bar is all free space; then each part grows to its share.
    private func segmentWidth(_ part: Segment, in width: CGFloat, total: Double) -> CGFloat {
        guard revealed else { return part.id == "free" ? width : 0 }
        return max(width * CGFloat(Double(part.bytes) / total), 3)
    }

    private func toggle(_ id: String) {
        Haptics.tick()
        selected = selected == id ? nil : id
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
    @State private var angle: Double?
    @State private var selected: String?

    var body: some View {
        StorageSection(title: "Photo library", caption: caption) {
            ZStack {
                Chart(figures.kinds) { kind in
                    SectorMark(angle: .value("Size", revealed ? Double(kind.bytes) : 1),
                               innerRadius: .ratio(0.66), angularInset: 1.5)
                        .cornerRadius(3)
                        .foregroundStyle(LibraryFigures.color(kind.id))
                        .opacity(selected == nil || selected == kind.id ? 1 : 0.3)
                }
                .chartLegend(.hidden)
                .chartAngleSelection(value: $angle)
                center
            }
            .frame(height: 210)
            .accessibilityHidden(true)

            VStack(spacing: 0) {
                ForEach(figures.kinds) { kind in
                    if kind.id != figures.kinds.first?.id { RowDivider() }
                    Button { toggle(kind.id) } label: { row(kind) }
                        .buttonStyle(.plain)
                }
            }
        }
        .onChange(of: angle) { _, value in
            guard let value, let id = kind(at: value) else { return }
            if id != selected {
                Haptics.tick()
                withAnimation(.roomySnappy) { selected = id }
            }
        }
    }

    private var center: some View {
        let kind = figures.kinds.first { $0.id == selected }
        return VStack(spacing: 2) {
            Text(kind?.title ?? "In total")
                .font(.footnote).foregroundStyle(Color.roomyMuted)
                .contentTransition(.opacity)
            SizeText(bytes: kind?.bytes ?? figures.bytes, font: .system(size: 26, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.roomyInk)
            Text(items(kind?.count ?? figures.itemCount))
                .font(.caption).foregroundStyle(Color.roomyMuted).monospacedDigit()
                .contentTransition(.numericText(value: Double(kind?.count ?? figures.itemCount)))
        }
        .animation(.roomySnappy, value: selected)
        .allowsHitTesting(false)
    }

    private func row(_ kind: LibraryFigures.Kind) -> some View {
        HStack(spacing: Spacing.s) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(LibraryFigures.color(kind.id))
                .frame(width: 10, height: 10)
            Image(systemName: kind.systemImage)
                .font(.footnote).foregroundStyle(Color.roomyMuted)
                .frame(width: 22)
            Text(kind.title).foregroundStyle(Color.roomyInk)
            Spacer(minLength: Spacing.s)
            Text(kind.count.formatted()).foregroundStyle(Color.roomyMuted).monospacedDigit()
            Text(Format.bytes(kind.bytes)).foregroundStyle(Color.roomyInk).monospacedDigit()
                .frame(minWidth: 64, alignment: .trailing)
        }
        .font(.subheadline)
        .padding(.vertical, 10)
        .opacity(selected == nil || selected == kind.id ? 1 : 0.4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.title), \(items(kind.count)), \(Format.bytes(kind.bytes))")
    }

    private func toggle(_ id: String) {
        Haptics.tick()
        withAnimation(.roomySnappy) { selected = selected == id ? nil : id }
    }

    /// The kind under a point on the ring, from the running total of sizes.
    private func kind(at value: Double) -> String? {
        var running = 0.0
        for kind in figures.kinds {
            running += Double(kind.bytes)
            if value <= running { return kind.id }
        }
        return figures.kinds.last?.id
    }

    private func items(_ count: Int) -> String {
        count == 1 ? "1 item" : "\(count.formatted()) items"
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
