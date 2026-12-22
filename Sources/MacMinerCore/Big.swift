import Foundation

/// Numero non negativo arbitrariamente grande: `mantissa × 10^exponent`, con mantissa in [1, 10).
///
/// Il gioco è endless: DPS, HP e gemme crescono in modo esponenziale e supererebbero
/// il limite di `Double` (~1e308) dopo qualche mese di gioco. `Big` non ha questo limite.
/// La sottrazione è saturante (non scende sotto zero).
public struct Big: Sendable, Hashable {
    public private(set) var mantissa: Double
    public private(set) var exponent: Int

    public static let zero = Big(raw: 0, 0)
    public static let one = Big(raw: 1, 0)

    private init(raw m: Double, _ e: Int) {
        mantissa = m
        exponent = e
    }

    public init(mantissa m: Double, exponent e: Int) {
        guard m.isFinite, m > 0 else {
            self = .zero
            return
        }
        let shift = Int(Foundation.floor(Foundation.log10(m)))
        var mm = m / Foundation.pow(10, Double(shift))
        var ee = e + shift
        // Correzione di errori di arrotondamento ai bordi dell'intervallo.
        if mm >= 10 { mm /= 10; ee += 1 }
        if mm < 1 { mm *= 10; ee -= 1 }
        mantissa = mm
        exponent = ee
    }

    public init(_ value: Double) {
        if value.isInfinite, value > 0 {
            self.init(log10: 308.25)
        } else {
            self.init(mantissa: value, exponent: 0)
        }
    }

    public init(_ value: Int) { self.init(Double(value)) }

    /// Crea il numero `10^l`.
    public init(log10 l: Double) {
        guard l.isFinite else {
            self = .zero
            return
        }
        let e = Foundation.floor(l)
        self.init(mantissa: Foundation.pow(10, l - e), exponent: Int(e))
    }

    public var isZero: Bool { mantissa == 0 }

    public var log10: Double {
        isZero ? -.infinity : Foundation.log10(mantissa) + Double(exponent)
    }

    /// Valore come `Double` (diventa `infinity` oltre ~1e308).
    public var doubleValue: Double {
        if isZero { return 0 }
        if exponent > 308 { return .infinity }
        if exponent < -320 { return 0 }
        return mantissa * Foundation.pow(10, Double(exponent))
    }

    /// `base^exp` per base positiva.
    public static func pow(_ base: Double, _ exp: Double) -> Big {
        precondition(base > 0, "base deve essere positiva")
        return Big(log10: exp * Foundation.log10(base))
    }

    /// Arrotonda per difetto all'intero (solo per numeri < 1e15; oltre è già intero a tutti gli effetti).
    public var floored: Big {
        guard !isZero, exponent < 15 else { return self }
        return Big(Foundation.floor(doubleValue))
    }

    public var ceiled: Big {
        guard !isZero, exponent < 15 else { return self }
        // Tolleranza relativa: 3,0000000000004 (errore di calcolo) resta 3, non diventa 4.
        let v = doubleValue
        return Big(Foundation.ceil(v - v * 1e-12))
    }
}

// MARK: - Aritmetica

extension Big {
    public static func + (a: Big, b: Big) -> Big {
        if a.isZero { return b }
        if b.isZero { return a }
        let (hi, lo) = a >= b ? (a, b) : (b, a)
        let diff = hi.exponent - lo.exponent
        if diff > 17 { return hi }
        return Big(mantissa: hi.mantissa + lo.mantissa / Foundation.pow(10, Double(diff)), exponent: hi.exponent)
    }

    /// Sottrazione saturante: se `b >= a` il risultato è zero.
    public static func - (a: Big, b: Big) -> Big {
        if b.isZero { return a }
        if b >= a { return .zero }
        let diff = a.exponent - b.exponent
        if diff > 17 { return a }
        return Big(mantissa: a.mantissa - b.mantissa / Foundation.pow(10, Double(diff)), exponent: a.exponent)
    }

    public static func * (a: Big, b: Big) -> Big {
        if a.isZero || b.isZero { return .zero }
        return Big(mantissa: a.mantissa * b.mantissa, exponent: a.exponent + b.exponent)
    }

    public static func / (a: Big, b: Big) -> Big {
        precondition(!b.isZero, "divisione per zero")
        if a.isZero { return .zero }
        return Big(mantissa: a.mantissa / b.mantissa, exponent: a.exponent - b.exponent)
    }

    public static func * (a: Big, b: Double) -> Big { a * Big(b) }
    public static func / (a: Big, b: Double) -> Big { a / Big(b) }
    public static func += (a: inout Big, b: Big) { a = a + b }
    public static func -= (a: inout Big, b: Big) { a = a - b }
    public static func *= (a: inout Big, b: Big) { a = a * b }

    public static func max(_ a: Big, _ b: Big) -> Big { a >= b ? a : b }
    public static func min(_ a: Big, _ b: Big) -> Big { a <= b ? a : b }
}

extension Big: Comparable {
    public static func < (a: Big, b: Big) -> Bool {
        if a.isZero { return !b.isZero }
        if b.isZero { return false }
        if a.exponent != b.exponent { return a.exponent < b.exponent }
        return a.mantissa < b.mantissa
    }

    /// Uguaglianza con tolleranza relativa (evita falsi negativi da arrotondamento).
    public func isApproximately(_ other: Big, tolerance: Double = 1e-9) -> Bool {
        if isZero || other.isZero { return isZero == other.isZero }
        return abs(log10 - other.log10) < tolerance
    }
}

extension Big: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral {
    public init(integerLiteral value: Int) { self.init(value) }
    public init(floatLiteral value: Double) { self.init(value) }
}

// MARK: - Codable: stringa "1.2345e678" (leggibile e senza limiti di Double)

extension Big: Codable, CustomStringConvertible {
    public var description: String { isZero ? "0" : "\(mantissa)e\(exponent)" }

    public init?(string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        if trimmed == "0" {
            self = .zero
            return
        }
        let parts = trimmed.lowercased().split(separator: "e", maxSplits: 1)
        guard let m = Double(parts[0]), m >= 0, m.isFinite else { return nil }
        let e = parts.count == 2 ? Int(parts[1]) : 0
        guard let e else { return nil }
        self.init(mantissa: m, exponent: e)
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self), let v = Big(string: s) {
            self = v
        } else if let d = try? c.decode(Double.self), d >= 0, d.isFinite {
            self = Big(d)
        } else {
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Numero non valido")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}
