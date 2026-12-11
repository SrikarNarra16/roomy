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

/// A square thumbnail with a selection state, a video badge and a "best" badge.
struct SelectableThumb: View {
    @Environment(AppModel.self) private var model
    let id: String
    let selected: Bool
    var isBest = false
    let onTap: () -> Void
    let onPreview: () -> Void
    @AppStorage("haptics") private var hapticsOn = true

    var body: some View {
        let item = model.result.items[id]
        ZStack(alignment: .topTrailing) {
            AssetImage(id: id)
                .aspectRatio(1, contentMode: .fill)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(selected ? Color.roomyCoral : (isBest ? Color.roomyMint : .clear), lineWidth: 3))
                .opacity(selected ? 0.72 : 1)
            Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, selected ? Color.roomyCoral : Color.black.opacity(0.25))
                .padding(6)
        }
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 4) {
                if isBest { Badge(text: "Best", color: .roomyMint) }
                if item?.kind == .video { Badge(text: duration(item?.durationSec ?? 0), color: .black.opacity(0.6), icon: "play.fill") }
            }
            .padding(6)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .onLongPressGesture(perform: onPreview)
        .sensoryFeedback(.selection, trigger: selected) { _, _ in hapticsOn }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText(item))
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(named: "Preview", onPreview)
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

struct Badge: View {
    let text: String
    let color: Color
    var icon: String?
    var body: some View {
        HStack(spacing: 3) {
            if let icon { Image(systemName: icon).font(.system(size: 8, weight: .bold)) }
            Text(text).font(.caption2.weight(.bold))
        }
        .foregroundStyle(color == .roomyMint ? Color.roomyOnMint : .white)
        .padding(.horizontal, 6).padding(.vertical, 3)
        .background(color, in: Capsule())
    }
}

/// The bar at the bottom of every review: how much is marked and one clear delete button.
struct ConfirmBar: View {
    let count: Int
    let bytes: Int64
    var title = "Delete"
    var busy = false
    let action: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            PrimaryButton(title: count == 0 ? "Nothing marked" : "\(title) \(count) · \(Format.bytes(bytes))",
                          systemImage: "trash", tint: count == 0 ? .roomySurface2 : .roomyCoral,
                          foreground: count == 0 ? .roomyMuted : .white, action: action)
                .disabled(count == 0 || busy)
            Text("iPhone asks you to confirm. Deleted items stay in Recently Deleted for 30 days.")
                .font(.caption2).foregroundStyle(Color.roomyMuted).multilineTextAlignment(.center)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.top, Spacing.s)
        .padding(.bottom, Spacing.s)
        .background(.bar)
    }
}

/// The moment after a delete: how much room was made, and what that means for the cloud bill.
struct DoneView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let freed: Int64
    let count: Int
    @State private var burst = false
    @AppStorage("haptics") private var hapticsOn = true

    var body: some View {
        VStack(spacing: Spacing.l) {
            Spacer()
            ZStack {
                ForEach(0..<12, id: \.self) { i in
                    Circle()
                        .fill([Color.roomyMint, .roomySun, .roomySky, .roomyCoral, .roomyGrape][i % 5])
                        .frame(width: 10, height: 10)
                        .offset(x: burst ? cos(Double(i) / 12 * 2 * .pi) * 110 : 0,
                                y: burst ? sin(Double(i) / 12 * 2 * .pi) * 110 : 0)
                        .opacity(burst ? 0 : 1)
                }
                RoomyMark().frame(width: 96).scaleEffect(burst ? 1 : 0.6)
            }
            .frame(height: 240)
            Text("You made").font(.roomyHeadline).foregroundStyle(Color.roomyMuted)
            SizeText(bytes: freed, font: .roomyHero)
            Text("of room by clearing \(count) \(count == 1 ? "item" : "items")")
                .foregroundStyle(Color.roomyMuted)
            if let saving = CloudPlans.saving(usedBytes: model.result.libraryBytes + model.totalFreed, freedBytes: model.totalFreed,
                                              plans: model.cloudPlans) {
                Card {
                    Label("Your photos now fit in \(saving.after.name). You were on track for \(saving.before.name).",
                          systemImage: "icloud")
                        .font(.subheadline)
                }
            }
            Spacer()
            PrimaryButton(title: "Done") { dismiss() }
        }
        .padding(Spacing.l)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .sensoryFeedback(.success, trigger: burst) { _, _ in hapticsOn }
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { burst = true } }
    }
}

/// Small helper for showing a done screen after any delete.
struct FreedSummary: Identifiable {
    let id = UUID()
    let bytes: Int64
    let count: Int
}
