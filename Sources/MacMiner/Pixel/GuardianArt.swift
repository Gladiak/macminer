import Foundation
import MacMinerCore

/// The guardians: faces as wide as the shaft and three layers tall, at the rock's pixel density (72×72).
/// Each one is a relief (domes and ridges) lit from the top left and quantized on a color ramp; eyes and mouth go on top.
enum GuardianArt {
    static let size = 72
    enum Eyes { case open, shut, angry }

    struct Look {
        /// Centers of the eyes in image pixels, for the lights of the scene.
        let eyes: [(x: Int, y: Int)]
        let glow: RGBA
    }

    static func look(_ g: Guardian) -> Look {
        switch g {
        case .troll: Look(eyes: [(22, 33), (50, 33)], glow: RGBA(0xFFD24A))
        case .golem: Look(eyes: [(23, 36), (49, 36)], glow: RGBA(0x6FE9FF))
        case .wyrm: Look(eyes: [(19, 28), (53, 28)], glow: RGBA(0xFF8A2A))
        case .warden: Look(eyes: [(23, 32), (49, 32)], glow: RGBA(0xFFD56A))
        }
    }

    // MARK: Relief

    private struct Relief {
        var z = [Double](repeating: 0, count: size * size)

        /// An ellipsoid pushed out of the surface: the highest wins.
        mutating func dome(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ height: Double, base: Double = 0, power: Double = 2) {
            for y in 0..<size {
                for x in 0..<size {
                    let d = pow(abs(Double(x) - cx) / rx, power) + pow(abs(Double(y) - cy) / ry, power)
                    if d < 1 { z[y * size + x] = max(z[y * size + x], base + height * (1 - d).squareRoot()) }
                }
            }
        }
        /// A hollow in what is already there.
        mutating func dent(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ depth: Double) {
            for y in 0..<size {
                for x in 0..<size where z[y * size + x] > 0 {
                    let d = pow((Double(x) - cx) / rx, 2) + pow((Double(y) - cy) / ry, 2)
                    if d < 1 { z[y * size + x] = max(0.5, z[y * size + x] - depth * (1 - d)) }
                }
            }
        }
        func at(_ x: Int, _ y: Int) -> Double { x < 0 || y < 0 || x >= size || y >= size ? 0 : z[y * size + x] }

        /// Light from the top left, quantized; `grain` moves a pixel up or down the ramp.
        func paint(_ c: inout PixelCanvas, _ ramp: (Int, Int) -> [RGBA], grain: (Int, Int) -> Int) {
            for y in 0..<size {
                for x in 0..<size where at(x, y) > 0 {
                    let dx = at(x + 1, y) - at(x - 1, y), dy = at(x, y + 1) - at(x, y - 1)
                    let light = (dx * 0.55 + dy * 0.75 + 1.1) / (dx * dx + dy * dy + 1.6).squareRoot()
                    let p = ramp(x, y)
                    let v = 1 + Int((max(0, min(1, 0.46 + light * 0.42)) * Double(p.count - 2)).rounded()) - 1 + grain(x, y)
                    c.plot(x, y, p[max(1, min(p.count - 1, v))])
                }
            }
        }
    }

    private static func ramp(_ a: [UInt32]) -> [RGBA] { a.map { RGBA($0) } }
    private static let ink = RGBA(0x0D0A12)
    private static let stone = ramp([0x15161D, 0x262932, 0x3A3F49, 0x515862, 0x6C747C, 0x8D9494, 0xB9BBAE])
    private static let moss = ramp([0x141B0E, 0x24331A, 0x36502A, 0x4E6E34, 0x6C8E42, 0x93AF52, 0xC4D47A])
    private static let crystal = ramp([0x0D1830, 0x16305A, 0x21528A, 0x3080B4, 0x4FB4D8, 0x8FE4F2, 0xE6FFFF])
    private static let slate = ramp([0x12101E, 0x231E38, 0x352E52, 0x4A416C, 0x625888, 0x8179A6, 0xACA6CA])
    private static let scale = ramp([0x1A0709, 0x360E10, 0x5C1816, 0x86281A, 0xAE4020, 0xD4642E, 0xF59A50])
    private static let horn = ramp([0x2A1B14, 0x4C3424, 0x735338, 0x9C7A54, 0xC2A278, 0xE2C99E, 0xFAEBC8])
    private static let bronze = ramp([0x14140F, 0x28291F, 0x3E4233, 0x575E48, 0x747C5E, 0x98A07C, 0xC6CAA4])
    private static let gold = ramp([0x3A2408, 0x6A4310, 0x9C6A1E, 0xCE962E, 0xF0BE4A, 0xFFDF82, 0xFFF6C8])

    private static func noise(_ x: Int, _ y: Int, _ k: Int = 0) -> Int { Int(Tiles.h(x, y, 700 + k) * 1000) }

    // MARK: Drawing

    /// The color of the eyes in each mountain.
    static func glow(_ g: Guardian, in mine: Mine) -> RGBA {
        mine == .old ? look(g).glow : Grade.of(mine.look + g.rawValue + 1).apply(look(g).glow)
    }

    /// `phases`: an ancient, with that many jewels still lit on its crown.
    static func draw(_ g: Guardian, eyes: Eyes, mine: Mine = .old, phases: Int? = nil) -> PixelImage {
        let plain = draw(g, eyes: eyes)
        guard mine != .old || phases != nil else { return plain }
        var c = PixelCanvas(width: size, height: size)
        c.blit(mine == .old ? plain : Grade.of(mine.look + g.rawValue + 1).apply(plain), 0, 0)
        if let phases { ancient(&c, phases: phases, glow: glow(g, in: mine)) }
        return c.image
    }

    /// Older than the mountain: a crown with a jewel for each phase, and runes down the cheeks.
    private static func ancient(_ c: inout PixelCanvas, phases: Int, glow: RGBA) {
        for (x, h) in [(12, 6), (24, 9), (36, 12), (48, 9), (60, 6)] {
            for j in 0..<h { let w = max(1, (h - j) / 3 + 1); c.fill(x - w - 1, 13 - j, w * 2 + 3, 1, ink) }
            for j in 0..<h - 1 { let w = max(0, (h - j) / 3); c.fill(x - w, 13 - j, w * 2 + 1, 1, gold[j > h / 2 ? 5 : 4]); c.plot(x + w, 13 - j, gold[2]) }
        }
        c.fill(5, 13, 62, 9, ink)
        c.fill(6, 14, 60, 7, gold[3])
        c.fill(6, 14, 60, 1, gold[6])
        c.fill(6, 15, 60, 1, gold[5])
        c.fill(6, 20, 60, 1, gold[1])
        for (i, x) in [20, 36, 52].enumerated() {
            let lit = i < phases
            c.oval(x, 17, 4, 3, ink)
            c.oval(x, 17, 3, 2, lit ? RGBA(0xE42954) : RGBA(0x2A2430))
            if lit { c.fill(x - 1, 16, 2, 1, RGBA(0xFFDCB9)) }
        }
        for x in [10, 28, 44, 62] { c.fill(x - 1, 17, 2, 2, gold[1]) }
        for (x, s) in [(8, 1), (63, -1)] {
            let runes = [[(0, 0), (0, 5), (3 * s, 3)], [(3 * s, 0), (0, 3), (3 * s, 5)], [(0, 0), (3 * s, 2), (0, 5)]]
            for (k, r) in runes.enumerated() { c.path(r.map { (x + $0.0, 40 + k * 8 + $0.1) }, glow.mixed(with: RGBA(0xFFFFFF), 0.25)) }
        }
    }

    static func draw(_ g: Guardian, eyes: Eyes) -> PixelImage {
        var c = PixelCanvas(width: size, height: size)
        switch g {
        case .troll: troll(&c)
        case .golem: golem(&c)
        case .wyrm: wyrm(&c)
        case .warden: warden(&c)
        }
        for (i, e) in look(g).eyes.enumerated() { eye(&c, e.x, e.y, g, eyes, right: i == 1) }
        var out = PixelCanvas(width: size, height: size)
        out.outline(c.image)
        return out.image
    }

    private static func eye(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ g: Guardian, _ state: Eyes, right: Bool) {
        let glow = look(g).glow, s = right ? -1 : 1
        c.oval(x, y, 7, 5, ink)
        switch state {
        case .shut:
            c.fill(x - 4, y + 1, 9, 1, glow.scaled(0.45))
        case .open, .angry:
            let hot = state == .angry
            c.oval(x, y + 1, 5, 3, glow.scaled(hot ? 0.95 : 0.7))
            c.oval(x + s, y + 1, 3, 2, hot ? RGBA(0xFFFDE8) : glow)
            if g == .wyrm { c.fill(x + s, y - 1, 1, 5, ink) } else { c.fill(x + s, y, 2, 2, RGBA(0xFFFDE8)) }
            // The lid slants toward the nose.
            for i in 0...10 { c.fill(x - 5 * s + i * s, y - 5 + i * (hot ? 5 : 3) / 10, 1, 2, ink) }
        }
    }

    private static func tooth(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ h: Int, _ w: Int, up: Bool) {
        for i in 0..<h {
            let half = max(0, w * (h - i) / h / 2), yy = up ? y - i : y + i
            c.fill(x - half - 1, yy, half * 2 + 3, 1, ink)
            c.fill(x - half, yy, half * 2 + 1, 1, horn[4])
            c.plot(x - half, yy, horn[6])
            if half > 0 { c.plot(x + half, yy, horn[2]) }
        }
    }

    private static func troll(_ c: inout PixelCanvas) {
        var r = Relief()
        r.dome(6, 38, 7, 11, 9); r.dome(66, 38, 7, 11, 9)       // ears
        r.dome(36, 37, 31, 36, 20, power: 2.6)                  // head
        r.dome(36, 59, 25, 13, 12, base: 9)                     // jaw
        r.dome(15, 46, 10, 9, 9, base: 9); r.dome(57, 46, 10, 9, 9, base: 9)
        r.dent(22, 34, 11, 9, 12); r.dent(50, 34, 11, 9, 12)
        r.dome(21, 25, 15, 6, 10, base: 14); r.dome(51, 25, 15, 6, 10, base: 14)  // brows
        r.dome(36, 41, 8, 12, 12, base: 14)                     // nose
        r.dent(4, 38, 3, 6, 8); r.dent(68, 38, 3, 6, 8)
        r.paint(&c, { x, y in
            // Moss grows on the skull and hangs over the brows.
            y < 11 + noise(x / 4, 0) % 9 || (y > 50 && noise(x / 3, 7) % 9 == 0) ? moss : stone
        }, grain: { x, y in noise(x / 2, y / 2) % 9 == 0 ? -1 : (noise(x, y, 1) % 13 == 0 ? 1 : 0) })
        c.oval(32, 48, 2, 1, ink); c.oval(40, 48, 2, 1, ink)
        c.fill(17, 57, 38, 4, ink)
        c.fill(15, 55, 4, 4, ink); c.fill(53, 55, 4, 4, ink)
        for x in [27, 33, 39, 45] { c.fill(x - 2, 57, 4, 3, horn[3]); c.fill(x - 2, 57, 3, 1, horn[5]) }
        tooth(&c, 20, 60, 13, 6, up: true); tooth(&c, 52, 60, 13, 6, up: true)
        c.path([(47, 8), (44, 13), (47, 17), (45, 22)], stone[1])
        c.path([(12, 52), (15, 56), (13, 60)], stone[1])
    }

    private static func golem(_ c: inout PixelCanvas) {
        // Crystals behind the head, then a face of flat facets.
        let p = [crystal[1], crystal[2], crystal[3], crystal[4], crystal[6]]
        for (x, h, w, k) in [(10, 27, 4, -5), (62, 27, 4, 5), (22, 32, 5, -3), (50, 32, 5, 3), (36, 34, 6, 0)] { c.shard(x, 36, h, w, k, p) }
        let points = (0..<34).map { i in (Double(noise(i, 1, 2) % 72), Double(16 + noise(i, 2, 3) % 56), noise(i, 3, 4) % 4) }
        for y in 17..<71 {
            // An angular head: wide at the cheekbones, narrow at the chin.
            let half = y < 24 ? 20 + (y - 17) * 2 : (y < 46 ? 33 : max(16, 33 - (y - 46) * 3 / 4))
            for x in (36 - half)...(36 + half) where x >= 0 && x < size {
                var best = Double.infinity, second = Double.infinity, tone = 0
                for q in points {
                    let d = pow(Double(x) - q.0, 2) + pow((Double(y) - q.1) * 1.2, 2)
                    if d < best { second = best; best = d; tone = q.2 } else if d < second { second = d }
                }
                let side = x < 36 ? 1 : 0
                var v = 2 + tone / 2 + side + (y < 30 ? 1 : 0) - (y > 58 ? 1 : 0)
                if second.squareRoot() - best.squareRoot() < 0.9 { v += side == 1 ? 1 : -1 }
                if abs(x - 36) > half - 2 { v -= 1 }
                c.plot(x, y, slate[max(1, min(6, v))])
            }
        }
        // Heavy brow, nose ridge and crystal veins.
        for (a, b) in [(9, 34), (63, 38)] {
            c.path([(a, 28), (b, 33)], slate[1], 5); c.path([(a, 26), (b, 31)], slate[5], 2)
        }
        c.path([(36, 32), (33, 47), (39, 47), (36, 32)], slate[1], 2); c.path([(35, 33), (33, 46)], slate[6])
        for v in [[(6, 44), (12, 48), (11, 54), (17, 58)], [(66, 42), (60, 48), (62, 53), (56, 60)], [(36, 18), (38, 23), (35, 27)]] {
            c.path(v, crystal[1], 3); c.path(v, crystal[4]); c.plot(v[1].0, v[1].1, crystal[6])
        }
        c.path([(21, 57), (28, 54), (44, 54), (51, 57), (44, 63), (28, 63), (21, 57)], ink, 2)
        for y in 55...62 { let k = min(y - 53, 64 - y, 5) * 3; c.fill(36 - 8 - k / 2, y, 16 + k, 1, ink) }
        for x in stride(from: 26, through: 46, by: 5) {
            c.path([(x - 1, 55), (x, 59)], crystal[5], 2); c.plot(x, 60, crystal[6])
            c.path([(x + 2, 62), (x + 2, 60)], crystal[3], 2)
        }
        c.glow(36, 59, 14, crystal[4], 0.35)
    }

    private static func wyrm(_ c: inout PixelCanvas) {
        // Horns first: the head covers their roots.
        for s in [-1, 1] {
            for i in 0..<24 {
                let t = Double(i) / 23, x = 36 + s * roundInt(14 + 19 * sin(t * 1.9)), y = roundInt(19 - 17 * t), w = max(1, 5 - i / 5)
                c.oval(x, y, w, max(1, w - 1), ink)
                c.oval(x, y, max(0, w - 1), max(1, w - 2), horn[i % 5 == 0 ? 2 : 4])
                c.plot(x - 1, y - 1, horn[6])
            }
        }
        var r = Relief()
        r.dome(36, 28, 32, 21, 15, power: 2.2)                  // skull
        r.dome(12, 40, 12, 12, 10); r.dome(60, 40, 12, 12, 10)  // jaw joints
        r.dome(36, 52, 23, 19, 16, base: 6, power: 2.4)         // snout
        r.dome(36, 34, 8, 26, 12, base: 12)                     // ridge
        r.dent(19, 29, 11, 8, 12); r.dent(53, 29, 11, 8, 12)
        r.dome(18, 20, 14, 5, 9, base: 12); r.dome(54, 20, 14, 5, 9, base: 12)
        r.dome(26, 47, 6, 5, 7, base: 18); r.dome(46, 47, 6, 5, 7, base: 18)  // nostrils
        r.paint(&c, { _, _ in scale }, grain: { x, y in
            // Overlapping scales: a dark rim every 5×4 pixels, shifted on alternate rows.
            let row = y / 4, u = (x + (row % 2) * 3) % 6, v = y % 4
            if v == 3 || (v == 2 && (u == 0 || u == 5)) { return -1 }
            return v == 0 && u == 2 ? 1 : 0
        })
        c.oval(26, 48, 3, 2, ink); c.oval(46, 48, 3, 2, ink)
        c.plot(26, 48, RGBA(0xFF6A20)); c.plot(46, 48, RGBA(0xFF6A20))
        // The mouth, with the fire behind the teeth.
        for x in 11...61 {
            let d = abs(x - 36), y = 58 + (d > 17 ? (17 - d) / 2 : (d % 9 < 2 ? 1 : 0))
            c.fill(x, y, 1, d > 20 ? 2 : 6, ink)
            if d < 19 { c.fill(x, y + 2, 1, 3, RGBA(d < 10 ? 0xFF9A2A : 0xD8481A)) }
            if d < 12 { c.plot(x, y + 3, RGBA(0xFFE08A)) }
        }
        for x in [20, 27, 45, 52] { tooth(&c, x, 57, 9, 4, up: false) }
        for x in [33, 39] { tooth(&c, x, 58, 6, 3, up: false) }
        c.glow(36, 62, 18, RGBA(0xFF7A20), 0.35)
    }

    private static func warden(_ c: inout PixelCanvas) {
        // A dwarven mask of bronze and gold: helmet, face plate and a beard of slabs.
        var r = Relief()
        r.dome(36, 34, 33, 33, 16, power: 3.2)
        r.dome(36, 14, 9, 14, 8, base: 12)                      // crest
        r.dome(8, 36, 8, 16, 8, base: 8, power: 3); r.dome(64, 36, 8, 16, 8, base: 8, power: 3)
        r.dent(23, 33, 12, 8, 10); r.dent(49, 33, 12, 8, 10)
        r.dome(36, 38, 6, 13, 9, base: 14, power: 2.5)
        r.paint(&c, { _, _ in bronze }, grain: { x, y in noise(x / 3, y / 2) % 11 == 0 ? -1 : 0 })
        // Beard: five slabs, longest in the middle.
        for (i, x) in [10, 22, 36, 50, 62].enumerated() {
            let d = abs(i - 2), w = 6, bottom = 71 - d * 5, top = 48 - d * 3
            for y in top...bottom {
                let cut = max(0, y - (bottom - w))
                c.fill(x - w + cut, y, (w - cut) * 2 + 1, 1, bronze[(y - top) % 8 == 7 ? 1 : 3])
                c.plot(x - w + cut, y, bronze[5]); c.plot(x + w - cut, y, bronze[1])
            }
            c.path([(x, top + 3), (x, bottom - 6)], gold[2], 3)
            c.path([(x - 1, top + 3), (x - 1, bottom - 6)], gold[5])
        }
        // Gold band, rivets and runes.
        for x in 6...66 {
            let y = 21 + abs(x - 36) / 9
            c.fill(x, y, 1, 5, gold[1]); c.fill(x, y, 1, 3, gold[3]); c.plot(x, y, gold[5])
            if (x - 36) % 10 == 0 { c.fill(x - 1, y + 1, 2, 2, gold[6]) }
        }
        c.path([(36, 2), (36, 19)], gold[2], 3); c.path([(35, 2), (35, 19)], gold[5])
        c.path([(17, 47), (28, 44), (36, 49), (44, 44), (55, 47)], gold[1], 4)
        c.path([(17, 46), (28, 43), (36, 48), (44, 43), (55, 46)], gold[4], 2)
        for (x, s) in [(14, 1), (58, -1)] {
            c.path([(x, 9), (x + 4 * s, 13), (x, 17)], gold[3]); c.path([(x + 4 * s, 9), (x + 4 * s, 17)], gold[3])
        }
        c.path([(33, 27), (36, 24), (39, 27), (36, 30), (33, 27)], RGBA(0x6FE9FF), 2)
        c.plot(36, 27, RGBA(0xFFFFFF))
    }

    // MARK: Relics

    /// 12×12, like the shop icons.
    private static let relicRows: [Relic: [String]] = [
        .knuckle: ["............", "..kkkkkkk...", ".kGPkGPkGk..", ".kPPkPPkPPk.", ".kPPkPPkPPk.", ".kPpkPpkPpk.",
                   ".kkkkkkkkPk.", ".kGPPPPPPPk.", ".kPPPPPPpk..", "..kPPPPpk...", "..kUPPUpk...", "...kkkkk...."],
        .echo: [".....kk.....", "....kwCk....", "....kCCk....", "...kwCCck...", ".k.kCCCck.k.", "kCkkCCCckkCk",
                "kCckCCCckCck", "kCckCCcckCck", ".kckCCcckck.", "..kkkcckkk..", ".kPPPPPPppk.", "..kkkkkkkk.."],
        .horn: ["............", "..........kk", ".kkk.....kNk", "kYyk....kNNk", "kYNNkkkkNNk.", ".kNNYNNNNk..",
                ".kNNYNNNsk..", "..kNYNNsk...", "...kkkkk....", "............", "............", "............"],
        .fuse: ["............", ".........T..", "........TwT.", ".......kkT..", "..kkkkkHk...", ".kHhHhHhkk..",
                ".kkkkkkkHhk.", ".kHhHhHhkhk.", ".kkkkkkkHhk.", ".kHhHhHhkk..", "..kkkkkkk...", "............"],
        .fang: ["............", "..kkkkkk....", ".kOOOOOtk...", ".ktNNNNtk...", "..kwNNNk....", "..kwNNNk....",
                "...kwNNk....", "...kwNNNk...", "....kwNNk...", ".....kwNNk..", "......kkwk..", "........k..."],
        .compass: ["....kkkk....", "..kkYYYYkk..", ".kYLNNNNYyk.", ".kYNNNNrNyk.", "kYNNNNrrNNyk", "kYNNNrrNNNyk",
                   "kYNNNppNNNyk", "kYNNppNNNNyk", ".kYNpNNNNyk.", ".kyYNNNNyyk.", "..kkyyyykk..", "....kkkk...."],
        .hourglass: [".kkkkkkkkkk.", ".kYYLYYYYyk.", "..kkkkkkkk..", "..kwTTTTCk..", "...kwTTCk...", "....kTTk....",
                     "....kTCk....", "...kwTCCk...", "..kwTTTTCk..", "..kkkkkkkk..", ".kYYLYYYYyk.", ".kkkkkkkkkk."],
        .tongs: ["..kk....kk..", ".kGgk..kGgk.", ".kGgk..kGgk.", "..kGgkkGgk..", "...kGggGk...", "....kYYk....",
                 "...kGkkgk...", "..kGk..kgk..", "..kGk..kgk..", "..kGkttkgk..", "...kkOTkk...", ".....kk....."],
        .banner: [".kk.........", "kYYk........", ".kHkkkkkkkk.", ".kHkRRRRRRk.", ".kHkRYRRYRk.", ".kHkRRYYRRk.",
                  ".kHkRRYYRk..", ".kHkRYRRYRk.", ".kHkRRRRRRk.", ".kHkkkkkkkk.", ".kHk........", ".kkk........"],
        .heart: ["............", "..kkk..kkk..", ".kTOOkkOOtk.", "kTwOOOOOOttk", "kTOOOLLOOttk", "kOOOLwwLOttk",
                 ".kOOOLLOttk.", "..kOOOOttk..", "...kOOttk...", "....kOtk....", ".....kk.....", "............"],
        .tankard: ["..w.ww......", ".kwwwwwkk...", "kwwNwwNwwk..", "kkwkwwkkkkkk", "kGPkkPPPpk.k", "kYYYYYYYyk.k",
                   "kGPPPPPPpk.k", "kGPPPPPPpk.k", "kYYYYYYYykkk", "kGPPPPPPpk..", "kPpppppppk..", ".kkkkkkkk..."],
        .lens: ["..kkkkk.....", ".kYYYYYk....", "kYCwCCCYk...", "kYwCCCcYk...", "kYCCCCcYk...", "kYCCCccYk...",
                "kYCccccYk...", ".kYYYYYkk...", "..kkkkkHhk..", ".......kHhk.", "........kHhk", ".........kk."],
        .key: ["..kkkk......", ".kYYYYk.....", "kYLkkYYk....", "kYk..kYk....", "kYk..kYk....", "kYYkkYYk....",
               ".kYYYYYYk...", "..kkkkYYYk..", ".....kkYYYk.", "....kYkkYYYk", ".....k.kYkYk", "........k.k."],
        .strongbox: ["............", "..kkkkkkkk..", ".kGPPPPPPpk.", "kGPPPPPPPPpk", "kYYYYYYYYYyk", "kGPPkYYkPPpk",
                     "kGPPkYkkPPpk", "kGPPkYYkPPpk", "kGPPPkkPPPpk", "kYYYYYYYYYyk", "kpppppppppPk", ".kkkkkkkkkk."],
        .crown: ["............", "k....kk....k", "Yk..kCCk..kY", "kYk.kCck.kYk", "kYYkkYYkkYYk", "kLYYYYYYYYyk",
                 "kLYYYYYYYYyk", "kYYrYYCYYryk", "kYYYYYYYYYyk", "kyyyyyyyyyyk", ".kkkkkkkkkk.", "............"],
    ]

    static let relics: [Relic: PixelImage] = relicRows.mapValues { PixelImage(rows: $0, palette: Pal.base) }

    /// The outline of a relic still to be found.
    static let shadows: [Relic: PixelImage] = relics.mapValues { img in
        var s = img
        for i in s.pixels.indices where s.pixels[i].a > 0 { s.pixels[i] = RGBA(0x45475A) }
        return s
    }
}
