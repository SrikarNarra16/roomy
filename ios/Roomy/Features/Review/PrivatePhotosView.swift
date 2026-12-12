import SwiftUI
import RoomyCore

/// Photos of ID documents and cards the scan found on the phone, offered for the Hidden album.
/// Thumbnails stay blurred until the person asks to see them. Nothing is deleted and nothing leaves the
/// phone: moving to Hidden is free and doesn't count against the free 1 GB, because it frees no room.
struct PrivatePhotosView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selected: Set<String> = []
    @State private var picked = false
    @State private var revealed = false
    @State private var preview: PreviewID?
    @State private var busy = false
    @State private var hiddenCount: Int?
    @State private var failed = false

    private var ids: [String] { model.privateIds }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.m) {
                Text("Roomy read these on your phone and they look like ID documents or cards. Move them to the Hidden album, which Photos locks with Face ID. Nothing is deleted, and nothing leaves your phone.")
                    .font(.subheadline).foregroundStyle(Color.roomyMuted)
                PhotoGrid {
                    ForEach(ids, id: \.self) { id in
                        PrivateThumb(id: id, kind: model.privateKind(id), selected: selected.contains(id),
                                     revealed: revealed, onTap: { toggle(id) }, onPreview: { preview = PreviewID(id: id) })
                            .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                }
                .animation(reduceMotion ? .easeOut(duration: 0.15) : .roomySpring, value: ids)
            }
            .padding(Spacing.m)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("Private photos")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Haptics.tick()
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { revealed.toggle() }
                } label: {
                    Label(revealed ? "Blur" : "Show", systemImage: revealed ? "eye.slash" : "eye")
                }
                .disabled(ids.isEmpty)
                .accessibilityHint(revealed ? "Blurs the photos again" : "Shows the photos unblurred")
            }
        }
        .safeAreaInset(edge: .bottom) { if !ids.isEmpty { bottomBar } }
        .overlay {
            if ids.isEmpty {
                ContentUnavailableView("Nothing private found", systemImage: "lock.shield",
                                       description: Text("Roomy found no photos of ID documents or cards in what it scanned."))
            }
        }
        .sheet(item: $preview) { MediaPreview(id: $0.id) }
        .alert(hiddenTitle, isPresented: Binding(get: { hiddenCount != nil }, set: { if !$0 { hiddenCount = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("You'll find them in Photos under Utilities, then Hidden. Open it with Face ID to see them.")
        }
        .alert("Couldn't move them", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Photos didn't let Roomy hide these. Check that Roomy can access all your photos in Settings, then try again.")
        }
        .onAppear(perform: pickAll)
        .onChange(of: ids.count) { old, new in if old == 0, new > 0 { pickAll() } }
    }

    private var hiddenTitle: String {
        let n = hiddenCount ?? 0
        return "Moved \(n) \(n == 1 ? "photo" : "photos") to Hidden"
    }

    private var bottomBar: some View {
        let marked = selected.intersection(ids)
        return VStack(spacing: Spacing.s) {
            PrimaryButton(title: marked.isEmpty ? "Move to Hidden" : "Move \(marked.count) to Hidden",
                          systemImage: "eye.slash") {
                Task { await hide(Array(marked)) }
            }
            .disabled(marked.isEmpty || busy)
            .overlay { if busy { ProgressView() } }
            SecondaryButton(title: "Not private") {
                Haptics.tick()
                let keep = Array(marked)
                withAnimation(reduceMotion ? nil : .roomySnappy) {
                    model.markNotPrivate(keep)
                    selected.subtract(keep)
                }
            }
            .disabled(marked.isEmpty || busy)
            Text("Free, and doesn't use your free cleaning.")
                .font(.caption).foregroundStyle(Color.roomyMuted)
        }
        .readableWidth()
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s + Spacing.xs)
        .background(.bar)
        .overlay(alignment: .top) { Rectangle().fill(Color.roomyLine).frame(height: Spacing.hairline) }
    }

    private func pickAll() {
        guard !picked, !ids.isEmpty else { return }
        picked = true
        selected = Set(ids)
    }

    private func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func hide(_ chosen: [String]) async {
        guard !chosen.isEmpty else { return }
        Haptics.press()
        busy = true
        defer { busy = false }
        let count = await model.hide(chosen)
        if count > 0 {
            Haptics.success()
            selected.subtract(chosen)
            hiddenCount = count
        } else {
            Haptics.warning()
            failed = true
        }
    }
}

/// One photo in the private list: blurred unless shown, with what kind of document it looks like.
private struct PrivateThumb: View {
    @Environment(AppModel.self) private var model
    let id: String
    let kind: PrivateDocs.Kind
    let selected: Bool
    let revealed: Bool
    let onTap: () -> Void
    let onPreview: () -> Void

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { AssetImage(id: id).blur(radius: revealed ? 0 : 14, opaque: true) }
            .clipShape(RoundedRectangle(cornerRadius: Spacing.thumbCorner, style: .continuous))
            .overlay(alignment: .topTrailing) { tick.padding(6) }
            .overlay(alignment: .bottomLeading) {
                Badge(text: PrivateDocs.label(kind), icon: "lock.fill").padding(6)
            }
            .scaleEffect(selected ? 0.96 : 1)
            .animation(.roomySnappy, value: selected)
            .contentShape(.hoverEffect, RoundedRectangle(cornerRadius: Spacing.thumbCorner, style: .continuous))
            .hoverEffect(.lift)
            .contentShape(Rectangle())
            .onTapGesture { Haptics.tick(); onTap() }
            .onLongPressGesture { Haptics.press(); onPreview() }
            .accessibilityElement()
            .accessibilityLabel(label)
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

    private var label: String {
        let date = model.result.items[id].map {
            Date(timeIntervalSince1970: TimeInterval($0.createdAt)).formatted(date: .abbreviated, time: .omitted)
        } ?? ""
        return "\(PrivateDocs.label(kind)) photo, \(date)\(selected ? ", marked to hide" : "")"
    }
}
