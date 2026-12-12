import AVKit
import Photos
import SwiftUI
import RoomyCore

/// Full-screen look at one photo or video before deciding. Videos play, so nothing is deleted unseen.
struct MediaPreview: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var player: AVPlayer?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if let item = model.result.items[id], item.kind == .video {
                    if let player {
                        VideoPlayer(player: player).ignoresSafeArea(edges: .bottom)
                    } else {
                        ProgressView().tint(.white)
                    }
                } else {
                    AssetImage(id: id, contentMode: .fit)
                }
                #if DEBUG
                WhyFlaggedCard(lines: model.explain(id))
                #endif
            }
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if let item = model.result.items[id] {
                        VStack(spacing: 0) {
                            Text(Date(timeIntervalSince1970: TimeInterval(item.createdAt)), style: .date)
                                .font(.subheadline.weight(.semibold))
                            Text(Format.bytes(item.bytes)).font(.caption).foregroundStyle(.secondary)
                        }
                        .foregroundStyle(.white)
                    }
                }
                ToolbarItem(placement: .topBarLeading) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.toggleKeepForever(id)
                    } label: {
                        Label("Keep forever", systemImage: model.keepForever.contains(id) ? "pin.fill" : "pin")
                    }
                    .accessibilityHint("Roomy will never suggest deleting this")
                }
            }
        }
        .task { await loadPlayer() }
        .onDisappear { player?.pause() }
    }

    private func loadPlayer() async {
        guard model.result.items[id]?.kind == .video, let asset = PhotoLibrary.assets(withIds: [id]).first else { return }
        let options = PHVideoRequestOptions()
        options.isNetworkAccessAllowed = true
        options.deliveryMode = .automatic
        let item: AVPlayerItem? = await withCheckedContinuation { cont in
            PHImageManager.default().requestPlayerItem(forVideo: asset, options: options) { item, _ in cont.resume(returning: item) }
        }
        guard let item else { return }
        let p = AVPlayer(playerItem: item)
        player = p
        p.play()
    }
}

#if DEBUG
/// Test builds only: why Roomy suggested this item, with the numbers and limits behind it, so a test on a
/// real phone can say exactly which rule was wrong. Tap to fold it away.
private struct WhyFlaggedCard: View {
    let lines: [String]
    @State private var open = true

    var body: some View {
        VStack {
            Spacer()
            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("Why Roomy suggested this", systemImage: "ladybug")
                        .font(.caption.weight(.semibold))
                    if open {
                        ForEach(lines, id: \.self) { Text($0).font(.caption2.monospaced()) }
                    }
                }
                .foregroundStyle(.white)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding()
                .onTapGesture { open.toggle() }
                .textSelection(.enabled)
            }
        }
    }
}
#endif

/// A square thumbnail. Selected items get a small tick, like Photos. When a pile arrives pre-picked,
/// the items you untick dim so it's clear they're staying.
struct SelectableThumb: View {
    @Environment(AppModel.self) private var model
    let id: String
    let selected: Bool
    var isBest = false
    var dimUnselected = false
    let onTap: () -> Void
    let onPreview: () -> Void

    var body: some View {
        let item = model.result.items[id]
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { AssetImage(id: id) }
            .clipShape(RoundedRectangle(cornerRadius: Spacing.thumbCorner, style: .continuous))
            .overlay {
                if dimUnselected && !selected {
                    RoundedRectangle(cornerRadius: Spacing.thumbCorner, style: .continuous)
                        .fill(Color.roomyCanvas.opacity(0.55))
                }
            }
            .overlay(alignment: .topTrailing) { tick.padding(6) }
            .overlay(alignment: .bottomLeading) {
                HStack(spacing: Spacing.xs) {
                    if isBest { Badge(text: "Best", accent: true) }
                    if item?.kind == .video { Badge(text: duration(item?.durationSec ?? 0), icon: "play.fill") }
                }
                .padding(6)
            }
            .scaleEffect(selected && !dimUnselected ? 0.96 : 1)
            .animation(.roomySnappy, value: selected)
            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: Spacing.thumbCorner, style: .continuous))
            .hoverEffect(.lift)
            .contentShape(Rectangle())
            .onTapGesture { Haptics.tick(); onTap() }
            .onLongPressGesture { Haptics.press(); onPreview() }
            .accessibilityElement()
            .accessibilityLabel(accessibilityText(item))
            .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction(named: "Preview", onPreview)
    }

    @ViewBuilder private var tick: some View {
        if selected {
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.roomyAccentFill, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
                .transition(.scale.combined(with: .opacity))
        } else {
            Circle()
                .stroke(.white.opacity(0.9), lineWidth: 1.5)
                .background(Circle().fill(.black.opacity(0.12)))
                .frame(width: 22, height: 22)
                .shadow(color: .black.opacity(0.25), radius: 2)
        }
    }

    private func duration(_ s: Double) -> String {
        let t = Int(s.rounded())
        return String(format: "%d:%02d", t / 60, t % 60)
    }

    private func accessibilityText(_ item: MediaItem?) -> String {
        guard let item else { return "Item" }
        let kind = item.kind == .video ? "Video" : "Photo"
        let date = Date(timeIntervalSince1970: TimeInterval(item.createdAt)).formatted(date: .abbreviated, time: .omitted)
        return "\(kind), \(date), \(Format.bytes(item.bytes))\(isBest ? ", best shot" : "")\(selected ? ", marked for deletion" : "")"
    }
}

/// A small label on a photo: dark glass by default, the accent for "Best" and plan labels.
struct Badge: View {
    let text: String
    var icon: String?
    var accent = false
    var body: some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).font(.system(size: 8, weight: .bold)) }
            Text(text).font(.caption2.weight(.bold)).monospacedDigit()
        }
        .foregroundStyle(accent ? Color.roomyOnAccent : .white)
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(accent ? Color.roomyAccentFill : Color.black.opacity(0.55), in: Capsule())
    }
}

/// The bar at the bottom of every review: what's marked, how much room it makes, and one delete button.
struct ConfirmBar: View {
    let count: Int
    let bytes: Int64
    var title = "Delete"
    var busy = false
    /// What's left of the free 1 GB, or nil with Pro. Without Pro the caption shows it, and when the selection
    /// is bigger the buttons still work and open the plans.
    var freeLeft: Int64?
    var secondaryTitle: String?
    var secondaryAction: (() -> Void)?
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        // At the largest text sizes the buttons go under the summary instead of squeezing it.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.s))
            : AnyLayout(HStackLayout(spacing: Spacing.s))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(count == 0 ? "Nothing selected" : "\(count) selected")
                    .font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    .contentTransition(.numericText(value: Double(count)))
                Group {
                    if count == 0 {
                        Text("Tap photos to select them")
                    } else if let freeLeft, bytes > freeLeft {
                        if freeLeft > 0 {
                            Text("\(Format.bytes(bytes)) · \(Image(systemName: "lock.fill")) only \(Format.bytes(freeLeft)) of free cleaning left")
                        } else {
                            Text("\(Format.bytes(bytes)) · \(Image(systemName: "lock.fill")) your free \(Format.bytes(FreeAllowance.limit)) is used, Pro clears more")
                        }
                    } else if let freeLeft {
                        Text("\(Format.bytes(bytes)) · \(Format.bytes(freeLeft)) of free cleaning left")
                    } else {
                        Text("\(Format.bytes(bytes)) · kept in Recently Deleted for 30 days")
                    }
                }
                .font(.caption).foregroundStyle(Color.roomyMuted)
                .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.roomySnappy, value: count)

            if let secondaryTitle, let secondaryAction {
                PillButton(title: secondaryTitle, kind: .neutral, action: secondaryAction)
                    .disabled(count == 0 || busy)
            }
            PillButton(title: title, kind: count == 0 ? .neutral : .destructive, action: action)
                .disabled(count == 0 || busy)
                // Command-Delete on an iPad keyboard, like deleting in Photos and Files.
                .keyboardShortcut(.delete, modifiers: .command)
                .overlay { if busy { ProgressView().tint(.white) } }
        }
        .readableWidth()
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s + Spacing.xs)
        .background(.bar)
        .overlay(alignment: .top) { Rectangle().fill(Color.roomyLine).frame(height: 0.5) }
    }
}

/// The moment after a delete: a thin ring closes, a tick lands, and the room you made takes the page.
struct DoneView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let freed: Int64
    let count: Int
    @State private var progress: CGFloat = 0
    @State private var landed = false
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize: CGFloat = 60

    var body: some View {
        // Fills the sheet like a poster, but scrolls when big text or a landscape phone leaves too little height.
        GeometryReader { geo in
            ScrollView {
                content
                    .frame(minHeight: geo.size.height)
                    .readableWidth(Layout.sheetWidth)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .onAppear(perform: play)
    }

    private var content: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            ZStack {
                Circle().stroke(Color.roomySurface2, lineWidth: 3)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color.roomyMint, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "checkmark")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(Color.roomyInk)
                    .scaleEffect(landed ? 1 : 0.5)
                    .opacity(landed ? 1 : 0)
            }
            .frame(width: 84, height: 84)
            .padding(.bottom, Spacing.s)
            .accessibilityHidden(true)

            VStack(spacing: Spacing.s) {
                Text("You made").font(.body).foregroundStyle(Color.roomyMuted)
                SizeText(bytes: freed, font: .system(size: numberSize, weight: .semibold, design: .serif))
                    .foregroundStyle(Color.roomyInk)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text("of room by clearing \(count) \(count == 1 ? "item" : "items")")
                    .font(.body).foregroundStyle(Color.roomyMuted)
                    .multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)

            if model.totalFreed > freed {
                HStack(spacing: Spacing.xs) {
                    Text("Total with Roomy").foregroundStyle(Color.roomyMuted)
                    Text(Format.bytes(model.totalFreed)).foregroundStyle(Color.roomyInk).fontWeight(.semibold)
                }
                .font(.subheadline).monospacedDigit()
                .padding(.horizontal, Spacing.m).frame(minHeight: 36)
                .background(Color.roomySurface, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline))
            }

            if let saving = CloudPlans.saving(usedBytes: model.result.libraryBytes + model.totalFreed, freedBytes: model.totalFreed,
                                              plans: model.cloudPlans) {
                Card {
                    HStack(alignment: .top, spacing: Spacing.m) {
                        IconTile(systemImage: "icloud")
                        Text("Your photos now fit in \(saving.after.name). You were on track for \(saving.before.name).")
                            .font(.subheadline).foregroundStyle(Color.roomyInk)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                }
            }
            Spacer()
            PrimaryButton(title: "Done") { dismiss() }
        }
        .padding(Spacing.l)
    }

    private func play() {
        Haptics.prepare()
        guard !reduceMotion else {
            progress = 1; landed = true
            Haptics.success()
            return
        }
        withAnimation(.easeInOut(duration: 0.7)) { progress = 1 }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7).delay(0.6)) { landed = true }
        // The haptic lands with the tick, not when the screen opens.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            Haptics.success()
        }
    }
}

/// Small helper for showing a done screen after any delete.
struct FreedSummary: Identifiable {
    let id = UUID()
    let bytes: Int64
    let count: Int
}
