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
    /// `surface`: the block has open air above it. `meadow`: it is the natural ground, with grass.
    static func slab(_ biome: Biome, variant k: Int, surface: Bool, meadow: Bool = false) -> PixelImage {
        guard biome.mine == .old else {
            var home = biome
            home.mine = .old
            var img = Grade.of(biome.look, turn: Double(biome.cycle) * 23).apply(slab(home, variant: k, surface: surface, meadow: meadow))
            if surface && biome.mine == .frozen {
                // Snow settles on every ledge, deep in the meadow and thin far below.
                let deep = biome.style == 0 ? 4 : 2
                for x in 0..<24 {
                    let h = deep + noise(x / 4, k) % 3
                    for y in 0..<h { img[x, y] = RGBA(y == 0 ? 0xFFFFFF : y < h - 1 ? 0xE3EEF8 : 0xA9C3DC) }
                }
            }
            return img
        }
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
                if meadow && t == 0 {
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

    /// Screen height of the block being dug when a layer has just broken its last crack.
    static let floor = 70
    /// Columns the crew never digs: the walls of the shaft, always there on both sides.
    static let wallWidth = 26
    /// The meadow: natural ground level on the walls. The terraces start here and are dug down.
    static let surfaceRow = -4

    /// Rows above the working layer at which a column has been dug, or nil for the walls.
    static func rowsUp(column c: Int) -> Int? {
        let x = MineScene.OX + c * MineScene.T + MineScene.T / 2
        let a = min(x, 183 - x)
        return a < wallWidth ? nil : (floor - height(x)) / MineScene.T
    }

    /// Ground profile around the crew, in screen pixels. The walls reach past the top.
    static func height(_ x: Int) -> Int {
        let a = min(x, 183 - x)
        if a < wallWidth { return 0 }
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
    // MARK: Backdrop

    /// The far side of the shaft scrolls slower than the walls. Panels repeat without a seam.
    static let panelHeight = 144
    static let parallax = 0.55
    /// Screen height at which the backdrop and the foreground agree on the depth.
    private static let parallaxAnchor = 40.0
    /// Rows of the forest picture above the ground line of the backdrop.
    static let skyHeight = 82

    /// Screen position of the backdrop at a given row of the world.
    static func backdropY(row: Int, camera: Double) -> Double {
        parallaxAnchor + (Double(row * MineScene.T) - camera - parallaxAnchor) * parallax
    }

    /// The forest behind the meadow: only the first meters have it.
    static func sky(_ mine: Mine = .old) -> PixelImage {
        guard mine == .old else { return Grade.of(mine.look).apply(sky()) }
        var c = PixelCanvas(width: 184, height: skyHeight)
        let back = RGBA(0x172b2a), light = RGBA(0xbec953)
        c.clear(back)
        c.glow(93, 20, 90, light, 0.7)
        for x in 0..<184 {
            let v = noise(x / 6, 27)
            let h = 16 + v % 27 + noise(x / 3, 10) % 5
            c.fill(x, h, 1, skyHeight - h, back.alpha(0.55))
            if v % 4 == 0 { c.fill(x, 0, 1, 64, back.alpha(0.34)) }
        }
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
        return c.image
    }

    private static let far = [
        palette([0x1a1014, 0x2a1a1b, 0x382321, 0x4a2f28]),
        palette([0x0d1420, 0x172130, 0x202d3e, 0x2d3d50]),
        palette([0x110f2a, 0x1c1940, 0x272354, 0x37316e]),
        palette([0x190d18, 0x2a141c, 0x3a1c20, 0x522824]),
        palette([0x0a191f, 0x12282d, 0x1a373a, 0x28504e]),
    ]

    /// Far wall of the shaft, one repeating panel for each biome.
    static func wall(look: Int) -> PixelImage {
        let t = look % 5
        guard look < 5 else { return Grade.of(look).apply(wall(look: t)) }
        let H = panelHeight
        var c = PixelCanvas(width: 184, height: H)
        let a = accents[t], p = far[t]
        c.clear(p[0])
        if t == 0 {
            for j in 0..<150 {
                let x = noise(j, 61) % 184, y = noise(61, j) % H
                let w = 3 + noise(j, 3) % 6, h = 2 + noise(j, 5) % 3
                wrapped(H) { dy in
                    c.oval(x, y + dy, w, h, p[1])
                    c.oval(x, y + dy - 1, w - 1, h - 1, p[1 + noise(j, 7) % 2])
                    c.fill(x - w / 2, y + dy - h, w, 1, p[3].alpha(0.5))
                }
            }
        } else {
            let course = t == 4 ? 12 : 9
            for k in 0..<(H / course) {
                var x = -(noise(k, t) % 12)
                while x < 184 {
                    let w = (t == 4 ? 17 : 9) + noise(x, k + t) % 9
                    let tone = 1 + (noise(x + 3, k * 5 + t) % 5 == 0 ? 1 : 0)
                    c.fill(x, k * course, w - 1, course - 1, p[tone])
                    c.fill(x + 1, k * course, w - 3, 1, p[tone + 1].alpha(0.7))
                    x += w
                }
            }
        }
        switch t {
        case 0:
            for (x, d) in [(33, 1), (52, -1), (76, 1), (119, -1), (138, 1), (153, -1)] {
                let y = noise(x, 40) % H
                let root = [(x, y), (x + 5 * d, y + 14), (x + 2 * d, y + 28), (x + 8 * d, y + 43), (x + 5 * d, y + 60)]
                wrapped(H) { dy in
                    let shape = root.map { ($0.0, $0.1 + dy) }
                    c.path(shape, RGBA(0x1c1013), 4)
                    c.path(shape, RGBA(0x4c2b24), 2)
                    c.path([(x + 2 * d, y + 28 + dy), (x - 6 * d, y + 38 + dy), (x - 7 * d, y + 48 + dy)], RGBA(0x40241f))
                }
            }
        case 1:
            for x in [38, 140] {
                c.fill(x - 1, 0, 8, H, RGBA(0x11131d))
                c.fill(x, 0, 6, H, RGBA(0x4a2f2a))
                c.fill(x + 1, 0, 2, H, RGBA(0x6d452f))
            }
            for (k, y) in [16, 88].enumerated() {
                c.line(43, y + 24, 65, y + 4, RGBA(0x17141c), 6)
                c.line(43, y + 24, 65, y + 4, RGBA(0x54362d), 4)
                c.line(141, y + 24, 119, y + 4, RGBA(0x17141c), 6)
                c.line(141, y + 24, 119, y + 4, RGBA(0x54362d), 4)
                c.fill(20, y, 144, 7, RGBA(0x14121b))
                c.fill(20, y, 144, 5, RGBA(0x5f3d2f))
                c.fill(20, y, 144, 1, RGBA(0x8f5f3c))
                for x in [38, 88, 140] {
                    c.fill(x, y, 5, 6, RGBA(0x384051))
                    c.plot(x + 1, y + 1, RGBA(0x999590))
                }
                let x = k == 0 ? 72 : 110
                c.fill(x, y + 6, 1, 7, RGBA(0x936439))
                c.glow(x, y + 17, 26, RGBA(0xffa820), 0.6)
                lantern(&c, x, y + 17)
            }
        case 2:
            for (x, y, s) in [(36, 60, 1), (149, 38, -1), (62, 132, 1), (128, 112, -1), (94, 84, 1)] {
                wrapped(H) { dy in
                    c.glow(x, y + dy - 14, 34, x % 2 == 0 ? RGBA(0x4abde8) : RGBA(0x8d5cf0), 0.32)
                    for j in 0..<5 {
                        let h = 14 + noise(x, j) % 20
                        c.shard(x + (j - 2) * 6, y + dy, h, 3 + noise(j, x) % 2, (j - 2) * 3 + s,
                                palette([0x1d1b46, 0x282568, 0x383188, 0x4c42ab, 0x7363bd]))
                    }
                    c.fill(x - 17, y + dy, 35, 4, p[0])
                    c.fill(x - 16, y + dy, 33, 2, p[3])
                    c.fill(x - 14, y + dy, 26, 1, RGBA(0x5a50a0))
                }
            }
        case 3:
            for x in [47, 84, 137] {
                for k in 0..<4 { wrapped(H) { dy in c.glow(x, 18 + k * 36 + dy, 32, RGBA(0xff4b0d), 0.36) } }
                for y in 0..<H {
                    let sway = roundInt(2 * sin(Double(y) * 4 * .pi / Double(H) + Double(x)))
                    let w = 2 + roundInt(1.5 * cos(Double(y) * 6 * .pi / Double(H) + Double(x)))
                    c.fill(x + sway - w - 1, y, w * 2 + 3, 1, RGBA(0x5c1a17))
                    c.fill(x + sway - w, y, w * 2 + 1, 1, RGBA(0xa42d14))
                    c.fill(x + sway - 1, y, 2, 1, RGBA(0xec6413))
                    if noise(x, y / 5) % 3 == 0 { c.plot(x + sway, y, RGBA(0xffba34)) }
                }
            }
        default:
            for x in [40, 61, 122, 143] {
                c.fill(x - 5, 0, 11, H, RGBA(0x0c1b1f))
                c.fill(x - 3, 0, 7, H, RGBA(0x2b4843))
                c.fill(x - 2, 0, 1, H, RGBA(0x4b6758))
                for y in [6, 14, 78, 86] {
                    c.fill(x - 6, y, 13, 4, RGBA(0x18272a))
                    c.fill(x - 6, y, 13, 1, a[1])
                    c.fill(x - 5, y + 1, 11, 1, a[2])
                    c.fill(x - 5, y + 2, 11, 1, a[0])
                }
            }
            c.oval(92, 46, 18, 18, RGBA(0x10252b))
            c.loop(92, 46, 17, a[0], 3)
            c.loop(92, 46, 17, a[2])
            c.loop(92, 46, 13, a[1])
            for j in 0..<16 {
                let angle = Double(j) * Double.pi / 8
                c.fill(91 + roundInt(15 * cos(angle)), 45 + roundInt(15 * sin(angle)), 2, 2, a[j % 4 == 0 ? 4 : 2])
            }
            c.glow(92, 46, 22, RGBA(0xffb837), 0.5)
            let gem = [(92, 36), (99, 46), (92, 56), (85, 46), (92, 36)]
            c.path(gem, a[2], 2)
            c.path(gem, a[4])
            c.glow(92, 46, 10, aqua[2], 0.7)
            for i in -5...5 {
                let w = 3 - abs(i) * 3 / 5
                c.fill(92 - w, 46 + i, w + 1, 1, aqua[3])
                c.fill(93, 46 + i, w, 1, aqua[1])
            }
        }
        return c.image
    }

    /// Ragged top edge where a biome begins on the far wall, drawn over the one above it.
    static let seamHeight = 12
    static func seam(look: Int) -> PixelImage {
        let t = look % 5
        guard look < 5 else { return Grade.of(look).apply(seam(look: t)) }
        let source = wall(look: t)
        var img = PixelImage(width: 184, height: seamHeight)
        let edge = t == 0 ? foliage[3] : accents[t][1]
        for x in 0..<184 {
            let top = noise(x / 7, t + 80) % 7 + noise(x / 2, t + 81) % 4
            for y in top..<seamHeight { img[x, y] = source[x, panelHeight - seamHeight + y] }
            img[x, top] = edge
            if t == 0 { for y in top + 1..<min(seamHeight, top + 3) { img[x, y] = foliage[1] } }
        }
        return img
    }

    /// Repeats a drawing above and below the canvas, so what crosses an edge continues on the other side.
    private static func wrapped(_ height: Int, _ draw: (Int) -> Void) {
        for dy in [-height, 0, height] { draw(dy) }
    }

    private static func lantern(_ c: inout PixelCanvas, _ x: Int, _ y: Int) {
        c.art(
            x - 3, y - 4,
            ["..kkk..", ".kglgk.", "kgggggk", ".kYYyk.", ".kWWYk.", ".kWWYk.", ".kYyyk.", "kgggggk", ".kkkkk."])
    }

    // MARK: Strata

    /// Roots, ore, tunnels, crystals and lava embedded in the rock. A sheet covers this many
    /// rows and repeats, mirrored now and then; every block shows its own piece, so what is
    /// in the rock moves with it and goes away when the block is dug.
    static let sheetRows = 20
    /// The sheet is a little wider than the scene: the outer columns are cut by its edges.
    static let sheetMargin = 10

    /// Points of a sheet that glitter or glow, in sheet pixels.
    static let glints: [[(x: Int, y: Int)]] = [
        [],
        [(11, 53), (169, 171)],
        [(12, 38), (171, 98), (12, 158), (171, 214), (48, 84), (134, 20), (136, 150), (50, 200)],
        [(13, 66), (170, 186), (20, 20), (160, 90), (22, 150)],
        [(12, 66), (171, 186), (46, 120), (137, 30)],
    ]

    static func strata(look: Int) -> PixelImage {
        let t = look % 5
        guard look < 5 else { return Grade.of(look).apply(strata(look: t)) }
        let H = sheetRows * MineScene.T
        var c = PixelCanvas(width: 184, height: H)
        let a = accents[t], p = rock[t]
        switch t {
        case 0:
            for (x, y) in [(9, 8), (22, 92), (40, 40), (54, 150), (132, 96), (146, 10), (166, 48), (177, 140), (13, 170), (163, 196)] {
                let d = noise(x, 22) % 8 - 4
                wrapped(H) { dy in
                    let yy = y + dy
                    let root = [
                        (x, yy), (x - 2, yy + 9 + d), (x + 3, yy + 15), (x + 3, yy + 21 + d), (x - 1 + d, yy + 27),
                        (x + 1 + 2 * d, yy + 35 + d * 2),
                    ]
                    c.path(root, p[0], 4)
                    c.path(root, p[2], 3)
                    c.path(root, p[5])
                    c.path([(x + 3, yy + 15), (x + 9, yy + 19), (x + 10, yy + 25)], p[1], 2)
                    c.path([(x + 2, yy + 22), (x - 6, yy + 25), (x - 8, yy + 30)], p[2], 2)
                }
            }
        case 1:
            for (x, y) in [(15, 14), (50, 34), (34, 110), (128, 60), (152, 130), (170, 32), (168, 104), (14, 128), (46, 190), (134, 206), (170, 218)] {
                c.path([(x - 7, y + 6), (x, y), (x + 6, y - 2), (x + 9, y - 6)], a[0], 3)
                for j in -1...1 {
                    if j == 1 && x % 2 == 0 { continue }
                    ore(&c, x + j * 6, y - j * 4, a)
                }
            }
            // Side tunnels in the walls, with a mine cart.
            tunnel(&c, 0, 44, p)
            tunnel(&c, 158, 162, p)
        case 2:
            for (x, y) in [(12, 44), (171, 104), (12, 164), (171, 220), (48, 90), (134, 26), (136, 156), (50, 206)] {
                let col = (x + y) % 4 == 0 ? aqua : a
                c.oval(x, y - 6, 12, 10, p[0])
                c.cluster(x, y, 13, col)
                c.fill(x - 10, y, 21, 1, p[5])
                c.fill(x - 9, y + 1, 19, 1, p[2])
            }
        case 3:
            for (x, y0, sign) in [(12, 84, 1), (56, 10, -1), (128, 60, 1), (172, 16, -1), (44, 140, 1), (150, 170, 1)] {
                wrapped(H) { dy in
                    let y = y0 + dy
                    let fissure = [
                        (x, y), (x + 3 * sign, y + 8), (x - 3 * sign, y + 15), (x - 2 * sign, y + 20),
                        (x + 7 * sign, y + 33), (x + 6 * sign, y + 42), (x + 11 * sign, y + 52),
                        (x + 9 * sign, y + 60), (x + 10 * sign, y + 69), (x + 3 * sign, y + 78), (x + 3 * sign, y + 90),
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
            }
            for (x, y) in [(13, 54), (170, 174)] {
                c.oval(x, y, 10, 3, a[0])
                c.fill(x - 9, y - 1, 18, 2, a[2])
                c.fill(x - 8, y - 1, 13, 1, a[4])
                c.fill(x - 3, y + 1, 7, 22, a[0])
                c.fill(x - 2, y + 1, 5, 20, a[1])
                c.fill(x - 1, y + 1, 2, 19, a[3])
                c.oval(x, y + 22, 9, 2, a[1])
                c.oval(x, y + 21, 6, 1, a[3])
                c.glow(x, y + 13, 24, a[1], 0.65)
            }
        default:
            for x in [48, 135] {
                c.fill(x - 2, 0, 5, H, p[1])
                c.fill(x - 1, 0, 3, H, p[3])
                c.fill(x - 1, 0, 1, H, p[5])
                for y in stride(from: 10, to: H, by: 24) {
                    c.fill(x - 4, y, 9, 4, p[0])
                    c.fill(x - 4, y, 9, 2, a[1])
                    c.fill(x - 4, y, 9, 1, a[3])
                }
            }
            for (x, y) in glints[4] {
                c.oval(x, y, 11, 11, p[0])
                c.loop(x, y, 10, a[1], 2)
                c.loop(x, y, 8, p[5])
                if x == 12 || x == 137 {
                    c.path([(x, y + 6), (x, y - 6), (x - 4, y - 2), (x, y + 2), (x + 4, y - 2), (x, y - 6)], a[2])
                } else {
                    c.path([(x, y - 6), (x + 4, y), (x, y + 6), (x - 4, y), (x, y - 6)], a[3], 2)
                }
                c.glow(x, y, 15, a[2], 0.45)
            }
        }
        var wide = PixelCanvas(width: 184 + sheetMargin * 2, height: H)
        wide.blit(c.image, sheetMargin, 0)
        return wide.image
    }

    /// A timbered gallery seen from the shaft, `wallWidth` pixels wide and three rows high.
    private static func tunnel(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ p: [RGBA]) {
        c.fill(x, y, wallWidth, 33, RGBA(0x0d111d))
        c.glow(x + 11, y + 9, 16, RGBA(0xffa820), 0.4)
        for (px, d) in [(x + 1, 1), (x + 20, -1)] {
            c.fill(px, y, 5, 33, RGBA(0x452628))
            c.fill(px, y, 2, 33, RGBA(0x955532))
            c.line(px + 2, y + 11, px + 2 + 7 * d, y + 4, RGBA(0x754027), 3)
            c.fill(px, y + 26, 5, 3, p[3])
            c.plot(px + 2, y + 27, p[6])
        }
        c.fill(x, y - 2, wallWidth, 6, RGBA(0x2a181e))
        c.fill(x, y - 2, wallWidth, 4, RGBA(0x78462e))
        c.fill(x, y - 2, wallWidth, 1, RGBA(0xc27943))
        c.fill(x, y + 32, wallWidth, 2, p[4])
        c.fill(x, y + 32, wallWidth, 1, p[5])
        c.art(
            x + 5, y + 20,
            [
                "....kk..kk......", "..kkyGkkyGkk....", ".kyYGgyYGGygk...", "kiiiiiiiiiiiiik.", "kPpppppppppppPk.",
                ".kPpPPPPPPPpPk..", ".kpypppppppypk..", "..kPPPPPPPPPk...", "...kkkkkkkkk....", "...kik...kik....",
                "...kPk...kPk....", "...kkk...kkk....",
            ])
    }

    // MARK: Meadow and frame

    /// Tree, tufts and mushrooms on the walls, at the size of the detailed blocks. The bottom row is the ground.
    static let meadowHeight = 46
    static func meadow(_ mine: Mine = .old) -> PixelImage {
        guard mine == .old else { return Grade.of(mine.look).apply(meadow()) }
        var hi = PixelCanvas(width: 368, height: meadowHeight * 2)
        var c = PixelCanvas(width: 184, height: meadowHeight)
        let a = accents[0], p = rock[0], y = meadowHeight
        oak(&hi, 27, y * 2)
        for x in [3, 19, 162, 171, 180] {
            for i in -3...3 {
                let h = noise(x, i) % 5 + 2
                c.line(x, y - 1, x + i, y - h, a[1], 2)
                c.line(x, y - 2, x + i, y - h, a[2])
                c.plot(x + i, y - h, a[3])
            }
        }
        for x in [5, 21, 167, 176] {
            let h = x % 5 + 4
            c.fill(x - 1, y - h, 3, h, p[0])
            c.fill(x, y - h, 2, h, RGBA(0xffdb8a))
            c.oval(x, y - h, 4, 2, p[0])
            c.oval(x, y - h - 1, 3, 2, RGBA(0xcf3929))
            c.fill(x - 3, y - h, 7, 1, RGBA(0xfc7b36))
            c.fill(x - 1, y - h - 2, 2, 1, RGBA(0xffffcf))
            c.plot(x + 2, y - h - 1, RGBA(0xfff0ac))
        }
        hi.blit(doubleSize(c.image), 0, 0)
        return hi.image
    }

    /// Soft darkness around the working area. It belongs to the view, not to the rock.
    static func shade() -> PixelImage {
        var c = PixelCanvas(width: 184, height: 122)
        for y in 0..<122 {
            for x in 0..<184 {
                let v =
                    pow(abs(Double(x - 92)) / 92, 3) * 0.39 + pow(max(0, Double(y - 72)) / 50, 1.3) * 0.65 + pow(
                        max(0, Double(12 - y)) / 12, 2) * 0.36
                if v > 0 { c.plot(x, y, RGBA(0x090916).alpha(min(0.9, v))) }
            }
        }
        return c.image
    }

    private static func doubleSize(_ img: PixelImage) -> PixelImage {
        var p = PixelImage(width: img.width * 2, height: img.height * 2)
        for y in 0..<p.height { for x in 0..<p.width { p[x, y] = img[x / 2, y / 2] } }
        return p
    }

    // MARK: Animated details

    /// Torches the crew leaves on the walls, one every four rows on alternating sides.
    static func torches(from first: Int, to last: Int) -> [(x: Int, row: Int)] {
        guard first <= last else { return [] }
        return (first...last).filter { $0 & 3 == 0 }.map { (x: $0 & 7 == 0 ? 20 : 163, row: $0) }
    }

    static func torch(_ c: inout PixelCanvas, _ x: Int, _ y: Int, clock: Double) {
        let i = Int(clock * 50) % 320
        let time = Double(i) * Double.pi * 2 / 320
        let fire = palette([0xc33311, 0xf4630a, 0xffa820, 0xffd351, 0xffffac])
        c.fill(x - 1, y - 6, 2, 7, RGBA(0x492319))
        c.fill(x, y - 5, 1, 6, RGBA(0xd38937))
        c.fill(x - 2, y - 6, 4, 2, RGBA(0x0b121d))
        c.fill(x - 2, y - 6, 4, 1, RGBA(0xcca577))
        let k = (i / 5 + x) % 4
        let py = y - 7
        c.glow(x, py, 22 + Int(2 * sin(time * 13 + Double(x))), fire[2], 0.63)
        c.glow(x, py, 10, fire[1], 0.6)
        c.oval(x, py - 1, 1, 2, fire[2])
        c.fill(x - 1, py - 2, 2, 3, fire[4])
        c.line(x, py - 1, x + k % 3 - 1, py - 3 - k % 2, fire[3])
        c.plot(x + 1 - k % 2, py - 5 - k, fire[3])
    }

    /// The part of a sheet's treasures that moves: glitter on crystals and gold, running lava.
    static func glint(_ c: inout PixelCanvas, look: Int, index: Int, _ x: Int, _ y: Int, clock: Double) {
        let t = look % 5
        let i = Int(clock * 50) % 320
        let time = Double(i) * Double.pi * 2 / 320
        let a = look < 5 ? accents[t] : accents[t].map(Grade.of(look).apply)
        switch t {
        case 1:
            c.glow(x, y, 14, RGBA(0xffa820), 0.5)
            lantern(&c, x, y)
        case 2, 4:
            let ph = sin(time * 3 + Double(index) * 5.5)
            if ph > 0.65 { c.sparkle(x, y, a[4], ph > 0.9 ? 2 : 1) }
        case 3:
            c.glow(x, y, 17, a[2], 0.2 + 0.12 * sin(time * 6 + Double(x)))
            if index < 2 { for j in 0..<3 { c.fill(x - 1, y - 11 + ((i / 2 + j * 6) % 18), 2, 2, a[4]) } }
        default:
            break
        }
    }
}
