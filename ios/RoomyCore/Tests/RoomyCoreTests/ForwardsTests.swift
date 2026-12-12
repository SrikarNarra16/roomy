import XCTest
@testable import RoomyCore

/// Mirrors ForwardsTests.kt.
final class ForwardsTests: XCTestCase {
    private func photo(_ id: String, w: Int = 1080, h: Int = 1350, lat: Double? = nil, screenshot: Bool = false,
                       live: Bool = false, favorite: Bool = false, at: Int64 = 100) -> MediaItem {
        MediaItem(id: id, kind: .photo, bytes: 200_000, createdAt: at, width: w, height: h, isFavorite: favorite,
                  isScreenshot: screenshot, isLivePhoto: live, latitude: lat)
    }

    func testOnlySavedLookingPhotosAreCandidates() {
        XCTAssertTrue(Forwards.isCandidate(photo("a")))
        XCTAssertTrue(Forwards.isCandidate(photo("a", w: 1600, h: 1200)))
        XCTAssertFalse(Forwards.isCandidate(photo("cam", w: 4032, h: 3024)), "camera size")
        XCTAssertFalse(Forwards.isCandidate(photo("geo", lat: 17.4)), "has a location")
        XCTAssertFalse(Forwards.isCandidate(photo("ss", screenshot: true)))
        XCTAssertFalse(Forwards.isCandidate(photo("live", live: true)))
        XCTAssertFalse(Forwards.isCandidate(photo("fav", favorite: true)))
        XCTAssertFalse(Forwards.isCandidate(photo("unknown", w: 0, h: 0)), "no size known")
        XCTAssertFalse(Forwards.isCandidate(MediaItem(id: "v", kind: .video, bytes: 1, createdAt: 1, width: 640, height: 360)))
    }

    func testGreetings() {
        for t in ["Good Morning", "GOOD  MORNING have a blessed day", "Gud mrng", "Gd nite sweet dreams",
                  "Happy Diwali to you and your family", "Shubh Prabhat", "suprabhat", "Happy Sunday!",
                  "Have a nice day", "Jai Shri Ram", "Wishing you a happy new year", "Happy Teachers Day",
                  "Forwarded as received"] {
            XCTAssertEqual(Forwards.classify(t, lines: 1), .greeting, t)
        }
    }

    func testMemesAndQuotesNeedAFewShortLines() {
        XCTAssertEqual(Forwards.classify("When you open the fridge for the fifth time hoping something new appeared", lines: 2), .textImage)
        XCTAssertEqual(Forwards.classify("When you open the fridge for the fifth time", lines: 1), .none, "one line")
        XCTAssertEqual(Forwards.classify("Sale 50% off", lines: 2), .none, "too few words")
        let notice = (1...60).map { "word\($0)" }.joined(separator: " ")
        XCTAssertEqual(Forwards.classify(notice, lines: 12), .none, "long text like a notice stays")
        XCTAssertEqual(Forwards.classify("", lines: 0), .none)
        XCTAssertEqual(Forwards.classify("12 34 56 78 90 11 22", lines: 3), .none, "numbers are not words")
    }

    func testGoodWordsInsideOtherWordsDontCount() {
        XCTAssertEqual(Forwards.classify("goodmorningstar", lines: 1), .none)
        XCTAssertEqual(Forwards.classify("unhappy birthdays", lines: 1), .none)
    }

    func testPileKeepsCandidatesWithTextOldestFirst() {
        let items = [photo("new", at: 300), photo("old", at: 100), photo("cam", w: 4000, h: 3000, at: 200),
                     photo("plain", at: 250), photo("fav", favorite: true, at: 50)]
        let kinds: [String: Forwards.Kind] = ["new": .greeting, "old": .textImage, "cam": .greeting, "plain": .none, "fav": .greeting]
        let p = Forwards.pile(items, kinds: kinds)
        XCTAssertEqual(p.kind, .forwards)
        XCTAssertEqual(p.itemIds, ["old", "new"])
        XCTAssertEqual(p.reclaimableBytes, 400_000)
    }
}
