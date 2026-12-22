import Foundation
import MacMinerCore

/// The other mountains are drawn with the strokes of the first one and colors of their own: every pixel keeps its
/// light, the rock takes one hue and what shines (ore, crystals, lava, grass) takes another.
struct Grade {
    let rock: Double, rockSaturation: Double, rockLight: Double
    let shine: Double, shineSaturation: Double, shineLight: Double

    private static let all: [Int: Grade] = [
        // Frostpeak
        5: Grade(rock: 210, rockSaturation: 0.34, rockLight: 1.75, shine: 205, shineSaturation: 0.1, shineLight: 1.9),
        6: Grade(rock: 208, rockSaturation: 0.68, rockLight: 1.5, shine: 190, shineSaturation: 0.5, shineLight: 1.5),
        7: Grade(rock: 186, rockSaturation: 0.62, rockLight: 1.4, shine: 168, shineSaturation: 0.45, shineLight: 1.35),
        8: Grade(rock: 226, rockSaturation: 0.6, rockLight: 1.3, shine: 198, shineSaturation: 0.75, shineLight: 1.3),
        9: Grade(rock: 212, rockSaturation: 0.42, rockLight: 1.6, shine: 350, shineSaturation: 0.6, shineLight: 1.2),
        // Sunken Mine
        10: Grade(rock: 38, rockSaturation: 0.5, rockLight: 1.35, shine: 158, shineSaturation: 0.5, shineLight: 1.1),
        11: Grade(rock: 174, rockSaturation: 0.58, rockLight: 1.2, shine: 42, shineSaturation: 0.66, shineLight: 1.15),
        12: Grade(rock: 202, rockSaturation: 0.62, rockLight: 1.3, shine: 8, shineSaturation: 0.68, shineLight: 1.3),
        13: Grade(rock: 20, rockSaturation: 0.48, rockLight: 1.25, shine: 168, shineSaturation: 0.7, shineLight: 1.2),
        14: Grade(rock: 222, rockSaturation: 0.78, rockLight: 1.1, shine: 160, shineSaturation: 0.65, shineLight: 1.2),
    ]

    /// `turn` rotates the rock in the deeper cycles, as at home.
    static func of(_ look: Int, turn: Double = 0) -> Grade {
        let g = all[look]!
        return Grade(rock: g.rock + turn, rockSaturation: g.rockSaturation, rockLight: g.rockLight,
                     shine: g.shine + turn, shineSaturation: g.shineSaturation, shineLight: g.shineLight)
    }

    func apply(_ c: RGBA) -> RGBA {
        guard c.a > 0 else { return c }
        let r = Double(c.r) / 255, g = Double(c.g) / 255, b = Double(c.b) / 255
        let hi = max(r, g, b), lo = min(r, g, b), sat = hi > 0 ? (hi - lo) / hi : 0
        // Bright and colorful shines; dark or gray is rock.
        let w = min(1, max(0, (sat * hi - 0.34) / 0.16))
        // Highlights lose color, as light does.
        func side(_ hue: Double, _ s: Double, _ light: Double) -> (Double, Double, Double) {
            let v = min(1, pow(hi, 1 / light)), wash = 1 - 0.6 * max(0, v - 0.75) / 0.25
            return Self.rgb(hue, s * (0.8 + 0.2 * min(1, sat * 2)) * wash, v)
        }
        let p = side(rock, rockSaturation, rockLight), q = side(shine, shineSaturation, shineLight)
        func byte(_ x: Double, _ y: Double) -> UInt8 { UInt8(clamping: Int((x * (1 - w) + y * w) * 255)) }
        return RGBA(r: byte(p.0, q.0), g: byte(p.1, q.1), b: byte(p.2, q.2), a: c.a)
    }

    func apply(_ image: PixelImage) -> PixelImage {
        var out = image
        // Pixel art has few colors: each one is graded once.
        var seen: [UInt32: RGBA] = [:]
        for i in out.pixels.indices where out.pixels[i].a > 0 {
            let c = out.pixels[i], key = UInt32(c.r) << 24 | UInt32(c.g) << 16 | UInt32(c.b) << 8 | UInt32(c.a)
            if let done = seen[key] { out.pixels[i] = done } else {
                let done = apply(c)
                seen[key] = done
                out.pixels[i] = done
            }
        }
        return out
    }

    private static func rgb(_ hue: Double, _ s: Double, _ v: Double) -> (Double, Double, Double) {
        let h = (hue.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 60
        let c = v * s, x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)), m = v - c
        switch Int(h) {
        case 0: return (c + m, x + m, m)
        case 1: return (x + m, c + m, m)
        case 2: return (m, c + m, x + m)
        case 3: return (m, x + m, c + m)
        case 4: return (x + m, m, c + m)
        default: return (c + m, m, x + m)
        }
    }
}

extension Mine {
    /// The look of its first biome: five for each mountain.
    var look: Int { Self.allCases.firstIndex(of: self)! * 5 }
}

extension Biome {
    /// 0–4 at home, 5–9 at Frostpeak, 10–14 in the Sunken Mine.
    var look: Int { mine.look + style }
}
