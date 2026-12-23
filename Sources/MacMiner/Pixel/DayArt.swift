import Foundation
import MacMinerCore

/// The drawing on the sheet of a day: the things of the game, as somebody of the crew would sketch them in pencil.
@MainActor enum DayArt {
    static let width = 72, height = 46
    private static let ground = 42
    static let paper = RGBA(0xEDE3CC), lead = RGBA(0x3B3A44)
    private static var cache: [DayPage: PixelImage] = [:]

    static func drawing(_ p: DayPage) -> PixelImage {
        if let i = cache[p] { return i }
        if cache.count > 60 { cache = [:] }
        let i = sketch(scene(p), key: p.day)
        cache[p] = i
        return i
    }

    /// Four strengths of pencil on paper; colors become shades, and shades become hatching.
    private static func sketch(_ img: PixelImage, key: Int) -> PixelImage {
        var c = PixelCanvas(width: width, height: height)
        for y in 0..<height {
            for x in 0..<width {
                let v = img[x, y], grain = Tiles.h(x, y, 40 + key % 7)
                c.plot(x, y, paper.scaled(0.97 + 0.04 * grain))
                guard v.a > 0 else { continue }
                let l = (0.3 * Double(v.r) + 0.59 * Double(v.g) + 0.11 * Double(v.b)) / 255
                let mark: Double = l < 0.16 ? 0.92 : l < 0.36 ? ((x + y) % 2 == 0 ? 0.72 : 0.42) : l < 0.6 ? ((x + y) % 3 == 0 ? 0.5 : 0.14) : 0
                if mark > 0 { c.plot(x, y, lead.alpha(mark * (0.85 + 0.15 * grain))) }
            }
        }
        return c.image
    }

    private static func half(_ i: PixelImage) -> PixelImage {
        var c = PixelCanvas(width: i.width / 2, height: i.height / 2)
        for y in 0..<c.height { for x in 0..<c.width {
            let four = [i[2 * x, 2 * y], i[2 * x + 1, 2 * y], i[2 * x, 2 * y + 1], i[2 * x + 1, 2 * y + 1]].filter { $0.a > 0 }
            if four.count > 1 { c.plot(x, y, four.min { Int($0.r) + Int($0.g) + Int($0.b) < Int($1.r) + Int($1.g) + Int($1.b) }!) }
        } }
        return c.image
    }

    private static func scene(_ p: DayPage) -> PixelImage {
        var c = PixelCanvas(width: width, height: height)
        let n = p.subject, what = n.what ?? "", dark = RGBA(0x15131A), mid = RGBA(0x5A5A60), light = RGBA(0x85858C)
        func dwarf(_ who: Int, _ s: MinerArt.Stance, _ x: Int, _ h: MinerArt.Held = .nothing, left: Bool = false) {
            c.blit(MinerArt.figure(who, s, holding: h), x - MinerArt.figureX, ground - MinerArt.figureFloor, flip: left)
        }
        func big(_ i: PixelImage, _ x: Int, bottom: Int) {
            for yy in 0..<i.height * 2 { for xx in 0..<i.width * 2 { c.plot(x + xx, bottom - 2 * i.height + yy, i[xx / 2, yy / 2]) } }
        }
        func line(_ y: Int) { for x in 3..<width - 3 where (x * 7) % 11 > 1 { c.plot(x, y + (x % 17 == 0 ? 1 : 0), mid) } }
        func rays(_ x: Int, _ y: Int) { for a in 0..<8 { let t = Double(a) * .pi / 4; c.line(x + roundInt(11 * cos(t)), y + roundInt(11 * sin(t)), x + roundInt(14 * cos(t)), y + roundInt(14 * sin(t)), dark) } }
        func mountain(_ x: Int, _ top: Int) {
            c.line(x, top, x - 24, ground, dark); c.line(x, top, x + 24, ground, dark)
            for i in stride(from: 4, to: 24, by: 5) { c.line(x + i, top + i * (ground - top) / 24 + 1, x + i - 5, min(ground, top + i * (ground - top) / 24 + 12), light) }
        }
        line(ground)
        switch n.kind {
        case .guardian, .ancient:
            let g = Guardian.allCases.first { g in Mine.allCases.contains { what.contains(g.name(in: $0)) } } ?? .troll
            c.blit(half(GuardianArt.draw(g, eyes: .open)), 34, ground - 37)
            dwarf(1, .stand, 16)
        case .relic:
            if let r = Relic.allCases.first(where: { $0.name == what }) { big(GuardianArt.relics[r]!, 38, bottom: 30); rays(48, 18) }
            dwarf(2, .stretch, 17)
        case .find:
            if let f = Find.allCases.first(where: { $0.name == what }), let i = FindArt.icons[f] { big(i, 38, bottom: ground - 6); c.fill(35, ground - 6, 32, 2, dark) }
            dwarf(3, .stand, 17, .book)
        case .firstGem, .diamond:
            let g = GemType.allCases.first { $0.name == what } ?? .diamond
            big(Sprites.gemIcon(g), 40, bottom: 30); rays(51, 19)
            dwarf(2, .stretch, 17)
        case .expedition, .map:
            mountain(52, 12)
            dwarf(Den.scout, .walk(0), 20, .pack)
        case .mine, .biome, .tunnel:
            mountain(46, 6)
            c.oval(46, ground - 8, 6, 7, dark); c.fill(40, ground - 8, 13, 9, dark)
            dwarf(0, .walk(0), 16)
        case .rebirth, .trial:
            // A stake in the ground, and the morning.
            c.oval(52, 22, 7, 7, dark); c.oval(52, 22, 6, 6, paper); rays(52, 22)
            c.fill(35, ground - 14, 2, 14, dark); c.fill(31, ground - 14, 10, 5, dark); c.fill(32, ground - 13, 8, 3, paper)
            for x in [30, 42, 47, 58, 64] { c.line(x, ground, x - 1, ground - 4, dark); c.line(x + 1, ground, x + 3, ground - 3, dark) }
            dwarf(0, .stand, 16)
        case .pip, .stranger:
            c.blit(PipArt.image(.canary, n.kind == .pip ? .sing : .back), 12, ground - PipArt.feetY)
            if n.kind == .pip { c.blit(PipArt.note, 42, 10); c.blit(PipArt.note, 52, 17) } else { c.oval(58, 16, 3, 3, dark); c.oval(58, 16, 2, 2, paper); for r in [6, 9] { for a in 0..<10 where a % 2 == 0 { let t = Double(a) * .pi / 5; c.plot(58 + roundInt(Double(r) * cos(t)), 16 + roundInt(Double(r) * sin(t)), dark) } } }
        case .mole:
            big(Ambience.mole(look: 0, lid: true), 22, bottom: ground)
        case .grotto:
            for (x, h, w) in [(16, 14, 7), (30, 23, 10), (46, 16, 8), (59, 10, 6)] { c.fill(x - 1, ground - h, 3, h, mid); c.oval(x, ground - h, w, w / 2 + 1, dark); c.oval(x - 1, ground - h - 1, w - 2, w / 2 - 1, light); c.fill(x - w, ground - h + 1, 2 * w + 1, w / 2 + 1, RGBA.clear) }
        case .page, .oath, .rank:
            c.fill(38, 7, 26, 31, dark); c.fill(39, 8, 24, 29, paper)
            for (i, w) in [16, 19, 13, 18, 9].enumerated() { c.fill(42, 13 + i * 4, w, 1, mid) }
            if n.kind != .page { c.oval(57, 33, 4, 4, dark); c.oval(57, 33, 2, 2, light) }
            dwarf(3, .stand, 17, .book)
        case .gift, .combo:
            big(NotchArt.pack, 40, bottom: ground); rays(51, 32)
            dwarf(1, .stretch, 17)
        case .road:
            for (x, y, w) in [(44, 34, 18), (48, 26, 14), (52, 18, 10)] { c.fill(x, y, w, 8, dark); c.fill(x + 1, y + 1, w - 2, 6, paper); c.fill(x + w / 2, y, 1, 8, dark) }
            for (x, y) in [(38, 38), (41, 30), (35, 33), (45, 22)] { c.fill(x, y, 3, 3, mid) }
            dwarf(1, .stand, 17)
        case .hire, .dwarf, .trade:
            dwarf(1, .stand, 20, .mug); dwarf(0, .stand, 50, .mug, left: true)
            for x in [34, 36, 38] { c.line(x, 14, x + (x - 36) * 2, 9, dark) }
        case .shift, .away, .tale:
            dwarf(n.kind == .tale ? 3 : 0, .sit, 16, n.kind == .tale ? .book : .mug)
            dwarf(n.kind == .away ? 3 : 1, .sit, 56, .mug, left: true)
            if n.kind == .shift { c.blit(NotchArt.lantern(level: 5, lit: true), 32, ground - NotchArt.lantern(level: 5, lit: true).height) } else { let f = DenArt.fire(1); for y in 0..<f.height { for x in 0..<f.width where f[x, y].a > 0 { c.plot(23 + x, ground - 29 + y, f[x, y].scaled(0.55)) } } }
        }
        return c.image
    }
}
