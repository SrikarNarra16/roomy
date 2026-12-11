import Foundation

/// Classifies screenshot text (from on-device OCR) into short-lived kinds. First matching rule wins. Mirrors Screenshots.kt.
public enum ScreenshotRules {
    public enum Kind: String, CaseIterable, Sendable {
        case otp = "OTP", boardingPass = "BOARDING_PASS", ticket = "TICKET", delivery = "DELIVERY",
             qrPayment = "QR_PAYMENT", receipt = "RECEIPT", none = "NONE"

        public var expiresAfterDays: Int? {
            switch self {
            case .otp: 1
            case .boardingPass, .ticket: 14
            case .delivery, .qrPayment: 30
            case .receipt: 90
            case .none: nil
            }
        }
    }

    private static let rawRules: [(Kind, [String])] = [
        (.otp, [#"\b(otp|one[- ]time (pass)?code|verification code|security code|login code)\b"#,
                #"\bcode\b.{0,20}\b\d{4,8}\b"#]),
        (.boardingPass, [#"\bboarding pass\b"#, #"\bgate\b.*\bseat\b|\bseat\b.*\bgate\b"#, #"\bpnr\b"#]),
        (.ticket, [#"\b(e-?ticket|admit one|booking id|showtime|screen \d+|platform \d+|coach [a-z]?\d+)\b"#]),
        (.delivery, [#"\b(out for delivery|order (has been )?(shipped|delivered|placed)|tracking (number|id)|arriving (today|tomorrow))\b"#]),
        (.qrPayment, [#"\b(scan (to|and) pay|upi id|payment successful|paid to|transaction id|utr)\b"#]),
        (.receipt, [#"\b(subtotal|grand total|invoice (no|number)|gst(in)?|vat|receipt)\b"#]),
    ]

    private static let rules: [(Kind, [NSRegularExpression])] = rawRules.map { rule in
        (rule.0, rule.1.map { try! NSRegularExpression(pattern: $0) })
    }

    public static func classify(_ text: String) -> Kind {
        let t = text.lowercased()
        let range = NSRange(t.startIndex..., in: t)
        for (kind, patterns) in rules where patterns.contains(where: { $0.firstMatch(in: t, range: range) != nil }) {
            return kind
        }
        return .none
    }

    public static func isExpired(_ kind: Kind, createdAt: Int64, now: Int64) -> Bool {
        guard let days = kind.expiresAfterDays else { return false }
        return now - createdAt >= Int64(days) * 86_400
    }
}
