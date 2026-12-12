import AppIntents
import SwiftUI
import WidgetKit

@main
struct RoomyWidgetsBundle: WidgetBundle {
    var body: some Widget {
        RoomWidget()
        MemoriesWidget()
        ScanActivityWidget()
    }
}

// MARK: - Timeline

struct RoomyEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
    let memory: UIImage?
}

/// Reads what the app last shared. The widgets never scan photos themselves.
struct RoomyProvider: TimelineProvider {
    func placeholder(in context: Context) -> RoomyEntry {
        RoomyEntry(date: Date(), snapshot: .preview, memory: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (RoomyEntry) -> Void) {
        completion(entry(isPreview: context.isPreview))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RoomyEntry>) -> Void) {
        // The app refreshes the widgets after every scan. At midnight the On This Day date changes.
        let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86_400))
        completion(Timeline(entries: [entry(isPreview: false)], policy: .after(midnight)))
    }

    private func entry(isPreview: Bool) -> RoomyEntry {
        let snapshot = WidgetSnapshot.load() ?? (isPreview ? .preview : nil)
        let memory = WidgetSnapshot.memoryImageURL.flatMap { UIImage(contentsOfFile: $0.path) }
        return RoomyEntry(date: Date(), snapshot: snapshot, memory: memory)
    }
}

// MARK: - Room you can make

struct RoomWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RoomyRoom", provider: RoomyProvider()) { entry in
            RoomWidgetView(entry: entry)
                .containerBackground(Color.roomySurface, for: .widget)
        }
        .configurationDisplayName("Room to make")
        .description("How much space Roomy can free, your biggest piles, and a button to scan again.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct RoomWidgetView: View {
    let entry: RoomyEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                if family == .systemMedium {
                    HStack(alignment: .top, spacing: 16) {
                        summary(snapshot)
                        piles(snapshot)
                    }
                } else {
                    summary(snapshot)
                }
            } else {
                Empty(icon: "sparkles", text: "Scan to see how much room you can make")
            }
        }
        .widgetURL(RoomyLink.home.url)
    }

    private func summary(_ s: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .center) {
                Text("Roomy").font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(Color.roomyInk)
                Spacer(minLength: 4)
                ScanButton()
            }
            Spacer(minLength: 4)
            if s.reclaimable > 0 {
                Text("You can free up").font(.caption).foregroundStyle(Color.roomyMuted)
                Text(WidgetSnapshot.bytes(s.reclaimable))
                    .font(.system(.title).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Color.roomyInk)
                    .minimumScaleFactor(0.6).lineLimit(1)
            } else {
                Text("Your library is").font(.caption).foregroundStyle(Color.roomyMuted)
                Text("All tidy").font(.system(.title2).weight(.semibold)).foregroundStyle(Color.roomyInk)
            }
            if s.streak > 0 {
                Label("\(s.streak) day streak", systemImage: "flame")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color.roomyMuted)
                    .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func piles(_ s: WidgetSnapshot) -> some View {
        let top = s.piles.filter { $0.count > 0 }.sorted { $0.bytes > $1.bytes }.prefix(3)
        return VStack(alignment: .leading, spacing: 8) {
            if top.isEmpty {
                Spacer()
                Text("Nothing to clean right now").font(.subheadline).foregroundStyle(Color.roomyMuted)
                Spacer()
            } else {
                ForEach(Array(top)) { pile in
                    Button(intent: OpenWidgetPileIntent(slug: pile.slug)) {
                        HStack(spacing: 8) {
                            Image(systemName: pile.icon)
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(Color.roomyMuted)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(pile.title).font(.subheadline)
                                    .foregroundStyle(Color.roomyInk).lineLimit(1)
                                Text("\(pile.count) · \(WidgetSnapshot.bytes(pile.bytes))")
                                    .font(.caption2).foregroundStyle(Color.roomyMuted).monospacedDigit()
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(pile.title), \(pile.count), \(WidgetSnapshot.bytes(pile.bytes))")
                    .accessibilityHint("Opens this pile in Roomy")
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - On this day

struct MemoriesWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RoomyMemories", provider: RoomyProvider()) { entry in
            MemoriesWidgetView(entry: entry)
                .containerBackground(for: .widget) { MemoriesBackground(entry: entry) }
        }
        .configurationDisplayName("On this day")
        .description("Photos from today's date in past years. Tap to swipe through them.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private extension RoomyEntry {
    /// Today's memories, if the app counted them today. Yesterday's count would be wrong after midnight.
    var memoriesToday: Int? {
        guard let s = snapshot, s.onThisDayDay == WidgetSnapshot.today(date) else { return nil }
        return s.onThisDayCount
    }
    var showsPhoto: Bool { (memoriesToday ?? 0) > 0 && memory != nil }
}

struct MemoriesBackground: View {
    let entry: RoomyEntry
    var body: some View {
        if entry.showsPhoto, let memory = entry.memory {
            ZStack {
                Image(uiImage: memory).resizable().scaledToFill()
                LinearGradient(colors: [.black.opacity(0), .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            }
        } else {
            Color.roomySurface
        }
    }
}

struct MemoriesWidgetView: View {
    let entry: RoomyEntry

    var body: some View {
        let onPhoto = entry.showsPhoto
        VStack(alignment: .leading, spacing: 2) {
            Text("Roomy").font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(onPhoto ? .white : Color.roomyInk)
            Spacer(minLength: 4)
            Text("On this day")
                .font(.system(.headline, design: .serif))
                .foregroundStyle(onPhoto ? .white : Color.roomyInk)
            Text(line)
                .font(.caption)
                .foregroundStyle(onPhoto ? .white.opacity(0.9) : Color.roomyMuted)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .widgetURL(RoomyLink.onThisDay.url)
    }

    private var line: String {
        switch entry.memoriesToday {
        case nil: "Open Roomy to see today's photos"
        case 0?: "No photos from today in past years"
        case 1?: "1 photo from past years"
        case let n?: "\(n) photos from past years"
        }
    }
}

/// A round button that opens Roomy and scans again.
private struct ScanButton: View {
    var body: some View {
        Button(intent: ScanNowIntent()) {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color.roomyInk)
                .frame(width: 28, height: 28)
                .background(Color.roomySurface2, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Scan now")
        .accessibilityHint("Opens Roomy and scans your photos")
    }
}

private struct Empty: View {
    let icon: String
    let text: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Roomy").font(.system(.subheadline, design: .serif).weight(.semibold))
                .foregroundStyle(Color.roomyInk)
            Spacer()
            Text(text).font(.subheadline).foregroundStyle(Color.roomyInk)
            Button(intent: ScanNowIntent()) {
                Label("Scan", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.roomyOnAccent)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Color.roomyAccentFill, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}
