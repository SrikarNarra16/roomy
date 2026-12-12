import Foundation

/// Finds the greeting images, memes and quotes that chat apps like WhatsApp save into the photo library.
/// Mirrors Forwards.kt.
///
/// A photo is only a candidate when it looks saved rather than taken: a still photo, not a screenshot or Live
/// Photo, with no location and a long side of at most `maxLongSide` pixels (chat apps shrink what they send;
/// phone cameras shoot far larger). On-device text recognition then decides: greeting words make it a
/// greeting, and a few short lines of text make it a meme or quote. Long text (a notice, a timetable) is left
/// alone, and so are photos of people with no text.
public enum Forwards {
    public static let maxLongSide = 2048
    public static let minWords = 6
    public static let maxWords = 45

    public enum Kind: String, Sendable, CaseIterable {
        case greeting = "GREETING", textImage = "TEXT_IMAGE", none = "NONE"
    }

    public static func isCandidate(_ item: MediaItem) -> Bool {
        let longSide = max(item.width, item.height)
        return item.kind == .photo && !item.isScreenshot && !item.isLivePhoto && item.latitude == nil
            && !item.isProtected && longSide >= 1 && longSide <= maxLongSide
    }

    private static let days = "sunday|monday|tuesday|wednesday|thursday|friday|saturday"

    private static let greetings: [NSRegularExpression] = [
        #"\b(good|gud|gd)\s*(morning|mrng|mng|night|nite|n8|evening|eve|afternoon|day)\b"#,
        #"\bsweet dreams\b"#,
        #"\bhave an? (nice|great|good|blessed|wonderful|lovely|happy) (day|weekend|week|evening|night|\#(days))\b"#,
        #"\bhappy (birthday|b'?day|anniversary|diwali|deepavali|holi|dussehra|dasara|navratri|onam|pongal|sankranti|makar sankranti|ugadi|gudi padwa|eid|ramzan|christmas|new year|independence day|republic day|raksha bandhan|rakhi|janmashtami|ganesh chaturthi|vinayaka chavithi|lohri|baisakhi|vaisakhi|guru purnima|teachers'? day|mothers'? day|fathers'? day|friendship day|women'?s day|valentine'?s day|easter|durga puja|karva chauth|bhai dooj|dhanteras|weekend|\#(days))\b"#,
        #"\b(shubh|subh) (prabhat|ratri|sandhya|deepavali|diwali|dhanteras|navratri|dussehra|sankranti)\b"#,
        #"\bsuprabhat\b"#,
        #"\b(jai (shri|sri|shree) (ram|krishna|ganesh|hanuman)|om namah shivaya|radhe radhe|jai mata di|har har mahadev|ganpati bappa morya)\b"#,
        #"\b(season'?s greetings|warm wishes|best wishes|wishing you|god bless( you)?|blessed (day|morning|\#(days)))\b"#,
        #"\b(forwarded as received|forwarded many times|share (this|it) with)\b"#,
    ].map { try! NSRegularExpression(pattern: $0) }

    /// What the text read from a candidate makes it. `lines` is how many separate lines of text were found.
    public static func classify(_ text: String, lines: Int) -> Kind {
        let t = text.lowercased()
        let range = NSRange(t.startIndex..., in: t)
        if greetings.contains(where: { $0.firstMatch(in: t, range: range) != nil }) { return .greeting }
        let words = t.split(whereSeparator: \.isWhitespace).filter { $0.contains(where: \.isLetter) }.count
        if lines >= 2, words >= minWords, words <= maxWords { return .textImage }
        return .none
    }

    /// The forwards pile from items and what their text was classified as, oldest first.
    public static func pile(_ items: [MediaItem], kinds: [String: Kind]) -> Pile {
        let f = items.filter { isCandidate($0) && (kinds[$0.id] ?? .none) != .none }
            .sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }
        return Pile(kind: .forwards, itemIds: f.map(\.id), reclaimableBytes: f.reduce(0) { $0 + $1.bytes })
    }
}
