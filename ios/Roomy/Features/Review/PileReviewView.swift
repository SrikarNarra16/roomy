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
    private var shrinks: Bool { kind.shrinks }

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
        .navigationTitle(kind.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(selected.isSuperset(of: pageIds) && !pageIds.isEmpty ? "Clear" : "Select all") {
                    Haptics.tick()
                    withAnimation(.roomySnappy) {
                        if selected.isSuperset(of: pageIds) { selected.subtract(pageIds) } else { selected.formUnion(pageIds) }
                    }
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
        .onChange(of: model.pile(kind)?.itemIds.count ?? 0) { old, _ in if old == 0 { loadPage() } }
        // Someone who just got Roomy Pro gets the smart picks straight away, unless they've started picking.
        .onChange(of: model.isPro) { old, pro in if pro && !old && isSmart && !autoPicked && selected.isEmpty { loadPage() } }
    }

    private var grid: some View {
        PhotoGrid {
            ForEach(pageIds, id: \.self) { id in
                SelectableThumb(id: id, selected: selected.contains(id), dimUnselected: autoPicked,
                                onTap: { toggle(id) }, onPreview: { preview = PreviewID(id: id) })
                    .overlay(alignment: .bottomTrailing) {
                        if kind == .largeVideos, let item = model.result.items[id] {
                            Badge(text: Format.bytes(item.bytes)).padding(6)
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
        }
        // Deleted photos shrink away and the rest close the gap.
        .animation(.roomySpring, value: pageIds)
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
        .foregroundStyle(Color.roomyLink)
    }

    private var bottomBar: some View {
        let marked = selected.intersection(allIds)
        var shrinkAction: (() -> Void)?
        if shrinks { shrinkAction = { Task { await shrink(Array(marked)) } } }
        return ConfirmBar(count: marked.count, bytes: model.bytes(of: marked), busy: busy,
                          secondaryTitle: shrinks ? (kind == .largeVideos ? "Compress" : "Make stills") : nil,
                          secondaryAction: shrinkAction) {
            Task { await deleteMarked(Array(marked)) }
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
        guard !ids.isEmpty else { return }
        // Videos count one each; a batch of Live Photos counts as one. Check first, charge only for what worked.
        let needed = kind == .largeVideos ? ids.count : 1
        if model.remaining(.compression) < needed {
            if kind == .largeVideos, model.remaining(.compression) > 0 {
                errorText = "You have \(model.remaining(.compression)) free compressions left today. Pick that many videos, or get Roomy Pro for no limit."
            } else {
                showPaywall = true
            }
            return
        }
        busy = true
        defer { busy = false }
        var saved: Int64 = 0
        var removed: [String] = []
        var problems: [String] = []
        if kind == .largeVideos {
            do {
                let (out, skipped) = try await MediaTools.compressVideos(ids.map { (id: $0, bytes: model.result.items[$0]?.bytes ?? 0) })
                removed = out.replacedIds
                saved = out.savedBytes
                problems = skipped
            } catch MediaTools.ToolError.cancelled {
            } catch {
                problems.append(error.localizedDescription)
            }
        } else {
            let paired = Dictionary(uniqueKeysWithValues: ids.map { ($0, model.result.items[$0]?.livePhotoVideoBytes ?? 0) })
            do {
                let out = try await MediaTools.makeStills(ids: ids, pairedBytes: paired)
                removed = out.replacedIds
                saved = out.savedBytes
                if removed.count < ids.count {
                    problems.append("\(ids.count - removed.count) Live Photos weren't downloaded from iCloud yet, so they were left as they are.")
                }
            } catch MediaTools.ToolError.cancelled {
            } catch {
                problems.append(error.localizedDescription)
            }
        }
        if !removed.isEmpty {
            _ = model.consume(.compression, count: kind == .largeVideos ? removed.count : 1)
            model.recordReplacement(removed: removed, saved: saved)
            selected.subtract(removed)
            done = FreedSummary(bytes: saved, count: removed.count)
        }
        if let first = problems.first {
            errorText = problems.count == 1 ? first : "\(problems.count) items couldn't be changed. \(first)"
            Haptics.warning()
        }
    }

    // MARK: - Text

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
            HStack(alignment: .top, spacing: Spacing.m) {
                IconTile(systemImage: "sparkles")
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("You've used today's free smart picks").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    Text("You can still pick by hand. Roomy Pro picks for you with no daily limit.")
                        .font(.subheadline).foregroundStyle(Color.roomyMuted)
                    Button("See Roomy Pro", action: action)
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Color.roomyLink)
                        .padding(.top, Spacing.xs)
                }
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
                        .font(.footnote.weight(.semibold)).foregroundStyle(Color.roomyInk)
                        .padding(.horizontal, 12).frame(minHeight: 32)
                        .background(Color.roomySurface, in: Capsule())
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
