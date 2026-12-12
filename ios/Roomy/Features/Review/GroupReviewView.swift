import SwiftUI
import RoomyCore

/// Look-alike sets, bursts and duplicate videos. Roomy marks the best shot to keep; everything else in the set
/// is marked to delete. Pages hold at most 50 items in total.
struct GroupReviewView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var page = 0
    @State private var selected: Set<String> = []
    @State private var autoGroups: Set<String> = []
    @State private var preview: PreviewID?
    @State private var done: FreedSummary?
    @State private var busy = false
    @State private var showPaywall = false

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
                if autoGroups.count < pageGroups.count && !model.isPro {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Free smart picks used for today").font(.roomyHeadline)
                            Text("Sets without marks are ready for you to pick by hand. Roomy Pro picks every set for you.")
                                .font(.subheadline).foregroundStyle(Color.roomyMuted)
                            Button("See Roomy Pro") { showPaywall = true }.font(.subheadline.weight(.semibold))
                        }
                    }
                }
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
            ConfirmBar(count: selected.count, bytes: model.bytes(of: selected), busy: busy) {
                Task { await deleteMarked() }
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
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .onAppear(perform: loadPage)
        .onChange(of: page) { _, _ in loadPage() }
        .onChange(of: model.result.groups.count) { old, _ in if old == 0 { loadPage() } }
        // Someone who just got Roomy Pro gets every set picked straight away.
        .onChange(of: model.isPro) { old, pro in if pro && !old { loadPage() } }
    }

    private func loadPage() {
        let free = model.remaining(.smartGroup)
        let auto = pageGroups.prefix(free)
        autoGroups = Set(auto.map(\.id))
        selected = Set(auto.flatMap(\.deleteIds))
    }

    private func deleteMarked() async {
        busy = true
        defer { busy = false }
        let ids = Array(selected)
        // Count the sets Roomy picked before deleting, while they're still on the page.
        let used = pageGroups.filter { autoGroups.contains($0.id) }.count
        guard let freed = await model.delete(ids) else { return }
        _ = model.consume(.smartGroup, count: min(used, model.remaining(.smartGroup)))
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
