import Foundation

/// Human-readable sizes in decimal units, half-up rounding. Mirrors Format.kt exactly (Decimal, not Double).
public enum Format {
    static let units = ["bytes", "KB", "MB", "GB", "TB"]

    public static func bytes(_ n: Int64) -> String {
        precondition(n >= 0, "Negative size")
        if n < 1000 { return n == 1 ? "1 byte" : "\(n) bytes" }
        var value = Decimal(n)
        var unit = 0
        while value >= 1000 && unit < units.count - 1 { value /= 1000; unit += 1 }
        let scale = value < 10 ? 1 : 0
        var rounded = roundHalfUp(value, scale: scale)
        if rounded >= 1000 && unit < units.count - 1 { unit += 1; rounded = 1 }
        return "\(plain(rounded)) \(units[unit])"
    }

    static func roundHalfUp(_ d: Decimal, scale: Int) -> Decimal {
        var input = d, out = Decimal()
        NSDecimalRound(&out, &input, scale, .plain) // .plain rounds half away from zero; sizes are positive
        return out
    }

    /// Plain digits with trailing zeros removed ("10.0" -> "10", "1.5" -> "1.5", "1000" -> "1000").
    static func plain(_ d: Decimal) -> String {
        var s = NSDecimalNumber(decimal: d).stringValue
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s
    }
}
