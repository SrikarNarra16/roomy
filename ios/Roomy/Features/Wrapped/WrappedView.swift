import SwiftUI
import RoomyCore

/// "Your year in photos": a short story of cards, built on the phone. Share cards hold numbers, never photos.
struct WrappedView: View {
    @Environment(AppModel.self) private var model
    @State private var page = 0
    @State private var shareImage: Image?
    /// Built once per library change, not on every swipe, so a big library stays smooth.
    @State private var cards: [WrappedCardModel] = []

    private var year: Int { Calendar.current.component(.year, from: Date()) }

    private var recap: Recap {
        RecapBuilder.build(model.result.orderedIds.compactMap { model.result.items[$0] }, year: year,
                           timeZone: .current, bytesFreed: model.totalFreed, frontCameraIds: model.result.selfieIds)
    }

    var body: some View {
        VStack(spacing: Spacing.m) {
            TabView(selection: $page) {
                ForEach(cards.indices, id: \.self) { i in
                    // The same tall shape as the shared picture, centred on iPad and in landscape.
                    WrappedCard(card: cards[i])
                        .aspectRatio(9.0 / 16.0, contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.horizontal, Spacing.m)
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            PageDots(count: cards.count, current: page)
            if !model.scanRange.coversYear(year) {
                // The recap only counts what was scanned, so say so when that isn't the whole year.
                Text("Counts photos from \(model.scanRange.phrase()) only. Pick All time on the home screen for your whole year.")
                    .font(.footnote).foregroundStyle(Color.roomyMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .readableWidth(Layout.sheetWidth)
                    .padding(.horizontal, Spacing.m)
            }
            if let shareImage {
                ShareLink(item: shareImage, preview: SharePreview("My \(String(year)) in photos", image: shareImage)) {
                    Label("Share this card", systemImage: "square.and.arrow.up")
                        .font(.roomyHeadline).frame(maxWidth: .infinity, minHeight: Spacing.buttonHeight)
                        .foregroundStyle(Color.roomyOnButton)
                        .background(Color.roomyButton, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                .readableWidth(Layout.sheetWidth)
                .padding(.horizontal, Spacing.m)
            }
        }
        .padding(.bottom, Spacing.m)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("Your \(String(year))")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: "\(model.result.orderedIds.count)-\(model.totalFreed)-\(model.scanRange.title())") {
            cards = makeCards(recap)
            if page >= cards.count { page = 0 }
            render(cards)
        }
        .onChange(of: page) { _, _ in render(cards) }
    }

    private func render(_ cards: [WrappedCardModel]) {
        guard cards.indices.contains(page) else { return }
        let renderer = ImageRenderer(content: WrappedCard(card: cards[page], forSharing: true).frame(width: 360, height: 640))
        renderer.scale = 3
        if let ui = renderer.uiImage { shareImage = Image(uiImage: ui) }
    }

    private func makeCards(_ r: Recap) -> [WrappedCardModel] {
        let months = DateFormatter().monthSymbols ?? []
        var cards = [
            WrappedCardModel(kicker: "Your \(String(year)) in photos", big: "\(r.photos + r.videos)",
                             line: "photos and videos saved this year", style: .forest),
        ]
        if let day = r.busiestDay, let date = ISO8601DateFormatter.dayOnly.date(from: day) {
            cards.append(WrappedCardModel(kicker: "Your busiest day", big: date.formatted(.dateTime.day().month(.wide)),
                                          line: "\(r.busiestDayCount) shots in a single day", style: .paper))
        }
        if let top = r.topMonths.first, months.indices.contains(top - 1) {
            cards.append(WrappedCardModel(kicker: "Your biggest month", big: months[top - 1],
                                          line: "when your camera worked hardest", style: .ink))
        }
        if r.placesVisited > 0 {
            cards.append(WrappedCardModel(kicker: "Places", big: "\(r.placesVisited)",
                                          line: "different places in your photos", style: .forest))
        }
        cards.append(WrappedCardModel(kicker: "Selfies and screenshots", big: "\(r.selfiesOrFrontCamera) · \(r.screenshots)",
                                      line: "selfies · screenshots", style: .paper))
        cards.append(WrappedCardModel(kicker: "Room made with Roomy", big: Format.bytes(r.bytesFreed),
                                      line: r.bytesFreed > 0 ? "freed up for new memories" : "your first clean-up is waiting",
                                      style: .ink))
        return cards
    }
}

/// Wrapped cards are printed posters: one flat colour each, set in New York, with the mark at the foot.
/// The three colours alternate so a swipe always lands on a change. Text on each passes AA with room to spare.
enum WrappedStyle: Hashable {
    case forest, ink, paper

    var background: Color {
        switch self {
        case .forest: Color(hex: 0x0D3B30)
        case .ink: Color(hex: 0x141414)
        case .paper: Color(hex: 0xEFEBE2)
        }
    }

    var foreground: Color {
        switch self {
        case .forest, .ink: Color(hex: 0xF3EFE6)
        case .paper: Color(hex: 0x141414)
        }
    }

    var mark: Color {
        switch self {
        case .forest, .ink: Color(hex: 0x4FD6AE)
        case .paper: Color(hex: 0x0A7F64)
        }
    }
}

struct WrappedCardModel: Hashable {
    let kicker: String
    let big: String
    let line: String
    let style: WrappedStyle
}

private struct WrappedCard: View {
    let card: WrappedCardModel
    var forSharing = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(card.kicker).font(.subheadline.weight(.medium)).opacity(0.75)
            Rectangle().fill(card.style.foreground.opacity(0.25)).frame(height: 1)
            Spacer()
            Text(card.big).font(.system(size: 64, weight: .semibold, design: .serif))
                .monospacedDigit()
                .minimumScaleFactor(0.4).lineLimit(2)
            Text(card.line).font(.title3).opacity(0.8)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
            HStack(spacing: 8) {
                RoomyMark(color: card.style.mark).frame(width: 20, height: 20)
                Text("Roomy").font(.system(.headline, design: .serif))
            }
        }
        .foregroundStyle(card.style.foreground)
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(card.style.background,
                    in: RoundedRectangle(cornerRadius: forSharing ? 0 : Spacing.corner + 4, style: .continuous))
        .overlay {
            if !forSharing && card.style == .paper {
                RoundedRectangle(cornerRadius: Spacing.corner + 4, style: .continuous)
                    .strokeBorder(Color.roomyLine, lineWidth: Spacing.hairline)
            }
        }
    }
}

extension ISO8601DateFormatter {
    static let dayOnly: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        f.timeZone = .current
        return f
    }()
}
