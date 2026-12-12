import SwiftUI
import RoomyCore

/// The Sunday tidy: this week's look-alike extras and screenshots in one short pile. The extras come marked,
/// because Roomy keeps the best shot of each set; screenshots wait for a tap, since this week's may still
/// matter. Clearing counts toward the free 1 GB like any delete.
struct TidyView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selected: Set<String> = []
    @State private var picked = false
    @State private var preview: PreviewID?
    @State private var done: FreedSummary?
    @State private var busy = false
    @State private var gate: PendingClear?
    @State private var reminderOff = false

    private var picks: WeeklyTidy.Picks { model.tidyPicks }

    var body: some View {
        let picks = self.picks
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.l) {
                Text("What this week left behind. A couple of minutes now keeps your library from piling up.")
                    .font(.subheadline).foregroundStyle(Color.roomyMuted)
                if !picks.lookAlikes.isEmpty {
                    section("Look-alikes", caption: "Extra shots. Roomy kept the best of each set, so these come marked.",
                            ids: picks.lookAlikes)
                }
                if !picks.screenshots.isEmpty {
                    section("Screenshots", caption: "Tap the ones you're done with.", ids: picks.screenshots)
                }
                reminder
            }
            .padding(Spacing.m)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .roomySpring, value: picks.all)
        }
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("Sunday tidy")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(selected.isSuperset(of: picks.all) && !picks.isEmpty ? "Clear" : "Select all") {
                    Haptics.tick()
                    withAnimation(.roomySnappy) {
                        if selected.isSuperset(of: picks.all) { selected.subtract(picks.all) } else { selected.formUnion(picks.all) }
                    }
                }
                .disabled(picks.isEmpty)
                .keyboardShortcut("a", modifiers: .command)
            }
        }
        .safeAreaInset(edge: .bottom) { if !picks.isEmpty { bottomBar(picks) } }
        .overlay {
            if picks.isEmpty {
                ContentUnavailableView("All tidy", systemImage: "checkmark.circle",
                                       description: Text("Nothing from this week is waiting to be cleared."))
            }
        }
        .sheet(item: $preview) { MediaPreview(id: $0.id) }
        .sheet(item: $done) { DoneView(freed: $0.bytes, count: $0.count) }
        .clearGate($gate)
        .alert("Notifications are off", isPresented: $reminderOff) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("To get the Sunday reminder, allow notifications for Roomy in Settings, then turn it on again.")
        }
        .onAppear(perform: pickLookAlikes)
    }

    private func section(_ title: String, caption: String, ids: [String]) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            SectionHeader(title: title)
            Text(caption).font(.footnote).foregroundStyle(Color.roomyMuted)
            PhotoGrid {
                ForEach(ids, id: \.self) { id in
                    SelectableThumb(id: id, selected: selected.contains(id),
                                    onTap: { toggle(id) }, onPreview: { preview = PreviewID(id: id) })
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                }
            }
        }
    }

    /// The weekly reminder, right where it's useful. The same switch is in Settings.
    private var reminder: some View {
        Card(padding: Spacing.m) {
            Toggle(isOn: Binding(get: { model.tidyReminderOn }, set: { on in
                Haptics.tick()
                Task { if !(await model.setTidyReminder(on)) { reminderOff = true } }
            })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Remind me on Sundays").font(.roomyHeadline).foregroundStyle(Color.roomyInk)
                    Text("A notification at 10 in the morning. Set on your \(Device.name), nothing is sent.")
                        .font(.footnote).foregroundStyle(Color.roomyMuted)
                }
            }
        }
    }

    private func bottomBar(_ picks: WeeklyTidy.Picks) -> some View {
        let marked = Array(selected.intersection(picks.all))
        return ConfirmBar(count: marked.count, bytes: model.bytes(of: marked), busy: busy, freeLeft: model.freeCleaningLeft) {
            let reason = "Clear \(marked.count) from this week and free \(Format.bytes(model.bytes(of: marked)))."
            if let pending = model.requestClear(marked, size: { model.result.items[$0]?.bytes ?? 0 }, reason: reason,
                                                run: { chosen in Task { await delete(chosen) } }) {
                Haptics.tick()
                gate = pending
            }
        }
    }

    private func pickLookAlikes() {
        guard !picked, !picks.isEmpty else { return }
        picked = true
        selected = Set(picks.lookAlikes)
    }

    private func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func delete(_ ids: [String]) async {
        busy = true
        defer { busy = false }
        guard model.mayClear(model.bytes(of: ids)), let freed = await model.delete(ids) else { return }
        selected.subtract(ids)
        done = FreedSummary(bytes: freed, count: ids.count)
    }
}
