import SwiftUI
import RoomyCore

/// Look-alike sets, bursts and duplicate videos. Roomy marks the best shot to keep; everything else in the set
/// is marked to delete. Pages hold at most 50 items in total.
struct GroupReviewView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var page = 0
    @State private var selected: Set<String> = []
    @State private var preview: PreviewID?
    @State private var done: FreedSummary?
    @State private var busy = false
    @State private var gate: PendingClear?

    private static let pageLimit = 50

    /// Groups split into pages of at most 50 items.
    private var pages: [[SimilarGroup]] {
        var out: [[SimilarGroup]] = []
        var current: [SimilarGroup] = []
        var size = 0
        for g in model.result.groups {
            if size + g.ids.count > Self.pageLimit, !current.isEmpty { out.append(current); current = []; size = 0 }
            current.append(g)
            size += g.ids.count
        }
        if !current.isEmpty { out.append(current) }
        return out
    }

    private var pageGroups: [SimilarGroup] {
        let p = pages
        return p.indices.contains(page) ? p[page] : []
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Spacing.m) {
                Text("Roomy keeps the sharpest, best-looking shot in each set and never touches favourites. Tap any photo to change what's kept. Hold to look closer.")
                    .font(.subheadline).foregroundStyle(Color.roomyMuted)
                // One set per row on a phone, two or three side by side on iPad and in landscape.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: sizeClass == .regular ? 360 : 300), spacing: Spacing.m, alignment: .top)],
                          spacing: Spacing.m) {
                    ForEach(pageGroups) { group in
                        GroupCard(group: group, selected: $selected) { preview = PreviewID(id: $0) }
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                }
                .animation(.roomySpring, value: pageGroups.map(\.id))
                if pages.count > 1 {
                    HStack {
                        Button { page -= 1 } label: { Label("Previous", systemImage: "chevron.left") }.disabled(page == 0)
                        Spacer()
                        Text("Page \(page + 1) of \(pages.count)").foregroundStyle(Color.roomyMuted)
                        Spacer()
                        Button { page += 1 } label: { HStack(spacing: 4) { Text("Next"); Image(systemName: "chevron.right") } }
                            .disabled(page >= pages.count - 1)
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            .padding(Spacing.m)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("Look-alikes")
        .navigationBarTitleDisplayMode(.large)
        .safeAreaInset(edge: .bottom) {
            ConfirmBar(count: selected.count, bytes: model.bytes(of: selected), busy: busy, freeLeft: model.freeCleaningLeft) {
                // In page order, so a free clear that only partly fits takes whole sets from the top first.
                let ids = pageGroups.flatMap(\.ids).filter { selected.contains($0) }
                let reason = "Clear \(ids.count) extra \(ids.count == 1 ? "shot" : "shots") and free \(Format.bytes(model.bytes(of: ids)))."
                if let pending = model.requestClear(ids, size: { model.result.items[$0]?.bytes ?? 0 }, reason: reason,
                                                    run: { chosen in Task { await deleteMarked(chosen) } }) {
                    Haptics.tick()
                    gate = pending
                }
            }
        }
        .overlay {
            if model.result.groups.isEmpty {
                if model.isScanning {
                    ProgressView("Finding look-alikes…")
                } else {
                    ContentUnavailableView("No look-alikes", systemImage: "square.on.square",
                                           description: Text("Your library has no sets of near-identical shots right now."))
                }
            }
        }
        .sheet(item: $preview) { MediaPreview(id: $0.id) }
        .sheet(item: $done) { DoneView(freed: $0.bytes, count: $0.count) }
        .clearGate($gate)
        .onAppear(perform: loadPage)
        .onChange(of: page) { _, _ in loadPage() }
        .onChange(of: model.result.groups.count) { old, _ in if old == 0 { loadPage() } }
    }

    /// Roomy marks every extra shot on the page; the best one in each set stays unmarked.
    private func loadPage() {
        selected = Set(pageGroups.flatMap(\.deleteIds))
    }

    private func deleteMarked(_ ids: [String]) async {
        guard model.mayClear(model.bytes(of: ids)) else { return }
        busy = true
        defer { busy = false }
        guard let freed = await model.delete(ids) else { return }
        if page >= pages.count { page = max(0, pages.count - 1) }
        loadPage()
        done = FreedSummary(bytes: freed, count: ids.count)
    }
}

private struct GroupCard: View {
    @Environment(AppModel.self) private var model
    let group: SimilarGroup
    @Binding var selected: Set<String>
    let onPreview: (String) -> Void

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Spacing.s) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(label).font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                        if let first = model.result.items[group.ids[0]] {
                            Text(Date(timeIntervalSince1970: TimeInterval(first.createdAt)).formatted(date: .abbreviated, time: .shortened))
                                .font(.footnote).foregroundStyle(Color.roomyMuted)
                        }
                    }
                    Spacer()
                    Text(Format.bytes(model.bytes(of: selected.intersection(group.ids))))
                        .font(.roomyNumber).foregroundStyle(Color.roomyInk)
                        .contentTransition(.numericText())
                }
                ScrollView(.horizontal) {
                    HStack(spacing: Spacing.xs) {
                        ForEach(group.ids, id: \.self) { id in
                            SelectableThumb(id: id, selected: selected.contains(id), isBest: id == group.keepId,
                                            onTap: { toggle(id) }, onPreview: { onPreview(id) })
                                .frame(width: 104, height: 104)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private var label: String {
        switch group.kind {
        case .photos: "\(group.ids.count) look-alike photos"
        case .videos: "\(group.ids.count) similar videos"
        case .burst: "Burst of \(group.ids.count)"
        }
    }

    private func toggle(_ id: String) {
        if selected.contains(id) {
            selected.remove(id)
        } else {
            // Never let a whole set be deleted by accident: keep at least one.
            let others = group.ids.filter { $0 != id }
            if others.allSatisfy({ selected.contains($0) }) { Haptics.warning(); return }
            selected.insert(id)
        }
    }
}
