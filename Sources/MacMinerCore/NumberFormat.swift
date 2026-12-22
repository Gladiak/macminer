import Foundation

/// Formattazione compatta dei numeri, in italiano (virgola decimale).
/// 999 → "999", 1 234 → "1,23K", poi M, B, T, aa…zz, oltre notazione scientifica.
public enum NumberFormat {
    private static let named = ["", "K", "M", "B", "T"]

    public static func short(_ x: Big) -> String {
        if x.isZero { return "0" }
        if x.exponent < 3 {
            // Tolleranza: 47 memorizzato come 46,9999999999 deve restare "47".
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

    /// Valori al secondo: sempre almeno tre cifre significative, così anche un +5% si vede.
    /// 1234 → "1,23K", 105 → "105", 12,34 → "12,3", 1,234 → "1,23", 0,01234 → "0,0123".
    public static func rate(_ x: Big) -> String {
        if x.isZero || x.exponent >= 2 { return short(x) }
        return decimals(x.doubleValue, 2 - x.exponent)
    }

    /// Suffisso del gruppo di migliaia: 1→K … 4→T, poi aa, ab, … zz.
    static func suffix(forTier tier: Int) -> String? {
        if tier < named.count { return named[tier] }
        let index = tier - named.count
        guard index < 26 * 26 else { return nil }
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        return String(letters[index / 26]) + String(letters[index % 26])
    }

    /// Tronca (non arrotonda) per non mostrare mai "1000K".
    static func decimals(_ v: Double, _ digits: Int) -> String {
        let f = pow(10, Double(digits))
        let truncated = (v * f + 1e-9).rounded(.down) / f
        var s = String(format: "%.\(digits)f", truncated)
        s = s.replacingOccurrences(of: ".", with: ",")
        return s
    }

    /// Moltiplicatori piccoli: "×1,05", "×12,3", "×4,56K".
    public static func multiplier(_ x: Big) -> String {
        if x.exponent < 3 {
            let v = x.doubleValue
            let digits = v < 10 ? 2 : (v < 100 ? 1 : 0)
            return "×" + decimals(v, digits)
        }
        return "×" + short(x)
    }

    /// Percentuale con una cifra decimale: 0.0745 → "7,4%".
    public static func percent(_ p: Double) -> String {
        decimals(p * 100, 1) + "%"
    }

    /// Durata leggibile: "45 s", "12 min", "3 h 05 min", "2 g 4 h".
    public static func duration(_ seconds: Double) -> String {
        let s = Int(max(0, seconds))
        if s < 60 { return "\(s) s" }
        if s < 3600 { return "\(s / 60) min" }
        if s < 86400 { return String(format: "%d h %02d min", s / 3600, (s % 3600) / 60) }
        return "\(s / 86400) g \((s % 86400) / 3600) h"
    }
}
