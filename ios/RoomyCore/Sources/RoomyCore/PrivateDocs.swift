import Foundation

/// Spots photos of identity documents and cards (Aadhaar, PAN, passport, driving licence, voter ID, bank cards
/// and bank details) from the text read on the device, so the app can offer to move them to the Hidden album.
/// Mirrors PrivateDocs.kt.
///
/// Each rule needs two signals, such as a document's own title and a field it always carries, or a number
/// whose check digit is valid and words that go with it. One word alone (a chat that says "link your Aadhaar",
/// a news story about the Election Commission) is never enough. Nothing here deletes anything.
public enum PrivateDocs {
    public enum Kind: String, Sendable, CaseIterable {
        case aadhaar = "AADHAAR", pan = "PAN", passport = "PASSPORT", drivingLicence = "DRIVING_LICENCE"
        case voterId = "VOTER_ID", bankCard = "BANK_CARD", bankDetails = "BANK_DETAILS", none = "NONE"
    }

    /// A short label for the badge on each photo.
    public static func label(_ kind: Kind) -> String {
        switch kind {
        case .aadhaar: return "Aadhaar"
        case .pan: return "PAN"
        case .passport: return "Passport"
        case .drivingLicence: return "Licence"
        case .voterId: return "Voter ID"
        case .bankCard: return "Card"
        case .bankDetails: return "Bank"
        case .none: return ""
        }
    }

    private static func r(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p) }

    private static let idFields = r(#"\b(dob|d\.o\.b|date of birth|year of birth|yob|male|female|government of india|govt\.? of india|enrolment|enrollment)\b"#)
    private static let aadhaarWords = r(#"\b(aadhaar|aadhar|uidai|unique identification authority)\b"#)
    private static let aadhaarNumber = r(#"(?<!\d)([2-9]\d{3})\s?(\d{4})\s?(\d{4})(?!\d)"#)

    private static let panTitle = r(#"\b(income tax department|permanent account number)\b"#)
    private static let panNumber = r(#"\b[a-z]{3}[pcfhatbljg][a-z]\d{4}[a-z]\b"#)
    private static let panFields = r(#"\b(father'?s name|date of birth|signature)\b"#)

    private static let passportWord = r(#"\bpassport\b"#)
    private static let passportFields = r(#"\b(republic of india|nationality|date of expiry|place of birth|place of issue)\b"#)
    private static let mrz = r(#"(?m)^p<[a-z]{3}"#)

    private static let licenceWords = r(#"\b(driving licen[cs]e|driving license|dl no)\b"#)
    private static let licenceFields = r(#"\b(dob|date of birth|valid till|validity|blood group|date of issue|issue date|s/d/w|son of|cov)\b"#)

    private static let voterCard = r(#"\belector'?s? photo identity card\b"#)
    private static let voterTitle = r(#"\belection commission of india\b"#)
    private static let voterFields = r(#"\b(elector'?s? name|father'?s name|husband'?s name|sex|date of birth|age as on)\b"#)

    private static let cardNumber = r(#"(?<!\d)(\d{4}[ -]?\d{4}[ -]?\d{4}[ -]?\d{1,7})(?!\d)"#)
    private static let cardWords = r(#"\b(valid thru|valid through|valid from|valid upto|expiry|exp|visa|mastercard|rupay|maestro|amex|american express|debit|credit|card ?holder|platinum)\b"#)
    private static let cardBack = r(#"\b(this card is (the )?property of|authori[sz]ed signature|cvv)\b"#)
    private static let bankWords = r(#"\b(bank|card)\b"#)

    private static let ifsc = r(#"\b(ifsc|ifs code|[a-z]{4}0[a-z0-9]{6})\b"#)
    private static let accountWords = r(#"\b(account (no|number)|a/c( no)?|acc(ount)? no)\b"#)
    private static let accountNumber = r(#"(?<!\d)\d{9,18}(?!\d)"#)

    private static func has(_ re: NSRegularExpression, _ t: String) -> Bool {
        re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) != nil
    }

    private static func matches(_ re: NSRegularExpression, _ t: String) -> [String] {
        re.matches(in: t, range: NSRange(t.startIndex..., in: t)).compactMap { m in
            Range(m.range, in: t).map { String(t[$0]) }
        }
    }

    /// What the text read from a photo makes it.
    public static func classify(_ text: String) -> Kind {
        let t = text.lowercased()
        if t.allSatisfy(\.isWhitespace) { return .none }
        if hasCardNumber(t) && has(cardWords, t) { return .bankCard }
        if has(cardBack, t) && has(bankWords, t) { return .bankCard }
        let validAadhaar = matches(aadhaarNumber, t).contains { verhoeff($0.filter(\.isNumber)) }
        if has(idFields, t) && (has(aadhaarWords, t) || validAadhaar) { return .aadhaar }
        if has(panNumber, t) && (has(panTitle, t) || has(panFields, t)) { return .pan }
        if t.contains("income tax department") && t.contains("permanent account number") { return .pan }
        if has(mrz, t) || (has(passportWord, t) && has(passportFields, t)) { return .passport }
        if has(licenceWords, t) && has(licenceFields, t) { return .drivingLicence }
        if has(voterCard, t) || (has(voterTitle, t) && has(voterFields, t)) { return .voterId }
        if has(ifsc, t) && has(accountWords, t) && has(accountNumber, t) { return .bankDetails }
        return .none
    }

    private static func hasCardNumber(_ t: String) -> Bool {
        matches(cardNumber, t).contains { m in
            let digits = m.filter(\.isNumber)
            return digits.count >= 13 && digits.count <= 19 && luhn(digits)
        }
    }

    /// The Luhn check that every payment card number passes.
    public static func luhn(_ digits: String) -> Bool {
        let values = digits.compactMap { $0.wholeNumberValue }
        guard !values.isEmpty, values.count == digits.count else { return false }
        var sum = 0
        for (i, v) in values.reversed().enumerated() {
            var d = v
            if i % 2 == 1 { d *= 2; if d > 9 { d -= 9 } }
            sum += d
        }
        return sum % 10 == 0
    }

    private static let vd: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 2, 3, 4, 0, 6, 7, 8, 9, 5], [2, 3, 4, 0, 1, 7, 8, 9, 5, 6],
        [3, 4, 0, 1, 2, 8, 9, 5, 6, 7], [4, 0, 1, 2, 3, 9, 5, 6, 7, 8], [5, 9, 8, 7, 6, 0, 4, 3, 2, 1],
        [6, 5, 9, 8, 7, 1, 0, 4, 3, 2], [7, 6, 5, 9, 8, 2, 1, 0, 4, 3], [8, 7, 6, 5, 9, 3, 2, 1, 0, 4],
        [9, 8, 7, 6, 5, 4, 3, 2, 1, 0]]
    private static let vp: [[Int]] = [
        [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], [1, 5, 7, 6, 2, 8, 3, 0, 9, 4], [5, 8, 0, 3, 7, 9, 6, 1, 4, 2],
        [8, 9, 1, 6, 0, 4, 3, 5, 2, 7], [9, 4, 5, 3, 1, 2, 7, 8, 6, 0], [4, 2, 8, 6, 5, 7, 0, 9, 1, 3],
        [2, 7, 9, 3, 8, 0, 6, 4, 1, 5], [7, 0, 4, 6, 9, 1, 3, 2, 5, 8]]

    /// The Verhoeff check that every Aadhaar number passes.
    public static func verhoeff(_ digits: String) -> Bool {
        let values = digits.compactMap { $0.wholeNumberValue }
        guard !values.isEmpty, values.count == digits.count, values.allSatisfy({ $0 <= 9 }) else { return false }
        var c = 0
        for (i, v) in values.reversed().enumerated() { c = vd[c][vp[i % 8][v]] }
        return c == 0
    }

    /// The photos found, newest first, leaving out any the person said aren't private.
    public static func ids(_ items: [MediaItem], kinds: [String: Kind], notPrivate: Set<String>) -> [String] {
        items.filter { (kinds[$0.id] ?? .none) != .none && !notPrivate.contains($0.id) && !$0.isHidden }
            .sorted { $0.createdAt != $1.createdAt ? $0.createdAt > $1.createdAt : $0.id < $1.id }
            .map(\.id)
    }
}
