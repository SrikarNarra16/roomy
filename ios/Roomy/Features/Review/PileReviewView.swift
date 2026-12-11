import SwiftUI
import RoomyCore

/// Reviews one pile in batches of at most 50, so it never asks anyone to delete thousands at once.
struct PileReviewView: View {
    @Environment(AppModel.self) private var model
    let kind: PileKind

    @State private var page = 0
    @State private var selected: Set<String> = []
    @State private var autoPicked = false
    @State private var preview: PreviewID?
    @State private var done: FreedSummary?
    @State private var busy = false
    @State private var showPaywall = false
    @State private var errorText: String?

    private static let batch = 50

    private var allIds: [String] { model.pile(kind)?.itemIds ?? [] }
    private var pageIds: [String] { Array(allIds.dropFirst(page * Self.batch).prefix(Self.batch)) }
    private var pageCount: Int { max(1, Int(ceil(Double(allIds.count) / Double(Self.batch)))) }
    private var isSmart: Bool { kind == .blurry || kind == .expiredScreenshots }
    private var shrinks: Bool { kind == .largeVideos || kind == .livePhotos }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text(explainer).font(.subheadline).foregroundStyle(Color.roomyMuted)
                if isSmart && !autoPicked && !model.isPro { FreeLimitNote { showPaywall = true } }
                if kind == .expiredScreenshots { ExpiredLegend(ids: pageIds) }
                grid
                if pageCount > 1 { pager }
            }
            .padding(Spacing.m)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(selected.isSuperset(of: pageIds) && !pageIds.isEmpty ? "Clear" : "Select all") {
                    if selected.isSuperset(of: pageIds) { selected.subtract(pageIds) } else { selected.formUnion(pageIds) }
                }
                .disabled(pageIds.isEmpty)
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar }
        .overlay { if allIds.isEmpty { ContentUnavailableView("All clear", systemImage: "checkmark.circle", description: Text("Nothing left in this pile.")) } }
        .sheet(item: $preview) { MediaPreview(id: $0.id) }
        .sheet(item: $done) { DoneView(freed: $0.bytes, count: $0.count) }
        .sheet(isPresented: $showPaywall) { PaywallView() }
        .alert("Couldn't finish", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorText ?? "") }
        .onAppear(perform: loadPage)
        .onChange(of: page) { _, _ in loadPage() }
    }

    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(pageIds, id: \.self) { id in
                SelectableThumb(id: id, selected: selected.contains(id),
                                onTap: { toggle(id) }, onPreview: { preview = PreviewID(id: id) })
                    .overlay(alignment: .bottomTrailing) {
                        if kind == .largeVideos, let item = model.result.items[id] {
                            Text(Format.bytes(item.bytes)).font(.caption2.weight(.bold)).foregroundStyle(.white)
                                .padding(.horizontal, 6).padding(.vertical, 3)
                                .background(.black.opacity(0.6), in: Capsule()).padding(6)
                        }
                    }
            }
        }
    }

    private var pager: some View {
        HStack {
            Button { page -= 1 } label: { Label("Previous", systemImage: "chevron.left") }.disabled(page == 0)
            Spacer()
            Text("Batch \(page + 1) of \(pageCount)").font(.subheadline).foregroundStyle(Color.roomyMuted)
            Spacer()
            Button { page += 1 } label: { Label("Next", systemImage: "chevron.right").labelStyle(.titleAndIcon) }
                .disabled(page >= pageCount - 1)
        }
        .font(.subheadline.weight(.semibold))
    }

    @ViewBuilder private var bottomBar: some View {
        let marked = selected.intersection(allIds)
        VStack(spacing: 0) {
            if shrinks {
                HStack(spacing: Spacing.s) {
                    SecondaryButton(title: kind == .largeVideos ? "Compress \(marked.count)" : "Keep as stills") {
                        Task { await shrink(Array(marked)) }
                    }
                    .disabled(marked.isEmpty || busy)
                }
                .padding(.horizontal, Spacing.m)
                .padding(.top, Spacing.s)
                .background(.bar)
            }
            ConfirmBar(count: marked.count, bytes: model.bytes(of: marked), busy: busy) {
                Task { await deleteMarked(Array(marked)) }
            }
        }
    }

    // MARK: - Actions

    private func loadPage() {
        selected = []
        autoPicked = isSmart && model.remaining(.smartGroup) > 0
        if autoPicked { selected = Set(pageIds) }
    }

    private func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func deleteMarked(_ ids: [String]) async {
        busy = true
        defer { busy = false }
        guard let freed = await model.delete(ids) else { return }
        if autoPicked { _ = model.consume(.smartGroup) }
        selected = []
        if page >= pageCount { page = max(0, pageCount - 1) } else { loadPage() }
        done = FreedSummary(bytes: freed, count: ids.count)
    }

    private func shrink(_ ids: [String]) async {
        guard model.consume(.compression, count: kind == .largeVideos ? ids.count : 1) else {
            showPaywall = true
            return
        }
        busy = true
        defer { busy = false }
        do {
            var saved: Int64 = 0
            var removed: [String] = []
            if kind == .largeVideos {
                for id in ids {
                    let out = try await MediaTools.compressVideo(id: id, originalBytes: model.result.items[id]?.bytes ?? 0)
                    if out.originalDeleted { removed.append(id); saved += out.savedBytes }
                }
            } else {
                let paired = Dictionary(uniqueKeysWithValues: ids.map { ($0, model.result.items[$0]?.livePhotoVideoBytes ?? 0) })
                let out = try await MediaTools.makeStills(ids: ids, pairedBytes: paired)
                if out.originalDeleted { removed = ids; saved = out.savedBytes }
            }
            guard !removed.isEmpty else { return }
            model.recordReplacement(removed: removed, saved: saved)
            selected = []
            done = FreedSummary(bytes: saved, count: removed.count)
        } catch {
            errorText = error.localizedDescription
        }
    }

    // MARK: - Text

    private var title: String {
        switch kind {
        case .similar: "Look-alikes"
        case .blurry: "Blurry and dark"
        case .screenshots: "Screenshots"
        case .expiredScreenshots: "Expired screenshots"
        case .largeVideos: "Big videos"
        case .livePhotos: "Live Photos"
        }
    }

    private var explainer: String {
        switch kind {
        case .similar: "Sets of nearly identical shots."
        case .blurry: "Shots that are out of focus, shaky or almost black. Tap to unmark any you want to keep. Hold to look closer."
        case .screenshots: "Every screenshot, oldest first. Tap the ones you no longer need."
        case .expiredScreenshots: "Codes, passes, tickets and receipts that are past their use. Tap to unmark any you want to keep."
        case .largeVideos: "Your biggest videos. Compress keeps the video and saves about half the space. Hold to play."
        case .livePhotos: "Keep as stills drops the moving part and keeps the photo, with your edits."
        }
    }
}

struct PreviewID: Identifiable { let id: String }

private struct FreeLimitNote: View {
    let action: () -> Void
    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                Text("You've used today's free smart picks").font(.roomyHeadline)
                Text("You can still pick by hand. Roomy Pro picks for you with no daily limit.")
                    .font(.subheadline).foregroundStyle(Color.roomyMuted)
                Button("See Roomy Pro", action: action).font(.subheadline.weight(.semibold))
            }
        }
    }
}

private struct ExpiredLegend: View {
    @Environment(AppModel.self) private var model
    let ids: [String]
    var body: some View {
        let counts = Dictionary(grouping: ids.compactMap { model.result.screenshotKinds[$0] }, by: { $0 }).mapValues(\.count)
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(ScreenshotRules.Kind.allCases.filter { counts[$0] != nil }, id: \.self) { kind in
                    Text("\(label(kind)) \(counts[kind] ?? 0)")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Color.roomySurface2, in: Capsule())
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func label(_ k: ScreenshotRules.Kind) -> String {
        switch k {
        case .otp: "Codes"
        case .boardingPass: "Boarding passes"
        case .ticket: "Tickets"
        case .delivery: "Deliveries"
        case .qrPayment: "Payments"
        case .receipt: "Receipts"
        case .none: "Other"
        }
    }
}
