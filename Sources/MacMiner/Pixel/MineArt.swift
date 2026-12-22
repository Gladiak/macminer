import Foundation
import MacMinerCore

/// Paint the scenery in world pixels. The detailed blocks, gems and crew use
/// two samples per world pixel, with nearest filtering throughout.
enum MineArt {
    private static func noise(_ x: Int, _ y: Int) -> Int {
        var v = UInt32(truncatingIfNeeded: x &* 7_142_327 &+ y &* 122557 &+ 3495)
        v = (v ^ (v >> 16)) &* 0x7feb_352d
        v = (v ^ (v >> 15)) &* 0x846c_a68b
        return Int(v ^ (v >> 16))
    }
    private static func palette(_ a: [UInt32]) -> [RGBA] { a.map { RGBA($0) } }
    private static let rock = [
        palette([0x21121a, 0x391b25, 0x57272a, 0x763528, 0x9d4c30, 0xc87540, 0xffbb60]),
        palette([0x0b111e, 0x171d30, 0x242f42, 0x344962, 0x496581, 0x7794ad, 0xb7d2d7]),
        palette([0x100d26, 0x221740, 0x342457, 0x493374, 0x664a95, 0x9d75c4, 0xe39cfd]),
        palette([0x100d19, 0x1e1321, 0x33202c, 0x4e2c32, 0x764035, 0xb55934, 0xff9b48]),
        palette([0x06161e, 0x10212a, 0x173338, 0x234849, 0x38625c, 0x709076, 0xcfbe77]),
    ]
    private static let accents = [
        palette([0x233620, 0x3e6026, 0x71a439, 0xbce453, 0xfff995]),
        palette([0x532c30, 0x93492b, 0xdd783d, 0xffb550, 0xffea9b]),
        palette([0x3f218a, 0x6a2fe3, 0xba58ff, 0xfb9bff, 0xffebff]),
        palette([0x821f18, 0xed3c0e, 0xff7716, 0xffc337, 0xfffba6]),
        palette([0x644022, 0xb77527, 0xdfa637, 0xffda62, 0xffffae]),
    ]
    private static let aqua = palette([0x0b3d60, 0x09689a, 0x0db7ce, 0x63f9ee, 0xebffff])
    private static let lamps = [(45, 22), (136, 22)]
    private static let earth: [[RGBA]] = [
        palette([0x281a14, 0x443020, 0x633f27, 0x855634, 0xa47242, 0xc3905e, 0xecc78c]),
        palette([0x171820, 0x2d303a, 0x404550, 0x59606b, 0x78838b, 0xa6aaac, 0xe3ddc1]),
        palette([0x17182b, 0x2d2845, 0x3c3858, 0x544e77, 0x75709d, 0xa09acb, 0xe0d5f5]),
        palette([0x191319, 0x2c2223, 0x433334, 0x634849, 0x85574a, 0xb8784b, 0xffcb71]),
        palette([0x0f2324, 0x1b3737, 0x2e4c47, 0x496759, 0x67826d, 0xa1ad7f, 0xeaca83]),
    ]
    private static let foliage = palette([0x22260e, 0x35451c, 0x506323, 0x708731, 0x93af3e, 0xbcd04f, 0xedee85])

    // MARK: Tile details
    private static func pebble(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ p: [RGBA], _ key: Int) {
        for j in 0..<h {
            let start = max(0, 2 - j, 1 - (h - 1 - j))
            let end = w - max(0, 1 - j, 2 - (h - 1 - j))
            for i in start..<end {
                var v = 3 + (key % 3 - 1)
                if i == start || j == 0 { v += 1 }
                if i == end - 1 || j == h - 1 { v -= 2 }
                if i + j < h / 2 { v += 1 }
                c.plot(x + i, y + j, p[min(6, max(0, v))])
            }
        }
    }
    static func slab(_ biome: Biome, variant k: Int, surface: Bool) -> PixelImage {
        var c = PixelCanvas(width: 24, height: 24)
        let t = biome.style
        let shift = Double(biome.cycle) * 23
        let p = shift == 0 ? earth[t] : earth[t].map { $0.hueRotated(shift) }
        let a = accents[t]
        let r = noise(t, k)
        c.clear(p[0])
        for y in 1...22 {
            for x in 1...22 {
                let u = x + y
                let v = 23 - x + y
                let l = min(u, 46 - u, v, 46 - v)
                if l < (t == 4 ? 3 : 4) { continue }
                let n = noise((x + y / 4) / 5 + k, y / 4)
                var shade = (n % 4 == 0 ? 4 : 3)
                if t == 0 { shade = y < 10 ? 3 : 2 }
                if t == 1 || t == 3 {
                    shade = (2 * y + x + r % 11) / 13 % 2 + 3
                    if (r % 4 == 0 || r % 4 == 1) && y > 3 { shade = (n % 3 == 0 ? 4 : 3) - (y > 14 ? 1 : 0) }
                }
                if t == 2 {
                    shade = ((2 * x + y + r % 7) / 12) % 3 + 2
                    if r % 4 == 0 { shade = (x + y > 24 ? 2 : 3) }
                }
                if t == 4 { shade = x + y < 22 ? 3 : 2 }
                if x == 1 || y <= 2 || (l == 4 && y < 5) { shade = 4 }
                if y == 1 && x < 17 { shade = 5 }
                if y > 18 || x >= 20 { shade -= 1 }
                if x == 22 || y == 22 { shade = 1 }
                if (x == 2 || y == 2) && n % 5 == 1 { shade += 1 }
                if noise(x + k, y) % 31 == 0 { shade -= 1 }
                c.plot(x, y, p[max(1, min(shade, 6))])
            }
        }
        if t == 0 {
            for j in 0..<13 {
                let n = noise(k, j)
                let x = 1 + n % 18
                let y = 2 + noise(j, k) % 17
                pebble(&c, x, y, min(22 - x, 3 + n % 6), min(22 - y, 3 + n % 4), p, n)
            }
        } else if t == 4 {
            c.path([(3, 18), (3, 4), (4, 3), (19, 3)], p[4])
            c.path([(3, 20), (19, 20), (20, 19), (20, 3)], p[1])
            if r % 4 == 1 && !surface {
                let points = [(11, 4), (18, 11), (11, 18), (4, 11), (11, 4)]
                c.path(points, p[0], 3)
                c.path(points, a[2])
                c.path([(11, 7), (15, 11), (11, 15), (7, 11), (11, 7)], a[1])
                c.fill(10, 10, 3, 3, a[2])
                c.plot(10, 10, a[4])
            }
        } else {
            for j in 0..<3 {
                let x = 3 + noise(j, k) % 13
                let y = 4 + noise(k, j) % 13
                c.fill(x, y, 3, 1, p[2])
                c.fill(x, y + 1, 2, 1, p[4])
            }
            let x = 5 + r % 13
            if r % 3 == 1 {
                let crack = [(x, 0), (x - 2, 4), (x + 1, 7), (x - 3, 11), (x - 3, 13)]
                c.path(crack.map { ($0.0 + 1, $0.1) }, p[4])
                c.path(crack, p[1])
                c.line(x - 2, 4, x - 5, 4, p[2])
            }
            if t == 3 && (r % 6 == 2) {
                let vein = [(0, 17), (8, 15), (11, 8), (15, 9), (20, 4), (23, 4)]
                c.path(vein, p[0], 4)
                c.path(vein, a[1], 2)
                c.path(vein, a[3])
                c.glow(10, 12, 10, a[2], 0.55)
            }
        }
        if surface {
            for x in 0..<24 {
                let n = noise(x / 3, k)
                if t == 0 {
                    let v = 4 + n % 3 + noise(x, k) % 2
                    c.fill(x, 0, 1, v + 2, foliage[0])
                    c.fill(x, 0, 1, v + 1, foliage[1])
                    c.fill(x, 0, 1, v - 1, foliage[3])
                    c.fill(x, 0, 1, 1 + n % 3, foliage[4])
                    c.plot(x, 0, foliage[n % 3 == 0 ? 6 : 5])
                    if noise(x, k) % 6 == 0 { c.fill(x, 1, 1, 2, foliage[5]) }
                } else {
                    c.plot(x, 0, t == 4 ? a[3] : p[5])
                    c.plot(x, 1, t == 4 ? a[1] : p[4])
                    if n % 4 == 1 { c.plot(x, 0, t == 4 ? a[4] : p[6]) }
                    if t == 4 { c.plot(x, 2, a[0]) }
                }
            }
        }
        return c.image
    }

    // MARK: Faceted gems
    static let gems: [GemType: PixelImage] = Dictionary(uniqueKeysWithValues: GemType.allCases.map { ($0, gem($0)) })
    private static func gem(_ type: GemType) -> PixelImage {
        var c = PixelCanvas(width: 24, height: 24)
        let x = 12
        let y = 12
        let p: [RGBA] =
            switch type {
            case .quartz: palette([0x523c68, 0x927caa, 0xbcb1d7, 0xf2eaff, 0xffffff])
            case .ruby:
                palette([0x53122f, 0x991940, 0xe42954, 0xff6582, 0xffdcb9])
            case .diamond: aqua
            case .emerald: palette([0x063633, 0x0d7954, 0x1bd778, 0x81ff9a, 0xe6ffdb])
            case .sapphire: palette([0x112967, 0x0f5885, 0x3cbbff, 0xb4ffff, 0xffffff])
            case .amethyst: palette([0x51176c, 0x8b38bd, 0xd358f9, 0xffa4ff, 0xfff9ff])
            }
        c.glow(x, y, 12, p[2], 0.55)
        let paint: [Character: RGBA] = [
            "k": RGBA(0x140d19), "1": p[0], "2": p[1], "3": p[2], "4": p[3], "5": p[4], "W": RGBA(0xfffefa),
        ]
        c.art(
            x - 9, y - 8,
            [
                ".....kkkkkkkk.....",
                "....k55555544k....",
                "...k5W55444332k...",
                "..k5WW544444322k..",
                ".k55543333333442k.",
                "k5444555555544442k",
                "k4333433333433321k",
                ".k42334333343321k.",
                "..k433433343321k..",
                "...k4234334321k...",
                "....k42343221k....",
                ".....k424321k.....",
                "......k4321k......",
                ".......k32k.......",
                "........kk........",
            ], paint)
        return c.image
    }

    // MARK: Environment
    static let floor = 70
    static func height(_ x: Int) -> Int {
        let a = min(x, 183 - x)
        if a < 50 { return 22 }
        if a < 62 { return 34 }
        if a < 74 { return 46 }
        return floor
    }
    private static func ore(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ p: [RGBA]) {
        for (dx, dy) in [(0, 0), (4, -2), (5, 2), (1, 4)] {
            c.fill(x + dx - 1, y + dy, 4, 2, p[0])
            c.fill(x + dx, y + dy - 1, 2, 3, p[1])
            c.fill(x + dx, y + dy - 1, 2, 2, p[2])
            c.plot(x + dx, y + dy - 1, p[4])
            c.plot(x + dx + 1, y + dy - 1, p[3])
        }
    }
    private static func oak(_ c: inout PixelCanvas, _ x: Int, _ y: Int) {
        let p = foliage
        let trunk = palette([0x271815, 0x402119, 0x693b21, 0x986039, 0xbb8043])
        for (d, v) in [(-8, -20), (9, -19), (-1, -26)] {
            c.path([(x, y - 1), (x - 1, y - 10), (x + d, y + v)], trunk[0], 6)
            c.path([(x, y - 1), (x - 1, y - 10), (x + d, y + v)], trunk[2], 4)
            c.path([(x - 1, y - 1), (x - 2, y - 10), (x + d - 1, y + v)], trunk[4])
        }
        c.path([(x - 8, y - 1), (x - 2, y - 4), (x + 7, y - 1)], trunk[1], 2)
        for (dx, dy, w, h) in [(0, 29, 14, 10), (-9, 23, 8, 7), (8, 24, 9, 8), (1, 21, 9, 7), (-1, 34, 10, 7)] {
            c.oval(x + dx, y - dy, w + 1, h + 1, p[0])
        }
        for (dx, dy, w, h) in [(0, 27, 13, 9), (-9, 23, 8, 7), (8, 24, 9, 8), (1, 21, 9, 7), (-1, 34, 10, 7)] {
            c.oval(x + dx, y - dy, w, h, p[1])
            c.oval(x + dx - 1, y - dy - 2, w - 1, h - 2, p[2])
            for j in 0..<22 {
                let xx = noise(j, dy) % (w * 2 - 3) - w + 1
                let yy = noise(j, dy + 1) % (h * 2 - 3) - h + 1
                if abs(xx) + abs(yy) > w + 1 { continue }
                let i = min(5, max(1, 3 + (dy - 25) / 7 - (xx + yy) / 4))
                c.fill(x + dx + xx, y - dy + yy, 3, 2, p[i])
                c.plot(x + dx + xx, y - dy + yy, p[i + 1])
            }
        }
    }
    private static func background(_ c: inout PixelCanvas, _ t: Int) {
        let a = accents[t]
        let p = rock[t]
        let back = palette([0x172b2a, 0x101b2c, 0x17153a, 0x230f23, 0x102e33])[t]
        let light = palette([0xbec953, 0x5586a0, 0x6957cc, 0xf95116, 0x429789])[t]
        c.clear(back)
        c.glow(93, 20, 90, light, 0.7)
        for x in 0..<184 {
            let v = noise(x / 6, 27)
            let h = 16 + v % 27 + noise(x / 3, 10) % 5
            c.fill(x, h, 1, 73 - h, back.alpha(0.55))
            if v % 4 == 0 { c.fill(x, 0, 1, 64, back.alpha(0.34)) }
        }
        switch t {
        case 0:
            for i in [20, 39, 69, 101, 127, 164] {
                c.line(i, 0, i - 34, 64, RGBA(0xffed91, alpha: 16), 3)
                for x in 0..<(i % 7 + 4) { c.line(i + x, 0, i + x - 34, 64, RGBA(0xfff69d, alpha: 20)) }
            }
            for (x, d) in [(7, 1), (182, -1)] {
                for j in 0..<5 {
                    let xx = x + 13 * j * d
                    let stem = [(xx, -4), (xx + 4 * d, 5), (xx + 12 * d, 8), (xx + 13 * d, 15), (xx + 19 * d, 23 + j * 4)]
                    c.path(stem, RGBA(0x302021), max(2, 7 - j))
                    c.path(stem, RGBA(0x683728), max(1, 4 - j))
                    c.path([(xx + 12 * d, 8), (xx + 19 * d, 9), (xx + 25 * d, 16)], RGBA(0x452a24), 2)
                    for k in 0..<4 {
                        let yy = 2 + noise(j, k) % 5
                        c.oval(xx + k * 3 * d, 0, 6, yy, RGBA(0x203422))
                        c.oval(xx + k * 3 * d, 0, 5, yy - 1, RGBA(0x375323))
                    }
                }
            }
            c.glow(90, 1, 38, RGBA(0xffdc62), 0.38)
        case 1:
            for x in [57, 86, 103, 127] {
                c.fill(x, 0, 5, 67, RGBA(0x15212c))
                c.fill(x + 1, 0, 1, 67, RGBA(0x2a3943))
            }
            for (x, d) in [(23, 1), (161, -1)] {
                c.line(x, 30, x + d * 29, 1, RGBA(0x17141c), 7)
                c.line(x, 30, x + d * 29, 1, RGBA(0x654131), 4)
                c.line(x, 30, x + d * 29, 1, RGBA(0x895639))
                c.fill(x - 4, 0, 8, 35, RGBA(0x181521))
                c.fill(x - 3, 0, 6, 35, RGBA(0x57352c))
                c.fill(x - 2, 0, 2, 35, RGBA(0x845132))
                c.fill(x - 4, 12, 8, 4, RGBA(0x2e3541))
                c.fill(x - 4, 12, 8, 1, RGBA(0x76808a))
                c.plot(x, 14, RGBA(0xc3b387))
            }
            for y in [2, 35] {
                c.fill(11, y, 162, 5, RGBA(0x21181e))
                c.fill(11, y, 162, 3, RGBA(y == 2 ? 0x7d5036 : 0x49302a))
                c.fill(11, y, 162, 1, RGBA(y == 2 ? 0xad7241 : 0x695045))
                for x in stride(from: 26, to: 170, by: 24) {
                    c.fill(x, y, 4, 5, RGBA(0x384051))
                    c.plot(x + 1, y + 1, RGBA(0x999590))
                }
            }
            for x in [63, 121] {
                c.line(x, 7, x, 28, RGBA(0x261921))
                for k in stride(from: 7, to: 26, by: 3) { c.fill(x, k, 2, 2, RGBA(0x52444a)) }
            }
            c.loop(84, 8, 5, RGBA(0x211825), 3)
            c.loop(84, 8, 5, RGBA(0x98704c))
            c.fill(83, 7, 3, 3, RGBA(0x895033))
            c.plot(84, 8, RGBA(0xffd475))
            c.fill(79, 9, 1, 16, RGBA(0x936439))
            c.fill(89, 9, 1, 7, RGBA(0x936439))
            c.fill(88, 16, 3, 2, RGBA(0x392834))
            c.fill(89, 18, 1, 2, RGBA(0x896a55))
        case 2:
            for j in 0..<22 {
                let x = 7 + j * 8
                let h = noise(x, 55) % 24 + 8
                c.shard(x, 47, h + 10, 5, (j % 5 - 2) * 3, palette([0x1d1b46, 0x25235e, 0x332d79, 0x42399a, 0x6050a0]))
            }
            for x in stride(from: 0, to: 184, by: 4) {
                let h = (noise(x, 4) % 12 + 4) * abs(x - 92) / 80 + 1
                for y in 0...h {
                    let w = 3 - y * 3 / h
                    c.fill(x - w, y, w * 2 + 1, 1, p[1])
                    c.plot(x + w, y, p[3])
                }
            }
            c.glow(93, 26, 38, RGBA(0x4abde8), 0.36)
        case 3:
            for x in [10, 43, 78, 99, 128, 168] {
                let h = noise(x, 4) % 13 + 3
                c.glow(x, 26, 30, RGBA(0xff4b0d), 0.5)
                c.fill(x - 3, 0, 7, 66, RGBA(0x8c2117))
                c.fill(x - 1, 0, 4, 66, RGBA(0xed4812))
                c.fill(x, 0, 2, 66, RGBA(0xff9519))
                c.fill(x - 1, h, 1, 22, RGBA(0xffba24))
            }
            for x in 0..<184 {
                let h = 2 + noise(x / 5, 1) % 10
                c.fill(x, 0, 1, h + 1, RGBA(0x952b1a))
                c.fill(x, 0, 1, h, RGBA(0x211321))
                let u = (noise(x / 9, 12) % 16) + 34
                c.fill(x, u, 1, 68 - u, RGBA(0x31131c))
            }
            c.glow(90, 33, 65, RGBA(0xff6a16), 0.22)
        default:
            for x in [18, 43, 61, 123, 141, 166] {
                c.fill(x - 5, 0, 10, 57, RGBA(0x132627))
                c.fill(x - 3, 0, 6, 57, RGBA(0x33534b))
                c.fill(x - 2, 0, 1, 57, RGBA(0x597362))
                for y in [5, 13, 35] {
                    c.fill(x - 6, y, 12, 5, RGBA(0x18272a))
                    c.fill(x - 6, y, 12, 1, a[1])
                    c.fill(x - 5, y + 1, 10, 1, a[2])
                    c.fill(x - 5, y + 2, 10, 1, a[0])
                }
            }
            c.oval(92, 20, 18, 18, RGBA(0x10252b))
            c.loop(92, 20, 17, a[0], 3)
            c.loop(92, 20, 17, a[2])
            c.loop(92, 20, 13, a[1])
            for j in 0..<16 {
                let angle = Double(j) * Double.pi / 8
                let x = 92 + roundInt(15 * cos(angle))
                let y = 20 + roundInt(15 * sin(angle))
                c.fill(x - 1, y - 1, 2, 2, a[j % 4 == 0 ? 4 : 2])
            }
            c.glow(92, 20, 22, RGBA(0xffb837), 0.55)
            c.path([(92, 10), (99, 20), (92, 30), (85, 20), (92, 10)], a[2], 2)
            c.path([(92, 10), (99, 20), (92, 30), (85, 20), (92, 10)], a[4])
            c.glow(92, 20, 10, aqua[2], 0.7)
            for i in -5...5 {
                let w = 3 - abs(i) * 3 / 5
                c.fill(92 - w, 20 + i, w + 1, 1, aqua[3])
                c.fill(93, 20 + i, w, 1, aqua[1])
            }
        }
        for k in 0..<4 {
            let y = 44 + k * 8
            for j in 0..<5 {
                let x = 64 + j * 12 + 6 * (k % 2)
                let tone = back.mixed(with: light, t == 3 ? 0.15 : 0.23)
                c.fill(x, y, 11, 7, tone.alpha(0.38))
                c.fill(x + 1, y, 8, 1, p[4].alpha(0.14))
            }
        }
        if t == 2 {
            c.shard(80, 57, 20, 3, -4, palette([0x211c50, 0x2d2766, 0x363179, 0x413f91, 0x6164b1]))
            c.shard(105, 62, 18, 4, 4, palette([0x282056, 0x302760, 0x393273, 0x4c408d, 0x6755a9]))
        }
        if t == 0 {
            for x in [80, 104] {
                for j in 0..<5 { c.oval(x + noise(x, j) % 4 - 2, 41 + j * 5, 3, 4, RGBA(0x263e2b, alpha: 180)) }
            }
        }
        c.glow(92, 55, 31, p[5], 0.38)
    }
    private static func decorations(_ c: inout PixelCanvas, _ t: Int) {
        let a = accents[t]
        let p = rock[t]
        switch t {
        case 0:
            for x in [9, 24, 39, 54, 132, 166, 180] {
                let y = height(x)
                let d = noise(x, 22) % 8 - 4
                let root = [
                    (x, y + 1), (x - 2, y + 9 + d), (x + 3, y + 15), (x + 3, y + 21 + d), (x - 1 + d, y + 27),
                    (x + 1 + 2 * d, y + 35 + d * 2),
                ]
                c.path(root, p[0], 4)
                c.path(root, p[2], 3)
                c.path(root, p[5])
                c.path([(x + 3, y + 15), (x + 9, y + 19), (x + 10, y + 25)], p[1], 2)
                c.path([(x + 2, y + 22), (x - 6, y + 25), (x - 8, y + 30)], p[2], 2)
            }
            for x in [6, 17, 26, 38, 53, 129, 165, 169, 179] {
                let y = height(x)
                for i in -3...3 {
                    let h = noise(x, i) % 5 + 2
                    c.line(x, y - 1, x + i, y - h, a[1], 2)
                    c.line(x, y - 2, x + i, y - h, a[2])
                    c.plot(x + i, y - h, a[3])
                }
            }
            for x in [16, 30, 37, 168, 175] {
                let y = height(x)
                let h = x % 5 + 4
                c.fill(x - 1, y - h, 3, h, p[0])
                c.fill(x, y - h, 2, h, RGBA(0xffdb8a))
                c.oval(x, y - h, 4, 2, p[0])
                c.oval(x, y - h - 1, 3, 2, RGBA(0xcf3929))
                c.fill(x - 3, y - h, 7, 1, RGBA(0xfc7b36))
                c.fill(x - 1, y - h - 2, 2, 1, RGBA(0xffffcf))
                c.plot(x + 2, y - h - 1, RGBA(0xfff0ac))
            }
        case 1:
            for (x, y) in [(16, 33), (53, 65), (32, 87), (125, 73), (156, 53), (167, 30)] {
                c.path([(x - 7, y + 6), (x, y), (x + 6, y - 2), (x + 9, y - 6)], a[0], 3)
                for j in -1...1 {
                    if j == 1 && x % 2 == 0 { continue }
                    ore(&c, x + j * 6, y - j * 4, a)
                }
            }
            // A timbered exploratory tunnel in the left wall.
            c.fill(10, 45, 34, 32, RGBA(0x0d111d))
            for x in [11, 37] {
                c.fill(x, 44, 5, 33, RGBA(0x452628))
                c.fill(x, 44, 2, 33, RGBA(0x955532))
                c.line(x + 2, 57, x + (x == 11 ? 12 : -8), 47, RGBA(0x754027), 4)
                for y in [52, 71] {
                    c.fill(x, y, 5, 3, p[3])
                    c.plot(x + 2, y + 1, p[6])
                }
            }
            c.fill(8, 42, 37, 6, RGBA(0x2a181e))
            c.fill(8, 42, 37, 4, RGBA(0x78462e))
            c.fill(8, 42, 37, 1, RGBA(0xc27943))
            c.fill(6, 76, 44, 2, p[4])
            c.fill(8, 76, 42, 1, p[5])
            c.art(
                17, 64,
                [
                    "....kk..kk......", "..kkyGkkyGkk....", ".kyYGgyYGGygk...", "kiiiiiiiiiiiiik.", "kPpppppppppppPk.",
                    ".kPpPPPPPPPpPk..", ".kpypppppppypk..", "..kPPPPPPPPPk...", "...kkkkkkkkk....", "...kik...kik....",
                    "...kPk...kPk....", "...kkk...kkk....",
                ])
        case 2:
            for (x, h) in [(15, 15), (31, 17), (42, 8), (169, 18), (177, 10)] {
                c.cluster(x, 22, h, x == 15 || x == 176 ? aqua : a, x < 92 ? 1 : -1)
            }
            for (x, y) in [(24, 64), (132, 89), (18, 97), (165, 51)] {
                c.oval(x, y - 6, 13, 10, p[0])
                c.cluster(x, y, 13, (y == 64 || y == 89) ? aqua : a)
                c.fill(x - 10, y, 21, 1, p[5])
                c.fill(x - 9, y + 1, 19, 1, p[2])
            }
        case 3:
            for (x, sign) in [(14, 1), (55, -1), (130, 1), (173, -1)] {
                let y = height(x) + (x == 130 ? 6 : (x == 14 ? 3 : 0))
                let fissure = [
                    (x, y), (x + 3 * sign, y + 8), (x - 3 * sign, y + 15), (x - 2 * sign, y + 20),
                    (x + (x == 130 ? 4 : 11) * sign, y + 33), (x + 10 * sign, y + 42), (x + (x == 55 ? 11 : 19) * sign, y + 52),
                    (x + 15 * sign, y + 60), (x + 16 * sign, y + 69), (x + 7 * sign, y + 78), (x + 7 * sign, y + 90),
                ]
                c.path(fissure, p[0], 4)
                c.path(fissure, a[0], 3)
                c.path(fissure, a[1], 2)
                c.path(fissure, a[3])
                for i in [3, 5, 7] {
                    let (u, v) = fissure[i]
                    let direction = i == 5 ? sign : -sign
                    let l = noise(x, i) % 6
                    c.path(
                        [
                            (u, v), (u + direction * 5, v + 2 + l), (u + direction * 8, v + 10),
                            (u + direction * (11 + l), v + 12),
                        ], a[1])
                    c.glow(u, v, 17, a[1], 0.48)
                }
            }
            for x in [30, 162] {
                c.oval(x, 23, 11, 3, a[0])
                c.fill(x - 10, 22, 20, 2, a[2])
                c.fill(x - 9, 22, 14, 1, a[4])
                c.fill(x - 3, 24, 7, 22, a[0])
                c.fill(x - 2, 24, 5, 20, a[1])
                c.fill(x - 1, 24, 2, 19, a[3])
                c.oval(x, 45, 9, 2, a[1])
                c.oval(x, 44, 6, 1, a[3])
                c.glow(x, 36, 28, a[1], 0.65)
            }
        default:
            for (x, y) in [(27, 58), (156, 52)] {
                c.oval(x, y, 16, 16, p[0])
                c.loop(x, y, 15, a[1], 2)
                c.loop(x, y, 13, p[5])
                if x < 92 {
                    c.path([(x, y + 10), (x, y - 10), (x - 7, y - 4), (x, y + 2), (x + 7, y - 4), (x, y - 10)], a[2], 2)
                    c.path([(x - 7, y + 3), (x, y + 9), (x + 7, y + 3)], a[3])
                } else {
                    c.path([(x, y - 9), (x + 6, y), (x, y + 9), (x - 6, y), (x, y - 9)], a[3], 2)
                    c.path([(x - 9, y - 7), (x - 9, y + 6), (x, y + 10), (x + 9, y + 6), (x + 9, y - 7)], a[1])
                }
                c.glow(x, y, 18, a[2], 0.45)
                c.sparkle(x, y, a[4], 2)
            }
            for x in [5, 48, 135, 177] {
                c.fill(x - 2, 22, 5, 76, p[1])
                c.fill(x - 1, 22, 3, 75, p[3])
                c.fill(x - 1, 22, 1, 73, p[5])
                for y in stride(from: 22, to: 100, by: 24) {
                    c.fill(x - 4, y, 9, 4, p[0])
                    c.fill(x - 4, y, 9, 2, a[1])
                    c.fill(x - 4, y, 9, 1, a[3])
                }
            }
            for x in [32, 167] {
                c.fill(x - 3, 15, 7, 7, p[1])
                c.fill(x - 1, 15, 3, 7, a[2])
                c.fill(x - 5, 20, 11, 2, a[1])
                c.fill(x - 4, 14, 9, 3, a[1])
                c.fill(x - 6, 13, 13, 2, a[3])
            }
        }
    }

    // Reserve enough sky for parallax while the camera catches up with the crew.
    static let headroom = 5

    static func backgroundOffset(_ offset: Int) -> Int {
        min(headroom, roundInt(Double(offset) * 0.55))
    }

    static func backdrop(style: Int) -> PixelImage {
        var c = PixelCanvas(width: 184, height: 122)
        background(&c, style)
        let image = c.image
        var padded = PixelCanvas(width: image.width, height: image.height + headroom)
        for x in 0..<image.width { padded.fill(x, 0, 1, headroom, image[x, 0]) }
        padded.blit(image, 0, headroom)
        return padded.image
    }

    /// Transparent strata, props and soft shadows fixed to the ledges.
    static func scenery(style t: Int) -> PixelImage {
        var hi = PixelCanvas(width: 368, height: 244)
        var c = PixelCanvas(width: 184, height: 122)
        if t == 0 { oak(&hi, 43, 44) }
        decorations(&c, t)
        for (x, y) in lamps {
            c.fill(x - 1, y - 6, 2, 6, RGBA(0x492319))
            c.fill(x, y - 5, 1, 5, RGBA(0xd38937))
            c.fill(x - 2, y - 6, 4, 2, RGBA(0x0b121d))
            c.fill(x - 2, y - 6, 4, 1, RGBA(0xcca577))
        }
        for y in 0..<122 {
            for x in 0..<184 {
                let v =
                    pow(abs(Double(x - 92)) / 92, 3) * 0.39 + pow(max(0, Double(y - 72)) / 50, 1.3) * 0.65 + pow(
                        max(0, Double(12 - y)) / 12, 2) * 0.36
                if v > 0 { c.plot(x, y, RGBA(0x090916).alpha(min(0.9, v))) }
            }
        }
        let bright = accents[t]
        for x in 0..<184 {
            let d = min(x, 183 - x)
            let h = max(0, 9 - d / 2) + noise(x / 4, 97) % 4
            c.fill(x, 0, 1, h / 2, RGBA(0x0b0b17))
            let low = max(0, 26 - d / 2) + noise(x / 6, 9) % 7
            c.fill(x, 122 - low, 1, low, RGBA(0x090913))
            if low > 9 { c.fill(x, 121 - low, 1, 1, bright[1].scaled(0.33)) }
        }
        hi.blit(doubleSize(c.image), 0, 0)
        return hi.image
    }

    private static func doubleSize(_ img: PixelImage) -> PixelImage {
        var p = PixelImage(width: img.width * 2, height: img.height * 2)
        for y in 0..<p.height { for x in 0..<p.width { p[x, y] = img[x / 2, y / 2] } }
        return p
    }

    /// Ambient animation on the effects canvas. The offset follows the camera during falls.
    static func animate(_ c: inout PixelCanvas, style t: Int, clock: Double, offset: Int) {
        let i = Int(clock * 50) % 320
        let time = Double(i) * Double.pi * 2 / 320
        let a = accents[t]
        let fire = palette([0xc33311, 0xf4630a, 0xffa820, 0xffd351, 0xffffac])
        for (x, y) in lamps + (t == 4 ? [(32, 19), (167, 19)] : []) {
            let k = (i / 5 + x) % 4
            let r = t == 4 && (x == 32 || x == 167) ? 2 : 1
            let py = y - 7 + offset
            c.glow(x, py, 22 + Int(2 * sin(time * 13 + Double(x))), fire[2], 0.63)
            c.glow(x, py, 10, fire[1], 0.6)
            c.oval(x, py - r, r, r + 1, fire[2])
            c.fill(x - 1, py - 2, 2, 3, fire[4])
            c.line(x, py - r, x + k % 3 - 1, py - r * 3 - k % 2, fire[3], r)
            c.plot(x + 1 - k % 2, py - 4 - r - k, fire[3])
        }
        if t == 1 {
            c.fill(26, 46 + offset, 1, 7, RGBA(0x411f1c))
            for (x, y) in [(79, 24 + backgroundOffset(offset)), (26, 54 + offset)] {
                c.glow(x, y, 21, fire[2], 0.63)
                c.glow(x, y, 9, fire[3], 0.75)
                c.art(
                    x - 3, y - 4,
                    ["..kkk..", ".kglgk.", "kgggggk", ".kYYyk.", ".kWWYk.", ".kWWYk.", ".kYyyk.", "kgggggk", ".kkkkk."])
            }
        }
        if t == 2 || t == 4 {
            for j in 0..<7 {
                let xx = [16, 32, 169, 23, 132, 165, 20][j]
                let yy = [10, 5, 7, 55, 80, 46, 90][j]
                let ph = sin(time * 3 + Double(j) * 5.5)
                if ph > 0.65 && t == 2 { c.sparkle(xx, yy + offset, a[4], ph > 0.9 ? 2 : 1) }
            }
            if t == 4 {
                c.glow(92, 20 + backgroundOffset(offset), 16, aqua[3], 0.18 + 0.11 * cos(time * 3))
                c.sparkle(92, 19 + backgroundOffset(offset), aqua[4], 1)
            }
        }
        if t == 3 {
            for (x, y) in [(50, 70), (145, 73), (75, 25), (100, 32)] {
                c.glow(x, y + offset, 17, a[2], 0.2 + 0.12 * sin(time * 6 + Double(x)))
            }
            for x in [30, 162] {
                for j in 0..<3 { c.fill(x - 1, 24 + offset + ((i / 2 + j * 6) % 18), 2, 2, a[4]) }
            }
        }

    }
}
