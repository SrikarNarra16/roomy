import SwiftUI
import RoomyCore

enum DeckSource: Hashable {
    case onThisDay
    /// A few days either side of today's date, in past years.
    case thisWeek
    case month(year: Int, month: Int)
    case year(Int)
    case selfies

    var title: String {
        switch self {
        case .onThisDay: "On this day"
        case .thisWeek: "This week in past years"
        case .month(let y, let m):
            DateFormatter().monthSymbols[m - 1] + " " + String(y)
        case .year(let y): String(y)
        case .selfies: "Selfies"
        }
    }

    /// Items for this deck, oldest first so it reads like a story.
    func ids(in result: ScanResult, now: Date = Date(), calendar: Calendar = .current) -> [String] {
        let today = calendar.dateComponents([.month, .day, .year], from: now)
        let picked = result.orderedIds.filter { id in
            guard let m = result.items[id], !m.isProtected else { return false }
            let date = Date(timeIntervalSince1970: TimeInterval(m.createdAt))
            let c = calendar.dateComponents([.year, .month, .day], from: date)
            switch self {
            case .onThisDay: return c.month == today.month && c.day == today.day && c.year != today.year
            case .thisWeek: return Self.isNearToday(date, now: now, calendar: calendar)
            case .month(let y, let mo): return c.year == y && c.month == mo
            case .year(let y): return c.year == y
            case .selfies: return result.selfieIds.contains(id)
            }
        }
        return picked.reversed()
    }

    /// True for a photo taken within `days` of today's date in an earlier year, including across New Year
    /// (30 December is near 2 January). Photos from the last 300 days never count, so this is always a memory.
    static func isNearToday(_ date: Date, now: Date, calendar: Calendar, days: Int = 3) -> Bool {
        guard let cutoff = calendar.date(byAdding: .day, value: -300, to: now), date < cutoff else { return false }
        let today = calendar.dateComponents([.month, .day], from: now)
        let day = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: date)
        for y in [year - 1, year, year + 1] {
            guard let anniversary = calendar.date(from: DateComponents(year: y, month: today.month, day: today.day)),
                  let gap = calendar.dateComponents([.day], from: day, to: anniversary).day else { continue }
            if abs(gap) <= days { return true }
        }
        return false
    }
}

/// What the home screen's memories card shows. Today's date in past years comes first. On a day with none,
/// it falls back to the nearest thing, so the card is rarely empty: this week in past years, then this month
/// in the most recent past year that has photos from it, then the most recent earlier month with photos.
/// Nil when every photo is from this month, which leaves nothing to look back on yet.
struct HomeMemory: Equatable {
    let source: DeckSource
    /// The small line over the count, like "On this day" or "A year ago this month".
    let kicker: String
    let ids: [String]

    var title: String { ids.count == 1 ? "1 memory" : "\(ids.count.formatted()) memories" }

    static func pick(in result: ScanResult, now: Date = Date(), calendar: Calendar = .current) -> HomeMemory? {
        for source in [DeckSource.onThisDay, .thisWeek] {
            let ids = source.ids(in: result, now: now, calendar: calendar)
            if !ids.isEmpty { return HomeMemory(source: source, kicker: source.title, ids: ids) }
        }

        // Months that have photos, as year * 12 + month so they sort in time.
        let today = calendar.dateComponents([.year, .month], from: now)
        guard let thisYear = today.year, let thisMonth = today.month else { return nil }
        var months = Set<Int>()
        for m in result.items.values where !m.isProtected {
            let c = calendar.dateComponents([.year, .month], from: Date(timeIntervalSince1970: TimeInterval(m.createdAt)))
            if let y = c.year, let mo = c.month { months.insert(y * 12 + mo) }
        }
        let current = thisYear * 12 + thisMonth

        func memory(_ key: Int, kicker: (Int, Int) -> String) -> HomeMemory? {
            let y = (key - 1) / 12, mo = (key - 1) % 12 + 1
            let source = DeckSource.month(year: y, month: mo)
            let ids = source.ids(in: result, now: now, calendar: calendar)
            return ids.isEmpty ? nil : HomeMemory(source: source, kicker: kicker(y, mo), ids: ids)
        }

        if let key = months.filter({ $0 < current && ($0 - 1) % 12 + 1 == thisMonth }).max(),
           let found = memory(key, kicker: { y, _ in y == thisYear - 1 ? "A year ago this month" : "This month in \(y)" }) {
            return found
        }
        if let key = months.filter({ $0 < current }).max(),
           let found = memory(key, kicker: { y, mo in DeckSource.month(year: y, month: mo).title }) {
            return found
        }
        return nil
    }
}

/// The swipe deck: left to delete, right to keep, up to favourite. Nothing is deleted until the review step.
struct DeckView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let source: DeckSource

    private enum Decision { case delete, keep, favorite }

    @State private var queue: [String] = []
    @State private var index = 0
    @State private var marked: [String] = []
    /// What was decided, in order, and whether the photo was a favourite before, so undo can put it back.
    @State private var history: [(id: String, decision: Decision, wasFavorite: Bool)] = []
    @State private var drag: CGSize = .zero
    @State private var showReview = false
    @State private var preview: PreviewID?
    @State private var done: FreedSummary?
    @State private var armed: Decision?
    /// True while a card flies away, so a second tap can't decide the same card twice.
    @State private var deciding = false

    var body: some View {
        VStack(spacing: Spacing.m) {
            header
            ZStack {
                if index >= queue.count {
                    finished
                } else {
                    ForEach(Array(Array(queue.enumerated()).filter { $0.offset >= index && $0.offset < index + 3 }.reversed()), id: \.element) { pair in
                        card(pair.element, depth: pair.offset - index)
                    }
                }
            }
            // A hand-sized card on iPad and in landscape, centred, rather than one stretched across the window.
            .frame(maxWidth: Layout.deckWidth, maxHeight: .infinity)
            .frame(maxWidth: .infinity)
            controls
        }
        .padding(Spacing.m)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle(source.title)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            if !marked.isEmpty {
                PrimaryButton(title: "Review \(marked.count) marked · \(Format.bytes(model.bytes(of: marked)))") { showReview = true }
                    .readableWidth(Layout.sheetWidth)
                    .padding(.horizontal, Spacing.m).padding(.bottom, Spacing.s)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.roomySpring, value: marked.count)
        .sheet(isPresented: $showReview) {
            MarkedReview(ids: $marked) { freed, count in
                // Deleted photos can't come back as cards, so undo starts again from here.
                history = []
                done = FreedSummary(bytes: freed, count: count)
            }
        }
        .sheet(item: $preview) { MediaPreview(id: $0.id) }
        .sheet(item: $done) { DoneView(freed: $0.bytes, count: $0.count) }
        .onAppear { if queue.isEmpty { queue = source.ids(in: model.result) } }
        // Opened from a widget or Siri before the first scan finished: fill the deck once photos arrive.
        .onChange(of: model.result.orderedIds.count) { _, _ in
            if queue.isEmpty && index == 0 { queue = source.ids(in: model.result) }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        HStack {
            Text(queue.isEmpty ? "" : "\(min(index + 1, queue.count)) of \(queue.count)")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Color.roomyMuted).monospacedDigit()
                .contentTransition(.numericText())
                .animation(.roomySnappy, value: index)
            Spacer()
            if let id = queue[safe: index], let item = model.result.items[id] {
                Text(Date(timeIntervalSince1970: TimeInterval(item.createdAt)).formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline).foregroundStyle(Color.roomyMuted)
            }
        }
        .frame(maxWidth: Layout.deckWidth)
        .frame(maxWidth: .infinity)
    }

    private func card(_ id: String, depth: Int) -> some View {
        let isTop = depth == 0
        let offset = isTop ? drag : .zero
        // Cards behind the top one rise a little as you drag, so the deck feels like it has weight.
        let lift = isTop ? 0 : dragProgress
        let level = max(0, CGFloat(depth) - lift)
        return ZStack(alignment: .topLeading) {
            AssetImage(id: id)
                .clipShape(RoundedRectangle(cornerRadius: Spacing.corner + 4, style: .continuous))
                .shadow(color: .black.opacity(depth == 0 ? 0.10 : 0.04), radius: 18, y: 8)
            if isTop {
                stamp("Delete", icon: "trash.fill", style: .delete, opacity: Double(-drag.width / 100))
                    .padding(Spacing.m)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                stamp("Keep", icon: "checkmark", style: .keep, opacity: Double(drag.width / 100))
                    .padding(Spacing.m)
                stamp("Favourite", icon: "heart.fill", style: .favourite, opacity: Double(-drag.height / 110))
                    .padding(.top, Spacing.m)
                    .frame(maxWidth: .infinity)
            }
            if model.result.items[id]?.kind == .video {
                Image(systemName: "play.fill")
                    .font(.system(size: 22, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(.black.opacity(0.45), in: Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .scaleEffect(1 - level * 0.05)
        .offset(x: offset.width, y: offset.height + level * 14)
        .rotationEffect(.degrees(reduceMotion ? 0 : Double(offset.width / 22)))
        .allowsHitTesting(isTop)
        .gesture(dragGesture)
        .onTapGesture { preview = PreviewID(id: id) }
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel(id))
        .accessibilityHint("Swipe left to mark for deletion, right to keep, up to favourite")
        .accessibilityActions {
            Button("Delete") { decide(.delete) }
            Button("Keep") { decide(.keep) }
            Button("Favourite") { decide(.favorite) }
        }
    }

    private enum StampStyle { case delete, keep, favourite }

    /// A calm label that fades in as you drag, in place of a loud rubber stamp.
    private func stamp(_ text: String, icon: String, style: StampStyle, opacity: Double) -> some View {
        let fill: Color = switch style {
        case .delete: .black.opacity(0.7)
        case .keep: .roomyAccentFill
        case .favourite: .white
        }
        let foreground: Color = switch style {
        case .delete: .white
        case .keep: .roomyOnAccent
        case .favourite: .roomyAccentFill
        }
        return Label(text, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.m)
            .frame(minHeight: 40)
            .background(fill, in: Capsule())
            .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
            .scaleEffect(0.9 + 0.1 * max(0, min(1, opacity)))
            .opacity(max(0, min(1, opacity)))
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if drag == .zero { Haptics.prepare() }
                withAnimation(.interactiveSpring(response: 0.25, dampingFraction: 0.86)) { drag = value.translation }
                let now = Self.decision(for: value.translation)
                if now != armed {
                    if now != nil { Haptics.snap() }
                    armed = now
                }
            }
            .onEnded { value in
                armed = nil
                let t = value.translation, v = value.predictedEndTranslation
                if let pick = Self.decision(for: t) { decide(pick) }
                else if v.width < -280 { decide(.delete) }
                else if v.width > 280 { decide(.keep) }
                else if v.height < -320 { decide(.favorite) }
                else { withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) { drag = .zero } }
            }
    }

    /// The choice a drag has reached, so a haptic can mark the moment it crosses the line.
    private static func decision(for t: CGSize) -> Decision? {
        if t.width < -110 { return .delete }
        if t.width > 110 { return .keep }
        if t.height < -130 { return .favorite }
        return nil
    }

    /// How far the top card has been dragged towards a decision, from 0 to 1.
    private var dragProgress: CGFloat {
        min(1, max(abs(drag.width) / 110, -drag.height / 130, 0))
    }

    private var controls: some View {
        HStack(spacing: Spacing.l) {
            // With a keyboard: left arrow deletes, right arrow keeps, up arrow favourites, Command-Z undoes.
            RoundButton(icon: "arrow.uturn.backward", tint: .roomyMuted, size: 48, label: "Undo") { undo() }
                .disabled(history.isEmpty)
                .keyboardShortcut("z", modifiers: .command)
            RoundButton(icon: "xmark", tint: .roomyInk, size: 64, label: "Delete") { decide(.delete) }
                .keyboardShortcut(.leftArrow, modifiers: [])
            RoundButton(icon: "heart", tint: .roomyInk, size: 48, label: "Favourite") { decide(.favorite) }
                .keyboardShortcut(.upArrow, modifiers: [])
            RoundButton(icon: "checkmark", tint: .roomyOnButton, size: 64, filled: true, label: "Keep") { decide(.keep) }
                .keyboardShortcut(.rightArrow, modifiers: [])
        }
        .disabled(index >= queue.count)
        .opacity(index >= queue.count ? 0.4 : 1)
        .frame(maxWidth: .infinity)
    }

    private var finished: some View {
        VStack(spacing: Spacing.m) {
            IconTile(systemImage: queue.isEmpty ? "photo.on.rectangle.angled" : "checkmark", size: 56)
            Text(queue.isEmpty ? "Nothing here yet" : "That's the whole deck")
                .font(.roomyEditorialTitle).foregroundStyle(Color.roomyInk)
                .multilineTextAlignment(.center)
            Text(queue.isEmpty
                 ? (source == .onThisDay ? "No photos from this day in past years. Try the Time Machine." : "No photos to show here.")
                 : (marked.isEmpty ? "You kept everything. Nice." : "Review what you marked to make the room."))
                .foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
        }
        .padding()
    }

    // MARK: - Logic

    private func decide(_ decision: Decision) {
        guard !deciding, let id = queue[safe: index] else { return }
        deciding = true
        // Far enough to leave the widest iPad window, not only a phone screen.
        let fly: CGSize = switch decision {
        case .delete: CGSize(width: -1600, height: drag.height)
        case .keep: CGSize(width: 1600, height: drag.height)
        case .favorite: CGSize(width: 0, height: -1600)
        }
        withAnimation(.easeOut(duration: reduceMotion ? 0.01 : 0.22)) { drag = fly }
        history.append((id, decision, model.result.items[id]?.isFavorite ?? false))
        if decision == .delete { marked.append(id) }
        if decision == .favorite { Task { await model.favorite(id) } }
        switch decision {
        case .delete: Haptics.commit()
        case .keep: Haptics.tick()
        case .favorite: Haptics.press()
        }
        model.noteReviewed()
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0.02 : 0.2)) {
            index += 1
            drag = .zero
            deciding = false
        }
    }

    private func undo() {
        guard !deciding, let last = history.popLast() else { return }
        if last.decision == .delete { marked.removeAll { $0 == last.id } }
        if last.decision == .favorite, !last.wasFavorite { Task { await model.unfavorite(last.id) } }
        model.noteUnreviewed()
        withAnimation(.roomySpring) { index = max(0, index - 1) }
    }

    private func accessibilityLabel(_ id: String) -> String {
        guard let item = model.result.items[id] else { return "Photo" }
        let date = Date(timeIntervalSince1970: TimeInterval(item.createdAt)).formatted(date: .long, time: .omitted)
        return "\(item.kind == .video ? "Video" : "Photo") from \(date), \(Format.bytes(item.bytes))"
    }
}

/// The grid of everything marked in the deck, with one confirm.
private struct MarkedReview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Binding var ids: [String]
    let onDeleted: (Int64, Int) -> Void
    @State private var selected: Set<String> = []
    @State private var busy = false
    @State private var gate: PendingClear?

    var body: some View {
        NavigationStack {
            ScrollView {
                PhotoGrid {
                    ForEach(ids, id: \.self) { id in
                        SelectableThumb(id: id, selected: selected.contains(id), dimUnselected: true, onTap: {
                            if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
                        }, onPreview: {})
                    }
                }
                .padding(Spacing.m)
            }
            .background(Color.roomyCanvas.ignoresSafeArea())
            .navigationTitle("Marked to delete")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarLeading) { Button("Back") { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                ConfirmBar(count: selected.count, bytes: model.bytes(of: selected), busy: busy, freeLeft: model.freeCleaningLeft) {
                    let chosen = ids.filter { selected.contains($0) }
                    let reason = "Clear the \(chosen.count) \(chosen.count == 1 ? "photo" : "photos") you marked and free \(Format.bytes(model.bytes(of: chosen)))."
                    if let pending = model.requestClear(chosen, size: { model.result.items[$0]?.bytes ?? 0 }, reason: reason,
                                                        run: { clear($0) }) {
                        Haptics.tick()
                        gate = pending
                    }
                }
            }
        }
        .clearGate($gate)
        .onAppear { selected = Set(ids) }
    }

    private func clear(_ chosen: [String]) {
        guard model.mayClear(model.bytes(of: chosen)) else { return }
        Task {
            busy = true
            if let freed = await model.delete(chosen) {
                ids.removeAll { chosen.contains($0) }
                selected.subtract(chosen)
                dismiss()
                onDeleted(freed, chosen.count)
            }
            busy = false
        }
    }
}

struct RoundButton: View {
    let icon: String
    let tint: Color
    var size: CGFloat = 60
    var filled = false
    let label: String
    let action: () -> Void
    @Environment(\.isEnabled) private var isEnabled
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: size * 0.34, weight: .semibold))
                .foregroundStyle(isEnabled ? tint : Color.roomyTertiary)
                .frame(width: size, height: size)
                .background(filled ? Color.roomyButton : Color.roomySurface, in: Circle())
                .overlay(Circle().strokeBorder(filled ? .clear : Color.roomyLine, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

/// Pick a month or year for the Time Machine deck.
struct MonthPickerView: View {
    @Environment(AppModel.self) private var model
    let onPick: (DeckSource) -> Void

    private struct MonthRow: Identifiable, Hashable { let year: Int; let month: Int; let count: Int; var id: String { "\(year)-\(month)" } }

    private var rows: [Int: [MonthRow]] {
        let cal = Calendar.current
        var counts: [String: (Int, Int, Int)] = [:]
        for id in model.result.orderedIds {
            guard let m = model.result.items[id] else { continue }
            let c = cal.dateComponents([.year, .month], from: Date(timeIntervalSince1970: TimeInterval(m.createdAt)))
            guard let y = c.year, let mo = c.month else { continue }
            let key = "\(y)-\(mo)"
            counts[key] = (y, mo, (counts[key]?.2 ?? 0) + 1)
        }
        let all = counts.values.map { MonthRow(year: $0.0, month: $0.1, count: $0.2) }
        return Dictionary(grouping: all, by: \.year).mapValues { $0.sorted { $0.month > $1.month } }
    }

    var body: some View {
        let data = rows
        List {
            if !model.scanRange.isAllTime {
                Text("Showing photos from \(model.scanRange.phrase()). Pick All time on the home screen to see every month.")
                    .font(.footnote).foregroundStyle(Color.roomyMuted)
            }
            Button { onPick(.selfies) } label: {
                Label { Text("Selfies").foregroundStyle(Color.roomyInk) } icon: { Image(systemName: "person.crop.square").foregroundStyle(Color.roomyMuted) }
            }
            ForEach(data.keys.sorted(by: >), id: \.self) { year in
                Section {
                    Button("All of \(String(year))") { onPick(.year(year)) }
                        .fontWeight(.semibold).foregroundStyle(Color.roomyLink)
                    ForEach(data[year] ?? []) { row in
                        Button { onPick(.month(year: row.year, month: row.month)) } label: {
                            HStack {
                                Text(DateFormatter().monthSymbols[row.month - 1]).foregroundStyle(Color.roomyInk)
                                Spacer()
                                Text("\(row.count)").foregroundStyle(Color.roomyMuted).monospacedDigit()
                            }
                        }
                    }
                } header: { Text(String(year)) }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("Time Machine")
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
