import Foundation

/// Compact number formatting, in English (decimal point).
/// 999 → "999", 1,234 → "1.23K", then M, B, T, aa…zz, then scientific notation.
public enum NumberFormat {
    private static let named = ["", "K", "M", "B", "T"]

    public static func short(_ x: Big) -> String {
        if x.isZero { return "0" }
        if x.exponent < 3 {
            // Tolerance: 47 stored as 46.9999999999 must stay "47".
            let v = x.doubleValue
            return String(Int((v + v * 1e-12).rounded(.down)))
        }
        let tier = x.exponent / 3
        let scaled = x.mantissa * pow(10, Double(x.exponent % 3))
        guard let suffix = suffix(forTier: tier) else {
            return decimals(x.mantissa, 2) + "e" + String(x.exponent)
        }
        let digits = scaled < 10 ? 2 : (scaled < 100 ? 1 : 0)
        return decimals(scaled, digits) + suffix
    }

    public static func short(_ x: Double) -> String { short(Big(x)) }

    /// Per-second values: always at least three significant digits, so even a +5% shows.
    /// 1234 → "1.23K", 105 → "105", 12.34 → "12.3", 1.234 → "1.23", 0.01234 → "0.0123".
    public static func rate(_ x: Big) -> String {
        if x.isZero || x.exponent >= 2 { return short(x) }
        return decimals(x.doubleValue, 2 - x.exponent)
    }

    /// Suffix for the thousands group: 1→K … 4→T, then aa, ab, … zz.
    static func suffix(forTier tier: Int) -> String? {
        if tier < named.count { return named[tier] }
        let index = tier - named.count
        guard index < 26 * 26 else { return nil }
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        return String(letters[index / 26]) + String(letters[index % 26])
    }

    /// Truncates (doesn't round) so it never shows "1000K".
    static func decimals(_ v: Double, _ digits: Int) -> String {
        let f = pow(10, Double(digits))
        let truncated = (v * f + 1e-9).rounded(.down) / f
        return String(format: "%.\(digits)f", truncated)
    }

    /// Small multipliers: "×1.05", "×12.3", "×4.56K".
    public static func multiplier(_ x: Big) -> String {
        if x.exponent < 3 {
            let v = x.doubleValue
            let digits = v < 10 ? 2 : (v < 100 ? 1 : 0)
            return "×" + decimals(v, digits)
        }
        return "×" + short(x)
    }

    /// Percentage: one decimal digit below 100% ("7.4%"), two below 0.1% (a tool past level 1,000), none from 100% up ("800%"),
    /// so large gains stay short in the shop rows.
    public static func percent(_ p: Double) -> String {
        let v = p * 100
        return decimals(v, v < 0.1 ? 2 : (v < 100 ? 1 : 0)) + "%"
    }

    /// Readable duration: "45 s", "12 min", "3 h 05 min", "2 d 4 h".
    public static func duration(_ seconds: Double) -> String {
        let s = Int(max(0, seconds))
        if s < 60 { return "\(s) s" }
        if s < 3600 { return "\(s / 60) min" }
        if s < 86400 { return String(format: "%d h %02d min", s / 3600, (s % 3600) / 60) }
        return "\(s / 86400) d \((s % 86400) / 3600) h"
    }
}
