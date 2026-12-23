import Foundation
import MacMinerCore

/// What the game has left in the den, and what the season brings. Drawn into the room before the fire lights it.
enum KeepArt {
    private static let wood = VillageArt.wood, stone = VillageArt.stone, gold = VillageArt.gold, ink = VillageArt.ink
    /// Where the tree, the pumpkin and the candle stand.
    static let corner = (x: 147, y: 76)

    /// Where each thing answers to the pointer, in art pixels.
    static func rect(_ k: Keepsake) -> (x: Int, y: Int, w: Int, h: Int) {
        switch k {
        case .rug: (64, 77, 84, 8)
        case .tally: (124, 9, 8, 36)
        case .trophy: (108, 9, 16, 17)
        case .frost: (86, 9, 14, 11)
        case .tide: (86, 22, 14, 11)
        case .seal: (10, 9, 14, 17)
        case .hand: (50, 23, 9, 10)
        case .plan: (59, 26, 11, 7)
        case .stone: (112, 29, 9, 11)
        case .key: (70, 34, 7, 11)
        case .cage: (168, 61, 15, 17)
        }
    }
    static func rect(_ f: Feast) -> (x: Int, y: Int, w: Int, h: Int) {
        switch f {
        case .winter: (corner.x - 11, corner.y - 34, 22, 34)
        case .miners: (corner.x - 6, corner.y - 18, 12, 18)
        case .pumpkins: (corner.x - 8, corner.y - 14, 16, 15)
        case .birthday: (36, 71, 14, 12)
        }
    }

    /// Under everything: the rug.
    static func rug(_ c: inout PixelCanvas) {
        let r = VillageArt.redTile, y = 78
        for (i, k) in [1, 3, 4, 3, 1].enumerated() { c.fill(66 - i, y + i, 80 + 2 * i, 1, r[k]) }
        for x in stride(from: 74, to: 142, by: 9) { c.plot(x, y + 2, gold[3]); c.fill(x - 1, y + 3, 3, 1, gold[2]) }
        for i in 0..<5 { c.plot(65 - i, y + i, gold[2]); c.plot(146 + i, y + i, gold[2]) }
    }

    static func draw(_ c: inout PixelCanvas, _ keeps: [Keepsake], rebirths: Int, trophy: Guardian?) {
        for k in keeps {
            let r = rect(k)
            switch k {
            case .rug: break
            case .tally:
                // The fifth is longer, like everywhere somebody waits. The post has room for seventeen.
                for i in 0..<min(17, rebirths) { c.fill(i % 5 == 4 ? 125 : 126, 11 + 2 * i, i % 5 == 4 ? 6 : 3, 1, i % 5 == 4 ? wood[6] : wood[0]) }
            case .trophy:
                c.fill(r.x + 1, r.y, 14, 16, ink); c.fill(r.x + 2, r.y + 1, 12, 14, wood[2]); c.fill(r.x + 2, r.y + 1, 12, 1, wood[4])
                switch trophy {
                case .golem: c.blit(PixelImage(rows: ["...k...", "..kCk..", "..kCck.", ".kCCck.", ".kwCck.", "kCCcck.", "kCCcck.", "kCcccck", ".kkkkk."], palette: Pal.base), r.x + 4, r.y + 3)
                case .wyrm: c.blit(PixelImage(rows: ["kk......", "kNk.....", "kNNk....", ".kNNk...", ".kNNNkk.", "..kNNNNk", "...kNHHk", "....kkkk"], palette: Pal.base), r.x + 4, r.y + 4)
                case .warden: c.blit(PixelImage(rows: ["kkkkkkkk", "kYYYYYyk", "kYkYYkyk", "kYYYYYyk", "kyYYYyyk", ".kyYyyk.", "..kyyk..", "...kk..."], palette: Pal.base), r.x + 4, r.y + 4)
                default: c.blit(PixelImage(rows: ["kkkkkk.", "kNNNNk.", "kNNNNk.", ".kNNNk.", ".kNNk..", ".kNNk..", "..kNk..", "..kk..."], palette: Pal.base), r.x + 5, r.y + 4)
                }
            case .frost, .tide:
                let sky = k == .frost ? RGBA(0xBFE0F2) : RGBA(0x2F7E86), hill = k == .frost ? RGBA(0xF4FAFF) : RGBA(0x7AC7B8), low = k == .frost ? RGBA(0x7FA8C8) : RGBA(0x1B4B58)
                c.fill(r.x, r.y, 14, 11, ink); c.fill(r.x + 1, r.y + 1, 12, 9, gold[2]); c.fill(r.x + 1, r.y + 1, 12, 1, gold[3]); c.fill(r.x + 2, r.y + 2, 10, 7, sky)
                if k == .frost {
                    for i in 0..<5 { c.fill(r.x + 6 - i, r.y + 4 + i, 2 * i + 1, 1, i < 2 ? hill : low) }
                } else {
                    c.fill(r.x + 2, r.y + 6, 10, 3, low); for x in [3, 7, 11] { c.plot(r.x + x, r.y + 5, hill) }
                    c.fill(r.x + 6, r.y + 3, 2, 3, hill); c.fill(r.x + 5, r.y + 6, 4, 1, wood[5])
                }
            case .seal:
                c.fill(r.x + 1, r.y, 12, 14, ink); c.fill(r.x + 2, r.y + 1, 10, 12, VillageArt.canvas[5])
                for (y, w) in [(3, 7), (5, 8), (7, 5)] { c.fill(r.x + 3, r.y + y, w, 1, VillageArt.canvas[2]) }
                c.oval(r.x + 9, r.y + 11, 3, 3, VillageArt.banner[1]); c.oval(r.x + 9, r.y + 11, 2, 2, VillageArt.banner[3]); c.plot(r.x + 8, r.y + 10, VillageArt.banner[4])
                c.line(r.x + 7, r.y + 14, r.x + 6, r.y + 16, VillageArt.banner[2]); c.line(r.x + 11, r.y + 14, r.x + 12, r.y + 16, VillageArt.banner[2])
            case .hand:
                c.blit(PixelImage(rows: [".k.k.k..", "kGkGkGk.", "kGkGkGk.", "kGGGGGkk", "kGGGGGGk", ".kGGGgk.", ".kGGgk..", ".kGGgk..", ".kkkkk.."], palette: Pal.base), r.x, 24)
            case .plan:
                c.fill(r.x, 28, 11, 5, ink); c.fill(r.x + 1, 29, 9, 3, VillageArt.canvas[5]); c.fill(r.x + 1, 31, 9, 1, VillageArt.canvas[3]); c.fill(r.x + 4, 28, 2, 5, VillageArt.banner[3])
            case .stone:
                c.fill(116, 26, 1, 5, VillageArt.canvas[3])
                c.blit(PixelImage(rows: ["..kkk..", ".kCwCk.", "kCCCcck", "kCCccck", ".kCcck.", "..kck..", "...k..."], palette: Pal.base.merging(["C": RGBA(0x4D8BFF), "c": RGBA(0x22489E)]) { $1 }), 113, 31)
            case .key:
                c.plot(73, 33, stone[5])
                c.blit(PixelImage(rows: [".kkk.", "kYYYk", "kYkYk", "kYYyk", ".kYk.", ".kYk.", ".kYyk", ".kYk.", ".kYyk", "..kk."], palette: Pal.base), 71, 34)
            case .cage:
                let w = gold[3], d = gold[1], x = r.x + 7
                c.oval(x, 69, 6, 7, ink.alpha(0.45))
                for (dx, top) in [(-6, 68), (-3, 64), (0, 63), (3, 64), (6, 68)] { c.fill(x + dx, top, 1, 77 - top, dx < 3 ? w : d) }
                c.fill(x - 6, 76, 13, 2, d); c.fill(x - 6, 70, 13, 1, d); c.fill(x - 2, 62, 5, 1, w); c.fill(x, 60, 1, 2, w)
                // The door is open, the swing is empty.
                c.fill(x + 1, 71, 5, 5, RGBA(0x0D0A12)); c.fill(x + 6, 71, 3, 1, w); c.fill(x + 8, 71, 1, 5, w); c.fill(x - 3, 67, 5, 1, wood[5])
            }
        }
    }

    // MARK: The season

    static func draw(_ c: inout PixelCanvas, _ feasts: [Feast]) {
        let (x, y) = corner
        for f in feasts {
            switch f {
            case .winter:
                c.fill(x - 2, y - 5, 4, 5, wood[2]); c.fill(x - 6, y - 3, 12, 3, wood[3]); c.fill(x - 6, y - 3, 12, 1, wood[5])
                // Three skirts, and a lean to the left that nobody mentions.
                let g = [RGBA(0x16301F), RGBA(0x24503A), RGBA(0x36704A), RGBA(0x559260)]
                for (top, h, w) in [(-14, 9, 11), (-22, 10, 8), (-30, 10, 5)] {
                    for j in 0..<h {
                        let half = max(1, w * (j + 1) / h), cx = x - (-(top + j)) / 11
                        c.fill(cx - half, y + top + j, 2 * half + 1, 1, g[1]); c.fill(cx - half + 1, y + top + j, half, 1, g[2])
                        if j % 3 == 1 { c.plot(cx - half / 2, y + top + j, g[3]) }
                        if j == h - 1 { c.fill(cx - half, y + top + j, 2 * half + 1, 1, g[0]) }
                    }
                }
            case .miners:
                c.fill(x - 6, y - 7, 12, 7, wood[2]); c.fill(x - 7, y - 8, 14, 2, wood[4])
                c.fill(x - 2, y - 15, 4, 7, VillageArt.canvas[6]); c.fill(x + 1, y - 15, 1, 7, VillageArt.canvas[4]); c.fill(x - 3, y - 9, 6, 1, stone[4])
            case .pumpkins:
                let o = [RGBA(0x7A3410), RGBA(0xC9601C), RGBA(0xEE8A2C)]
                c.oval(x, y - 5, 8, 6, ink); c.oval(x, y - 5, 7, 5, o[1]); c.oval(x - 2, y - 6, 4, 4, o[2]); c.fill(x - 4, y - 9, 1, 8, o[0]); c.fill(x + 4, y - 9, 1, 8, o[0])
                c.fill(x - 1, y - 13, 2, 3, VillageArt.leaf[2])
            case .birthday:
                let r = rect(.birthday), flags = [VillageArt.redTile[4], gold[3], VillageArt.blueTile[4], VillageArt.leaf[4]]
                for (i, fx) in stride(from: 40, to: 126, by: 8).enumerated() {
                    c.fill(fx - 1, 8, 8, 1, VillageArt.canvas[3])
                    for j in 0..<4 { c.fill(fx + (j + 1) / 2, 9 + j, 5 - 2 * ((j + 1) / 2), 1, flags[i % 4]) }
                }
                c.fill(r.x, r.y + 4, 14, 8, ink); c.fill(r.x + 1, r.y + 5, 12, 6, wood[4]); c.fill(r.x + 1, r.y + 5, 12, 2, VillageArt.canvas[6]); c.fill(r.x + 1, r.y + 9, 12, 1, VillageArt.redTile[4])
                for k in [3, 7, 11] { c.plot(r.x + k, r.y + 7, VillageArt.canvas[6]); c.fill(r.x + k, r.y + 2, 1, 2, VillageArt.blueTile[5]) }
                // One slice is gone already.
                c.fill(r.x + 11, r.y + 5, 2, 6, RGBA(0x07060C).alpha(0.55))
            }
        }
    }

    /// What shines by itself, after the fire has done its part.
    static func lights(_ c: inout PixelCanvas, _ feasts: [Feast], gems: [GemType]) {
        let (x, y) = corner
        for f in feasts {
            switch f {
            case .winter:
                let own = gems.isEmpty ? [.quartz] : gems
                for (i, p) in [(-7, -7), (0, -8), (6, -7), (-4, -11), (3, -12), (-5, -16), (1, -17), (-1, -21), (-4, -24)].enumerated() {
                    let g = Pal.gem(own[i % own.count])
                    c.glow(x + p.0, y + p.1, 3, g.main, 0.35); c.fill(x + p.0, y + p.1, 2, 1, g.main); c.fill(x + p.0, y + p.1 + 1, 2, 1, g.dark)
                }
                c.glow(x - 3, y - 32, 5, VillageArt.warm[4], 0.6)
                c.fill(x - 4, y - 32, 3, 1, VillageArt.warm[5]); c.fill(x - 3, y - 33, 1, 3, VillageArt.warm[6])
            case .miners: flame(&c, x - 1, y - 17, 12)
            case .pumpkins:
                c.glow(x, y - 5, 12, VillageArt.warm[2], 0.45)
                for dx in [-4, 2] { c.fill(x + dx, y - 7, 2, 2, VillageArt.warm[4]) }
                c.fill(x - 4, y - 3, 9, 1, VillageArt.warm[4]); c.plot(x - 5, y - 4, VillageArt.warm[4]); c.plot(x + 5, y - 4, VillageArt.warm[4]); c.plot(x + 1, y - 3, ink)
            case .birthday: let r = rect(.birthday); for k in [3, 7, 11] { flame(&c, r.x + k, r.y + 1, 4) }
            }
        }
    }
    private static func flame(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ reach: Int) {
        c.glow(x, y, reach, VillageArt.warm[3], 0.5)
        c.plot(x, y, VillageArt.warm[5]); c.plot(x, y - 1, VillageArt.warm[3])
    }
}
