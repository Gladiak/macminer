import Foundation
import MacMinerCore
import SpriteKit

/// The air of the mine: what drifts, drips and glows in each biome and tunnel, the visitors, and the hour of the day.
@MainActor
final class Ambience {
    private struct Mote { var x, y, vx, vy, life, age: Double; var kind: Kind; var col: RGBA }
    private enum Kind { case leaf, drop, splash, crystal, ember, gold, spore, snow, bubble }

    private var motes: [Mote] = []
    private var debt = 0.0
    /// How much the visitor of the moment shows, 0…1.
    private var presence = 0.0
    private var shown: Visit?
    /// How far the tide has come in, 0…1, and the height of the water in art pixels.
    private var water = 0.0
    private static let waterline = 64.0

    /// Snapshots only: a fixed hour of the day.
    static var fixedHour: Double?
    static var hour: Double {
        if let fixedHour { return fixedHour }
        let c = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return Double(c.hour ?? 12) + Double(c.minute ?? 0) / 60
    }

    /// 0 by day, 1 in the middle of the night.
    static func night(_ h: Double) -> Double {
        if h >= 21 { return min(1, (h - 21) / 1.5) }
        if h <= 5 { return 1 }
        return h < 7 ? (7 - h) / 2 : 0
    }

    /// The color of the hour, for a multiply layer over the whole scene: rosy at dawn, amber in the evening, blue at night.
    static func tint(_ h: Double) -> RGBA {
        let keys: [(Double, UInt32)] = [(0, 0xCAD4FF), (5, 0xCED6FF), (7, 0xFFDCD2), (9.5, 0xFFFFFF), (16.5, 0xFFFFFF), (19, 0xFFDDB4), (21, 0xE8CDDA), (22.5, 0xCAD4FF), (24, 0xCAD4FF)]
        let i = max(1, keys.firstIndex { $0.0 >= h } ?? keys.count - 1), a = keys[i - 1], b = keys[i]
        return RGBA(a.1).mixed(with: RGBA(b.1), min(1, max(0, (h - a.0) / (b.0 - a.0))))
    }

    // MARK: Motion

    private func rate(_ look: Int, _ t: Tunnel) -> Double {
        let style = look % 5
        return t == .river ? 9 : look >= 10 ? 4 : look >= 5 ? [9, 5, 5, 8, 7][style] : [2.2, 1.6, 5, 9, 5][style] * (t == .gemGallery ? 1.6 : 1)
    }

    func step(_ dt: Double, look: Int, tide: Bool, tunnel: Tunnel, scroll: Double, visit: Visit?, calm: Bool) {
        let W = Double(MineScene.W), H = Double(MineScene.H)
        debt += dt * rate(look, tunnel) * (calm ? 0.4 : 1)
        while debt >= 1 {
            debt -= 1
            guard motes.count < 90 else { continue }
            func add(_ k: Kind, x: Double, y: Double, vx: Double = 0, vy: Double, life: Double, _ c: UInt32) {
                motes.append(Mote(x: x, y: y, vx: vx, vy: vy, life: life, age: 0, kind: k, col: RGBA(c)))
            }
            let x = Double.random(in: 0..<W)
            if tunnel == .river, Double.random(in: 0...1) < 0.7 {
                add(.drop, x: .random(in: 34...150), y: -2, vy: 70, life: 3, 0x8FE4F2)
                continue
            }
            if tunnel == .cellar || visit == .grotto, Double.random(in: 0...1) < 0.6 {
                add(.spore, x: x, y: .random(in: 40..<H), vx: .random(in: -2...2), vy: .random(in: -7 ... -3), life: 6, Bool.random() ? 0x7DF0B4 : 0xA8F5D8)
                continue
            }
            switch look {
            case 0: add(.leaf, x: x, y: -2, vx: .random(in: -4...4), vy: .random(in: 7...13), life: 14, [0x93AF3E, 0xC3905E, 0xD9A23A][Int.random(in: 0...2)])
            case 1: add(.drop, x: .random(in: 28...156), y: -2, vy: 62, life: 3, 0xB7D2D7)
            case 2: add(.crystal, x: x, y: .random(in: 0..<H), vx: .random(in: -1...1), vy: .random(in: -5 ... -2), life: 5, Bool.random() ? 0x63F9EE : 0xE39CFD)
            case 3: add(.ember, x: x, y: H + 2, vx: .random(in: -4...4), vy: .random(in: -26 ... -12), life: 6, [0xFF7716, 0xFFC337, 0xED3C0E][Int.random(in: 0...2)])
            case 5...7, 9: add(.snow, x: x, y: -2, vx: .random(in: -3...5), vy: .random(in: 9...17), life: 12, [0xFFFFFF, 0xDDEBF7, 0xBFD6EA][Int.random(in: 0...2)])
            case 8: add(.ember, x: x, y: H + 2, vx: .random(in: -4...4), vy: .random(in: -22 ... -10), life: 6, [0x5FD8FF, 0xB4F2FF, 0x3A9BE0][Int.random(in: 0...2)])
            case 10...: add(.bubble, x: x, y: H + 2, vx: .random(in: -1...1), vy: .random(in: -16 ... -8), life: 12, look == 13 ? 0xE6FFF6 : 0xA8E4EE)
            default: add(.gold, x: x, y: .random(in: 0..<H), vx: .random(in: -2...2), vy: .random(in: -6...3), life: 5, 0xFFDA62)
            }
        }
        water = max(0, min(1, water + (tide ? dt : -dt) * 0.35))
        var i = motes.count - 1
        while i >= 0 {
            var m = motes[i]
            m.age += dt
            m.x += (m.vx + (m.kind == .drop || m.kind == .splash ? 0 : sin(m.age * 1.7 + m.y * 0.05) * 4)) * dt
            m.y += m.vy * dt - scroll
            if m.kind == .drop {
                m.vy += 60 * dt
                // It bursts on the ledge below.
                if m.y >= Double(MineArt.height(Int(max(0, min(183, m.x))))), m.x > 26, m.x < 157 {
                    for d in [-1.0, 1] { motes.append(Mote(x: m.x, y: m.y - 1, vx: d * 9, vy: -14, life: 0.28, age: 0, kind: .splash, col: m.col)) }
                    m.life = 0
                }
            }
            // Bubbles end at the surface when the water is in.
            if m.kind == .bubble, water > 0.5, m.y < Self.waterline { m.life = 0 }
            if m.kind == .splash { m.vy += 90 * dt }
            motes[i] = m
            if m.age >= m.life || m.y > H + 4 || m.y < -6 { motes.remove(at: i) }
            i -= 1
        }
        if visit != nil, visit != shown, presence <= 0.01 { shown = visit }
        presence = max(0, min(1, presence + (visit == shown && visit != nil ? dt : -dt) * 0.8))
        if presence <= 0 { shown = visit }
    }

    // MARK: Drawing

    func draw(_ c: inout PixelCanvas, clock t: Double, light: (_ x: Double, _ y: Double, _ r: Double, _ col: RGBA, _ i: Double) -> Void) {
        if water > 0 {
            // The tide comes in from below, up to the boots of the higher terraces.
            let base = Double(c.height) + 3 - (Double(c.height) + 3 - Self.waterline) * water
            for x in 0..<c.width {
                let y = Int((base + sin(Double(x) * 0.13 + t * 1.3) * 1.2 + sin(Double(x) * 0.05 - t * 0.7) * 1.1).rounded())
                c.fill(x, y + 1, 1, max(0, c.height - y - 1), RGBA(0x1C7C9C).alpha(0.3))
                c.plot(x, y, RGBA(0x9FEDF2).alpha(0.75))
                if (x + Int(t * 5)) % 23 < 5 { c.plot(x, y + 3, RGBA(0x9FEDF2).alpha(0.3)) }
            }
        }
        for m in motes {
            let x = Int(m.x.rounded()), y = Int(m.y.rounded())
            let fade = min(1, m.age * 2) * min(1, (m.life - m.age) * 1.2)
            switch m.kind {
            case .leaf: c.fill(x, y, sin(m.age * 5) > 0 ? 2 : 1, 1, m.col.alpha(0.8 * fade))
            case .drop: c.fill(x, y - 2, 1, 3, m.col.alpha(0.55)); c.plot(x, y, m.col.alpha(0.9))
            case .splash: c.plot(x, y, m.col.alpha(0.8))
            case .snow: c.plot(x, y, m.col.alpha(0.9 * fade)); if m.vy > 14 { c.plot(x + 1, y, m.col.alpha(0.5 * fade)) }
            case .bubble:
                c.plot(x, y, m.col.alpha(0.7 * fade))
                if m.vy < -12 { c.plot(x + 1, y - 1, m.col.alpha(0.7 * fade)); c.plot(x + 1, y, m.col.alpha(0.3 * fade)); c.plot(x, y - 1, m.col.alpha(0.3 * fade)) }
            case .crystal, .gold, .spore:
                let k = fade * (0.55 + 0.45 * sin(t * 3 + m.x))
                c.plot(x, y, m.col.alpha(k))
                if k > 0.8 { c.plot(x + 1, y, m.col.alpha(0.35)); c.plot(x - 1, y, m.col.alpha(0.35)); c.plot(x, y - 1, m.col.alpha(0.35)); c.plot(x, y + 1, m.col.alpha(0.35)) }
            case .ember:
                let k = fade * (0.7 + 0.3 * sin(t * 12 + m.x))
                c.plot(x, y, m.col.alpha(k))
                c.plot(x, y + 1, RGBA(0xC33311).alpha(k * 0.6))
            }
        }
    }

    /// Mushrooms on the terraces (Mushroom Cellar and the grotto): they sit on fixed blocks and breathe light.
    func mushrooms(_ c: inout PixelCanvas, amount: Double, clock t: Double, light: (Double, Double, Double, RGBA, Double) -> Void) {
        guard amount > 0 else { return }
        for (k, spot) in [(29, 0), (33, 1), (52, 0), (65, 1), (119, 0), (134, 1), (150, 0), (155, 1)].enumerated() {
            let (x, small) = spot, y = MineArt.height(x)
            let grow = Int((Double(small == 1 ? 4 : 7) * amount).rounded())
            guard grow > 1 else { continue }
            let glow = 0.6 + 0.4 * sin(t * 1.3 + Double(k) * 1.9)
            let cap = RGBA(0x2FB98A).mixed(with: RGBA(0x9BFFD6), glow)
            c.fill(x, y - grow, 1, grow, RGBA(0xBFE8D2))
            c.fill(x - (small == 1 ? 1 : 2), y - grow, small == 1 ? 3 : 5, 1, RGBA(0x1C6E58))
            c.fill(x - (small == 1 ? 1 : 2), y - grow - 1, small == 1 ? 3 : 5, 1, cap)
            if small == 0 { c.fill(x - 1, y - grow - 2, 3, 1, cap); c.plot(x - 1, y - grow - 1, RGBA(0xEFFFF8)) }
            light(Double(x), Double(y - grow), small == 1 ? 11 : 17, RGBA(0x62F0B0), (0.35 + 0.3 * glow) * amount)
        }
    }

    /// The mole with its suitcase on the right terrace, or the lamp far away.
    func visitor(_ c: inout PixelCanvas, clock t: Double, light: (Double, Double, Double, RGBA, Double) -> Void) {
        guard presence > 0, let shown else { return }
        switch shown {
        case .grotto: mushrooms(&c, amount: presence, clock: t, light: light)
        case .mole:
            // Comes up from the ledge, looks around, and shows what it has.
            let base = 34, rise = Int((13 * min(1, presence * 1.2)).rounded()), x = 127
            let look = sin(t * 0.8) > 0.4 ? 1 : 0
            var m = PixelCanvas(width: 22, height: 14)
            m.blit(Self.mole(look: look, lid: sin(t * 0.5) > 0), 0, 0)
            c.blit(m.image, x - 11, base - rise, alpha: 1, sx: 0, sy: 0, sw: 22, sh: rise)
            light(Double(x), Double(base - 8), 22, RGBA(0xFFD89A), 0.7 * presence)
        case .stranger:
            // It walks behind the far wall, stops, and lifts its lamp.
            let x = 72 + 26 * sin(t * 0.11), wave = max(0, sin(t * 0.9)) > 0.86 ? 2 : 0
            let y = 13 - wave, k = presence * (0.8 + 0.2 * sin(t * 7))
            c.glow(Int(x), y, 13, RGBA(0xFFC870), 0.8 * k)
            c.fill(Int(x), y, 2, 2, RGBA(0xFFF0C0).alpha(k))
            c.fill(Int(x) - 3, y - 1, 2, 7, RGBA(0x0A0810).alpha(0.7 * presence))
            c.fill(Int(x) - 4, y - 3, 3, 2, RGBA(0x0A0810).alpha(0.7 * presence))
            light(x, Double(y), 24, RGBA(0xFFC870), 0.6 * k)
        }
    }

    private static func mole(look: Int, lid: Bool) -> PixelImage {
        var c = PixelCanvas(width: 22, height: 14)
        let pal: [Character: RGBA] = ["K": RGBA(0x17111A), "f": RGBA(0x4A3F4C), "g": RGBA(0x6A5B6C), "n": RGBA(0xF2A0A8), "s": RGBA(0xE9DFC8), "r": RGBA(0xA02C2C), "w": RGBA(0xFFFFFF)]
        c.art(0, 0, [
            "...KKKKKK...", "..KffggffK..", ".KfwwffwwfK.", ".KfwKffKwfK.", "KfffnnnfffK.", "KffsnnnsffK.", ".KfffKfffK..",
            ".KrrrrrrrK..", "KnffffffnK..", "KnfffffffnK.", ".KffffffK...", ".KffffffK...", ".KffKKffK...", ".KKK..KKK...",
        ], pal)
        if look == 1 { c.plot(4, 3, pal["w"]!); c.plot(3, 3, pal["K"]!); c.plot(8, 3, pal["K"]!) }
        c.art(12, 6, lid ? [".KKKKKKKK.", "KbbbbbbbbK", "K1.2..3.1K", "KaaaaaaaaK", "KabbaabbaK", "KaaaaaaaaK", "KKKKKKKKKK", ".........."]
            : ["....KK....", "...K..K...", "KKKKKKKKKK", "KaaaaaaaaK", "KabbaabbaK", "KaaaaaaaaK", "KKKKKKKKKK", ".........."],
              ["K": RGBA(0x17111A), "a": RGBA(0x8A5A34), "b": RGBA(0xC08A4E), "1": RGBA(0x44E07A), "2": RGBA(0xD07AF0), "3": RGBA(0xE8F6FF), ".": .clear])
        return c.image
    }
}
