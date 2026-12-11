import SwiftUI
import RoomyCore

/// "Your year in photos": a short story of cards, built on the phone. Share cards hold numbers, never photos.
struct WrappedView: View {
    @Environment(AppModel.self) private var model
    @State private var page = 0
    @State private var shareImage: Image?

    private var year: Int { Calendar.current.component(.year, from: Date()) }

    private var recap: Recap {
        RecapBuilder.build(model.result.orderedIds.compactMap { model.result.items[$0] }, year: year,
                           timeZone: .current, bytesFreed: model.totalFreed, frontCameraIds: model.result.selfieIds)
    }

    var body: some View {
        let r = recap
        let cards = makeCards(r)
        VStack(spacing: Spacing.m) {
            TabView(selection: $page) {
                ForEach(cards.indices, id: \.self) { i in
                    WrappedCard(card: cards[i]).padding(.horizontal, Spacing.m).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            PageDots(count: cards.count, current: page)
            if let shareImage {
                ShareLink(item: shareImage, preview: SharePreview("My \(String(year)) in photos", image: shareImage)) {
                    Label("Share this card", systemImage: "square.and.arrow.up")
                        .font(.roomyHeadline).frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(Color.roomyOnMint)
                        .background(Color.roomyMint, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .padding(.horizontal, Spacing.m)
            }
        }
        .padding(.bottom, Spacing.m)
        .background(Color.roomyCanvas.ignoresSafeArea())
        .navigationTitle("\(String(year)) wrapped")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { render(cards) }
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
                             line: "photos and videos saved this year", colors: [.roomyMint, .roomySky]),
        ]
        if let day = r.busiestDay, let date = ISO8601DateFormatter.dayOnly.date(from: day) {
            cards.append(WrappedCardModel(kicker: "Your busiest day", big: date.formatted(.dateTime.day().month(.wide)),
                                          line: "\(r.busiestDayCount) shots in a single day", colors: [.roomySun, .roomyCoral]))
        }
        if let top = r.topMonths.first, months.indices.contains(top - 1) {
            cards.append(WrappedCardModel(kicker: "Your biggest month", big: months[top - 1],
                                          line: "when your camera worked hardest", colors: [.roomyGrape, .roomySky]))
        }
        if r.placesVisited > 0 {
            cards.append(WrappedCardModel(kicker: "Places", big: "\(r.placesVisited)",
                                          line: "different places in your photos", colors: [.roomySky, .roomyMint]))
        }
        cards.append(WrappedCardModel(kicker: "Selfies and screenshots", big: "\(r.selfiesOrFrontCamera) · \(r.screenshots)",
                                      line: "selfies · screenshots", colors: [.roomyCoral, .roomyGrape]))
        cards.append(WrappedCardModel(kicker: "Room made with Roomy", big: Format.bytes(r.bytesFreed),
                                      line: r.bytesFreed > 0 ? "freed up for new memories" : "your first clean-up is waiting",
                                      colors: [.roomyMint, .roomyGrape]))
        return cards
    }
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
            Text(card.kicker.uppercased()).font(.caption.weight(.heavy)).tracking(1.2).opacity(0.85)
            Spacer()
            Text(card.big).font(.system(size: 64, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.4).lineLimit(2)
            Text(card.line).font(.title3.weight(.semibold)).opacity(0.9)
            Spacer()
            HStack(spacing: 8) {
                RoomyMark(color: .white).frame(width: 22)
                Text("Roomy").font(.roomyHeadline)
            }
            .opacity(0.9)
        }
        .foregroundStyle(.white)
        .padding(Spacing.l)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(LinearGradient(colors: card.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: forSharing ? 0 : 32, style: .continuous))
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
