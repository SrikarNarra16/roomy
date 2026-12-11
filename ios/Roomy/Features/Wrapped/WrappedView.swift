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
                        .foregroundStyle(Color.roomyOnAccent)
                        .background(Color.roomyAccentFill, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                .readableWidth(Layout.sheetWidth)
                .padding(.horizontal, Spacing.m)
            }
        }
        .padding(.bottom, Spacing.m)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("\(String(year)) wrapped")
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
                             line: "photos and videos saved this year", colors: Wrapped.forest),
        ]
        if let day = r.busiestDay, let date = ISO8601DateFormatter.dayOnly.date(from: day) {
            cards.append(WrappedCardModel(kicker: "Your busiest day", big: date.formatted(.dateTime.day().month(.wide)),
                                          line: "\(r.busiestDayCount) shots in a single day", colors: Wrapped.emerald))
        }
        if let top = r.topMonths.first, months.indices.contains(top - 1) {
            cards.append(WrappedCardModel(kicker: "Your biggest month", big: months[top - 1],
                                          line: "when your camera worked hardest", colors: Wrapped.night))
        }
        if r.placesVisited > 0 {
            cards.append(WrappedCardModel(kicker: "Places", big: "\(r.placesVisited)",
                                          line: "different places in your photos", colors: Wrapped.forest))
        }
        cards.append(WrappedCardModel(kicker: "Selfies and screenshots", big: "\(r.selfiesOrFrontCamera) · \(r.screenshots)",
                                      line: "selfies · screenshots", colors: Wrapped.emerald))
        cards.append(WrappedCardModel(kicker: "Room made with Roomy", big: Format.bytes(r.bytesFreed),
                                      line: r.bytesFreed > 0 ? "freed up for new memories" : "your first clean-up is waiting",
                                      colors: Wrapped.night))
        return cards
    }
}

/// Wrapped uses three deep shades of the accent, so white text always passes contrast and every card feels like Roomy.
enum Wrapped {
    static let forest: [Color] = [Color(hex: 0x064E3F), Color(hex: 0x0A7F64)]
    static let emerald: [Color] = [Color(hex: 0x0A7F64), Color(hex: 0x0B6B56)]
    static let night: [Color] = [Color(hex: 0x101418), Color(hex: 0x1D3A33)]
}

struct WrappedCardModel: Hashable {
    let kicker: String
    let big: String
    let line: String
    let colors: [Color]
}

private struct WrappedCard: View {
    let card: WrappedCardModel
    var forSharing = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            Text(card.kicker.uppercased()).font(.caption.weight(.bold)).tracking(1.2).opacity(0.8)
            Spacer()
            Text(card.big).font(.system(size: 64, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.4).lineLimit(2)
            Text(card.line).font(.roomyTitle3).opacity(0.85)
            Spacer()
            HStack(spacing: 8) {
                RoomyMark(color: .white).frame(width: 22, height: 22)
                Text("Roomy").font(.roomyHeadline)
            }
            .opacity(0.9)
        }
        .foregroundStyle(.white)
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(LinearGradient(colors: card.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: forSharing ? 0 : Spacing.l, style: .continuous))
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
