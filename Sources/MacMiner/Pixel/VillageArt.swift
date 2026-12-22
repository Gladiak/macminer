import Foundation

/// The Village buildings in HD-2D: 72×60 sprites at twice the pixel density, 7-tone ramps lit from the top left,
/// textured materials, soft ground shadows and a light pass (bloom, embers, smoke) drawn after the outline.
enum VillageArt {
    enum Building: CaseIterable { case tavern, forge, expeditions, guildHall, shards, journal, records }

    static let size = (w: 72, h: 60)
    static let ground = 56

    @MainActor static let sprites: [Building: PixelImage] =
        Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, draw($0)) })

    // MARK: Ramps (dark → light)
    private static func ramp(_ a: [UInt32]) -> [RGBA] { a.map { RGBA($0) } }
    static let ink = RGBA(0x140D19)
    static let wood = ramp([0x271815, 0x402119, 0x693B21, 0x986039, 0xBB8043, 0xD9A66A, 0xF0D29A])
    static let plaster = ramp([0x4A3C32, 0x75604F, 0xA08A70, 0xC4AC88, 0xDCC7A0, 0xECDDBA, 0xF9F0D8])
    static let stone = ramp([0x171820, 0x2D303A, 0x404550, 0x59606B, 0x78838B, 0xA6AAAC, 0xE3DDC1])
    static let redTile = ramp([0x2A1018, 0x531A22, 0x7F2A2A, 0xA83C32, 0xCC5A3E, 0xE8845A, 0xFFB985])
    static let slate = ramp([0x14161F, 0x232838, 0x343C52, 0x48536E, 0x617090, 0x8798B4, 0xB9C6D9])
    static let blueTile = ramp([0x0D1A2A, 0x173250, 0x214A72, 0x2F6494, 0x4683B5, 0x6AA6D2, 0xA5D3EF])
    static let canvas = ramp([0x3B3026, 0x66563F, 0x917C5C, 0xB8A27C, 0xD6C29B, 0xEBDCB9, 0xFAF1DA])
    static let warm = ramp([0x7A3410, 0xC45A14, 0xF08A1E, 0xFFB347, 0xFFD36B, 0xFFEAA0, 0xFFF8DC])
    static let fire = ramp([0x821F18, 0xED3C0E, 0xFF7716, 0xFFC337, 0xFFFBA6])
    static let amber = ramp([0x644022, 0xB77527, 0xDFA637, 0xFFDA62, 0xFFFFAE])
    static let banner = ramp([0x3A0F14, 0x6E1C22, 0xA02C2C, 0xCC4A3A, 0xE8785A])
    static let gold = ramp([0x5A3A12, 0x9C6A1E, 0xD9A23A, 0xF7C843, 0xFFF0A0])
    static let leaf = ramp([0x22260E, 0x35451C, 0x506323, 0x708731, 0x93AF3E, 0xBCD04F, 0xEDEE85])

    private static func noise(_ x: Int, _ y: Int, _ k: Int = 0) -> Int {
        var v = UInt32(truncatingIfNeeded: x &* 7_142_327 &+ y &* 122_557 &+ k &* 91_813 &+ 3495)
        v = (v ^ (v >> 16)) &* 0x7FEB_352D
        v = (v ^ (v >> 15)) &* 0x846C_A68B
        return Int(v ^ (v >> 16))
    }
    private static func pick(_ p: [RGBA], _ v: Int) -> RGBA { p[min(p.count - 1, max(0, v))] }

    // MARK: Drawing
    static func draw(_ b: Building) -> PixelImage {
        var c = PixelCanvas(width: size.w, height: size.h)
        switch b {
        case .tavern: tavern(&c)
        case .forge: forge(&c)
        case .expeditions: camp(&c)
        case .guildHall: guildHall(&c)
        case .shards: shrine(&c)
        case .journal: campfire(&c)
        case .records: archive(&c)
        }
        var out = PixelCanvas(width: size.w, height: size.h)
        out.pixels = outlined(c.image).pixels
        switch b {
        case .tavern: tavernLights(&out)
        case .forge: forgeLights(&out)
        case .expeditions: campLights(&out)
        case .guildHall: hallLights(&out)
        case .shards: shrineLights(&out)
        case .journal: campfireLights(&out)
        case .records: archiveLights(&out)
        }
        return out.image
    }

    /// Ink outline around solid pixels; faint pixels (shadows, haze) are left alone.
    static func outlined(_ img: PixelImage) -> PixelImage {
        var out = img
        for y in 0..<img.height {
            for x in 0..<img.width where img[x, y].a == 0 {
                let near = [(1, 0), (-1, 0), (0, 1), (0, -1)].contains { dx, dy in
                    let xx = x + dx, yy = y + dy
                    return xx >= 0 && yy >= 0 && xx < img.width && yy < img.height && img[xx, yy].a >= 200
                }
                if near { out[x, y] = ink }
            }
        }
        return out
    }

    /// Soft contact shadow under a building.
    static func shadow(_ c: inout PixelCanvas, _ x0: Int, _ x1: Int) {
        for y in ground - 1...ground + 2 {
            for x in x0 - 3...x1 + 3 {
                let edge = min(x - x0 + 3, x1 + 3 - x)
                let a = 0.42 * min(1, Double(edge) / 5) * (y == ground + 2 ? 0.45 : 1)
                c.plot(x, y, RGBA(0x0A0710).alpha(a))
            }
        }
    }

    /// A textured surface lit from the top left.
    static func surface(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ p: [RGBA], _ base: Int, key: Int = 0) {
        for j in 0..<h {
            for i in 0..<w {
                let n = noise(x + i, y + j, key)
                var v = base - (i * 2 >= w * 3 / 2 ? 1 : 0)
                if n % 9 == 0 { v += 1 } else if n % 7 == 0 { v -= 1 }
                if j == 0 || i == 0 { v += 1 }
                if j == h - 1 { v -= 1 }
                c.plot(x + i, y + j, pick(p, v))
            }
        }
    }

    /// Brick or stone courses, each block with its own tone.
    static func bricks(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, _ p: [RGBA], base: Int = 3, bw: Int = 7, bh: Int = 4) {
        c.fill(x, y, w, h, p[1])
        for row in 0..<((h + bh - 1) / bh) {
            let off = row % 2 == 0 ? 0 : bw / 2 + 1
            var bx = -off
            var col = 0
            while bx < w {
                let x0 = max(0, bx), x1 = min(w, bx + bw - 1)
                let y0 = row * bh, y1 = min(h, y0 + bh - 1)
                let tone = base + noise(row, col, x) % 3 - 1 - (bx > w * 2 / 3 ? 1 : 0)
                for j in y0..<y1 {
                    for i in x0..<x1 {
                        var v = tone
                        if j == y0 { v += 1 }
                        if i == x0 && bx >= 0 { v += 1 }
                        if j == y1 - 1 { v -= 1 }
                        if noise(x + i, y + j) % 11 == 0 { v -= 1 }
                        c.plot(x + i, y + j, pick(p, v))
                    }
                }
                bx += bw
                col += 1
            }
        }
    }

    /// Wooden planks, vertical or horizontal, with grain.
    static func planks(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, base: Int = 3, vertical: Bool = true, pw: Int = 4) {
        for j in 0..<h {
            for i in 0..<w {
                let k = vertical ? i : j
                let plank = k / pw, edge = k % pw
                var v = base + noise(plank, 7, x) % 3 - 1
                if edge == 0 { v = 1 } else if edge == 1 { v += 1 }
                if noise(x + i, y + j) % 6 == 0 { v -= 1 }
                c.plot(x + i, y + j, pick(wood, v))
            }
        }
    }

    /// A pitched, tiled roof from (x0, top), `w` wide and `h` tall; lit on the left slope.
    static func roof(_ c: inout PixelCanvas, _ x0: Int, _ top: Int, _ w: Int, _ h: Int, _ p: [RGBA]) {
        let mid = x0 + w / 2
        for r in 0..<h {
            let inset = (h - 1 - r) * (w / 2) / h
            let a = x0 + inset, b = x0 + w - inset
            for x in a..<b {
                let band = r / 3, inBand = r % 3
                let tile = (x + (band % 2) * 3) / 6
                var v = x < mid ? 4 : 3
                v += noise(tile, band, x0) % 3 == 0 ? 1 : 0
                if inBand == 2 { v -= 2 }                      // shadow under each course
                if (x + (band % 2) * 3) % 6 == 0 { v -= 1 }     // gaps between tiles
                if x == a || x == a + 1 { v = 5 }              // lit verge
                if x >= b - 2 { v = 1 }                         // shaded verge
                if r == 0 { v = 6 }
                c.plot(x, top + r, pick(p, v))
            }
        }
        c.fill(x0, top + h - 1, w, 1, p[0])                    // eave
    }

    /// Shadow cast by an eave on the wall below.
    static func eaveShadow(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int) {
        c.fill(x, y, w, 2, RGBA(0x0A0710).alpha(0.45))
        c.fill(x, y + 2, w, 1, RGBA(0x0A0710).alpha(0.2))
    }

    /// A lit window: wooden frame, warm glass with a gradient, mullions and a sill.
    static func window(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, arch: Bool = false) {
        c.fill(x - 1, y - 1, w + 2, h + 2, wood[1])
        for j in 0..<h {
            for i in 0..<w {
                if arch, j < 2, (i == 0 || i == w - 1) && j == 0 { continue }
                let v = 6 - (i + j) * 4 / (w + h)
                c.plot(x + i, y + j, warm[max(2, v)])
            }
        }
        c.fill(x + w / 2, y, 1, h, wood[2])
        c.fill(x, y + h / 2, w, 1, wood[2])
        c.fill(x - 2, y + h + 1, w + 4, 1, wood[4])
        c.fill(x - 2, y + h + 2, w + 4, 1, wood[1])
    }

    static func windowGlow(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        c.glow(x + w / 2, y + h / 2, max(w, h) + 3, warm[4], 0.32)
    }

    static func lantern(_ c: inout PixelCanvas, _ x: Int, _ y: Int) {
        c.fill(x - 1, y - 2, 3, 1, stone[1])
        c.fill(x - 2, y - 1, 5, 5, stone[1])
        c.fill(x - 1, y, 3, 3, warm[5])
        c.plot(x, y + 1, warm[6])
    }

    // MARK: Tavern
    static func tavern(_ c: inout PixelCanvas) {
        shadow(&c, 9, 63)
        bricks(&c, 10, 49, 53, 7, stone, base: 3, bw: 6, bh: 3)                 // stone footing
        surface(&c, 10, 29, 53, 20, plaster, 4, key: 1)                       // plaster
        for x in [10, 35, 61] {                                               // timber frame
            c.fill(x, 29, 2, 20, wood[2]); c.fill(x, 29, 1, 20, wood[4])
        }
        c.fill(10, 39, 53, 2, wood[2]); c.fill(10, 39, 53, 1, wood[4])
        c.line(12, 38, 20, 30, wood[2], 2); c.line(60, 38, 52, 30, wood[2], 2)
        roof(&c, 4, 7, 65, 24, redTile)
        eaveShadow(&c, 10, 31, 53)
        bricks(&c, 47, 1, 7, 18, stone, base: 4, bw: 4, bh: 3)                // chimney
        c.fill(46, 0, 9, 2, stone[2]); c.fill(46, 0, 9, 1, stone[4])
        window(&c, 32, 17, 7, 6)                                              // dormer light
        window(&c, 16, 33, 10, 9)
        window(&c, 46, 33, 10, 9)
        c.fill(29, 40, 14, 16, wood[0])                                       // arched door
        planks(&c, 30, 42, 12, 14, base: 3)
        c.fill(31, 41, 10, 1, wood[0]); c.fill(32, 40, 8, 1, wood[0])
        c.fill(30, 45, 12, 1, stone[2]); c.fill(30, 51, 12, 1, stone[2])
        c.plot(39, 48, gold[3])
        c.fill(0, 33, 10, 2, wood[1]); c.fill(1, 33, 8, 1, wood[3])          // sign bracket
        c.fill(2, 35, 1, 2, stone[3]); c.fill(7, 35, 1, 2, stone[3])
        planks(&c, 0, 37, 10, 9, base: 4, vertical: false, pw: 3)             // sign with a mug
        c.fill(3, 39, 4, 5, gold[3]); c.fill(3, 39, 4, 1, gold[4]); c.fill(7, 40, 1, 3, gold[2])
        c.fill(3, 38, 4, 1, RGBA(0xFFF8E8))
    }

    static func tavernLights(_ c: inout PixelCanvas) {
        windowGlow(&c, 16, 33, 10, 9); windowGlow(&c, 46, 33, 10, 9); windowGlow(&c, 32, 17, 7, 6)
        lantern(&c, 27, 43)
        c.glow(27, 44, 7, warm[4], 0.45)
        for (i, (x, y)) in [(50, -0), (52, -3), (49, -5)].enumerated() {    // chimney smoke
            c.oval(x + i, y, 2, 1, RGBA(0xC9C3D0).alpha(0.35))
        }
    }

    // MARK: Forge
    static func forge(_ c: inout PixelCanvas) {
        shadow(&c, 6, 66)
        bricks(&c, 6, 29, 60, 27, stone, base: 3, bw: 8, bh: 4)
        roof(&c, 2, 11, 66, 20, slate)
        eaveShadow(&c, 6, 30, 60)
        bricks(&c, 52, 0, 11, 24, stone, base: 2, bw: 5, bh: 3)               // chimney
        c.fill(51, 0, 13, 2, stone[3])
        // The open forge mouth: an arch of voussoirs around a glowing hearth.
        for j in 0..<20 {
            let half = j < 4 ? 10 + j : 14
            for i in -half..<half {
                let d = Double(abs(i)) / 14
                let heat = max(0, 1 - Double(abs(j - 13)) / 10) * (1 - d * 0.7)
                c.plot(30 + i, 36 + j, RGBA(0x1A0D0A).mix(RGBA(0x7A2A10), heat))
            }
        }
        for a in 0..<15 {                                                      // arch stones
            let t = Double(a) / 14 * Double.pi
            let x = 30 + Int((15.5 * cos(Double.pi - t)).rounded()), y = 40 - Int((5.5 * sin(t)).rounded())
            c.fill(x - 1, y - 1, 3, 3, a % 2 == 0 ? stone[4] : stone[3])
            c.plot(x - 1, y - 1, stone[5])
        }
        c.fill(21, 46, 18, 5, stone[1])                                        // hearth bed and coals
        for i in 0..<16 { c.plot(22 + i, 46 - noise(i, 1) % 2, pick(fire, 1 + noise(i, 2) % 3)) }
        for i in 0..<14 { c.plot(23 + i, 47, pick(fire, 2 + noise(i, 3) % 3)) }
        c.fill(24, 50, 14, 2, stone[3]); c.fill(24, 50, 14, 1, stone[5])     // anvil
        c.fill(20, 50, 4, 1, stone[3]); c.fill(21, 51, 3, 1, stone[2])
        c.fill(28, 52, 6, 3, stone[2]); c.fill(26, 55, 10, 1, stone[1])
        window(&c, 48, 37, 9, 8)
        c.fill(60, 47, 4, 9, wood[2]); c.fill(60, 47, 4, 1, wood[4])         // barrel of tools
        c.line(61, 46, 59, 40, wood[3]); c.fill(58, 39, 3, 2, stone[4])
    }

    static func forgeLights(_ c: inout PixelCanvas) {
        c.glow(30, 46, 17, fire[2], 0.42)
        c.glow(30, 47, 7, fire[3], 0.5)
        windowGlow(&c, 48, 37, 9, 8)
        c.glow(57, 1, 6, fire[2], 0.5)
        for (x, y) in [(55, -0), (58, 2), (60, 0), (34, 40), (27, 42), (31, 38)] { c.plot(x, y, fire[4]) }
    }

    // MARK: Expedition camp
    static func camp(_ c: inout PixelCanvas) {
        shadow(&c, 3, 68)
        let apex = (x: 24, y: 14)
        for r in 0..<(ground - apex.y) {                                       // tent
            let half = r * 21 / (ground - apex.y)
            for i in -half...half {
                let lit = i < 0
                var v = lit ? 5 : 3
                if (i + 40) % 7 == 0 { v -= 1 }
                if noise(i, r) % 13 == 0 { v -= 1 }
                if i == -half { v = 6 }
                if i == half { v = 2 }
                c.plot(apex.x + i, apex.y + r, pick(canvas, v))
            }
        }
        for r in 16..<(ground - apex.y) {                                      // open flap and the glow inside
            let half = (r - 16) * 7 / (ground - apex.y - 16)
            for i in -half...half {
                let heat = 1 - Double(ground - apex.y - r) / 26
                c.plot(apex.x + 1 + i, apex.y + r, RGBA(0x1E140E).mix(RGBA(0x6A3A18), max(0, heat)))
            }
        }
        c.line(apex.x + 1, apex.y + 16, apex.x - 6, ground - 1, canvas[6])
        c.fill(apex.x - 1, apex.y - 3, 2, 4, wood[3])
        c.line(apex.x - 21, ground - 1, apex.x - 26, ground - 1, wood[2])      // ropes and pegs
        c.line(apex.x - 2, apex.y + 2, 0, ground - 3, wood[4])
        c.line(apex.x + 3, apex.y + 2, 49, ground - 3, wood[3])
        c.fill(56, 3, 2, 53, wood[2]); c.fill(56, 3, 1, 53, wood[4])          // flag pole
        c.fill(55, 2, 4, 2, gold[3])
        for j in 0..<11 {                                                      // swallowtail banner
            let len = j < 4 || j > 6 ? 14 : 14 - (3 - abs(j - 5)) * 3
            for i in 0..<len {
                var v = 3 - (i + noise(i, j) % 3) / 6
                if j == 0 { v = 4 }
                c.plot(58 + i, 4 + j, pick(banner, v))
            }
        }
        c.line(62, 6, 66, 11, gold[3]); c.line(66, 6, 62, 11, stone[5])       // crossed pick and map
        // Pack with a bedroll and a map tube.
        for j in 0..<12 { for i in 0..<11 { c.plot(58 + i, 44 + j, pick(wood, (i < 3 ? 4 : 3) - (j > 9 ? 1 : 0) + (noise(i, j) % 8 == 0 ? -1 : 0))) } }
        c.fill(60, 44, 1, 12, wood[1]); c.fill(66, 44, 1, 12, wood[1])
        c.fill(57, 39, 14, 5, canvas[3]); c.fill(57, 39, 14, 2, canvas[5]); c.fill(57, 43, 14, 1, canvas[1])
        c.fill(61, 39, 1, 5, banner[2]); c.fill(66, 39, 1, 5, banner[2])
        c.fill(46, 52, 10, 3, wood[2]); c.fill(46, 52, 10, 1, wood[4])        // campfire logs
        c.line(45, 55, 55, 51, wood[1], 2)
        c.fill(40, 54, 4, 2, stone[3]); c.fill(53, 54, 3, 2, stone[4])
    }

    static func campLights(_ c: inout PixelCanvas) {
        let flame: [(Int, Int, Int)] = [(49, 51, 1), (50, 50, 2), (51, 49, 2), (50, 48, 3), (51, 47, 4), (52, 50, 2), (50, 46, 4)]
        for (x, y, v) in flame { c.plot(x, y, fire[v]); c.plot(x + 1, y + 1, fire[max(0, v - 1)]) }
        c.glow(51, 50, 10, fire[2], 0.45)
        c.glow(25, 48, 8, warm[3], 0.35)
        for (x, y) in [(48, 43), (53, 41), (50, 38)] { c.plot(x, y, fire[4]) }
    }

    // MARK: Guild Hall
    static func guildHall(_ c: inout PixelCanvas) {
        shadow(&c, 2, 70)
        for (k, (x, w)) in [(2, 68), (5, 62), (8, 56)].enumerated() {          // steps
            let y = 54 - k * 2
            c.fill(x, y, w, 2, stone[3]); c.fill(x, y, w, 1, stone[5])
            c.fill(x + w - 6, y, 6, 2, stone[2])
        }
        bricks(&c, 10, 24, 52, 26, stone, base: 1, bw: 9, bh: 4)              // cella in shadow
        c.fill(30, 33, 12, 17, RGBA(0x1C1012))                                 // doorway with a banner
        for j in 0..<13 { for i in 0..<8 { c.plot(32 + i, 33 + j, pick(banner, 3 - i / 4 - (j > 10 ? 1 : 0))) } }
        c.fill(32, 46, 2, 1, banner[2]); c.fill(38, 46, 2, 1, banner[2]); c.fill(34, 47, 4, 1, banner[2])
        c.fill(35, 36, 2, 5, gold[3]); c.fill(33, 37, 6, 2, gold[3]); c.plot(35, 36, gold[4])
        for x in [11, 21, 45, 55] {                                            // fluted columns
            c.fill(x - 1, 24, 8, 2, stone[5]); c.fill(x - 1, 48, 8, 2, stone[4])
            for i in 0..<6 {
                let v = [5, 6, 5, 4, 3, 2][i]
                c.fill(x + i, 26, 1, 22, stone[v])
            }
            c.fill(x + 2, 26, 1, 22, stone[4])
        }
        c.fill(6, 19, 60, 5, stone[4]); c.fill(6, 19, 60, 1, stone[6])       // architrave and frieze
        for x in stride(from: 8, to: 64, by: 6) { c.fill(x, 21, 2, 2, stone[2]) }
        c.fill(6, 23, 60, 1, stone[2])
        for r in 0..<14 {                                                      // pediment
            let inset = (13 - r) * 31 / 14
            for x in (4 + inset)..<(68 - inset) {
                var v = x < 36 ? 4 : 3
                if x <= 5 + inset { v = 6 } else if x >= 66 - inset { v = 1 }
                if r == 13 { v = 2 }
                if noise(x, r) % 10 == 0 { v -= 1 }
                c.plot(x, 5 + r, pick(stone, v))
            }
        }
        for r in 3..<12 {                                                      // tympanum
            let inset = (13 - r) * 31 / 14 + 4
            c.fill(4 + inset, 5 + r, 64 - 2 * inset, 1, stone[2])
        }
        c.fill(33, 10, 6, 5, gold[3]); c.fill(33, 10, 6, 1, gold[4])          // guild crest: an anvil
        c.fill(31, 10, 2, 2, gold[2]); c.fill(35, 15, 2, 2, gold[2])
    }

    static func hallLights(_ c: inout PixelCanvas) {
        c.glow(36, 42, 9, warm[3], 0.35)
        for x in [16, 56] {                                                    // braziers
            c.fill(x - 2, 45, 5, 3, stone[2]); c.fill(x - 1, 48, 3, 2, stone[1])
            c.plot(x, 43, fire[3]); c.plot(x - 1, 44, fire[2]); c.plot(x + 1, 44, fire[2]); c.plot(x, 44, fire[4])
            c.glow(x, 44, 6, fire[2], 0.45)
        }
        c.sparkle(39, 9, gold[4], 2)
    }

    // MARK: Core Shard shrine
    static func shrine(_ c: inout PixelCanvas) {
        shadow(&c, 10, 62)
        for (k, (x, w)) in [(10, 52), (14, 44), (19, 34)].enumerated() {      // plinth tiers
            let y = 52 - k * 4
            bricks(&c, x, y, w, 4, stone, base: 3 + k / 2, bw: 6, bh: 4)
            c.fill(x, y, w, 1, stone[5])
        }
        for x in [24, 34, 44] { c.fill(x, 46, 3, 2, amber[3]) }               // runes
        let p = [amber[0], amber[1], amber[2], amber[3], amber[4]]
        c.shard(24, 44, 14, 3, -4, p)
        c.shard(48, 44, 12, 3, 4, p)
        c.shard(31, 44, 22, 3, -2, p)
        c.shard(36, 44, 38, 6, 1, p)
        c.shard(42, 44, 18, 3, 3, p)
    }

    static func shrineLights(_ c: inout PixelCanvas) {
        c.glow(37, 24, 24, amber[3], 0.30)
        c.glow(37, 26, 10, amber[4], 0.35)
        for x in [24, 34, 44] { c.glow(x + 1, 47, 3, amber[3], 0.6) }
        c.sparkle(50, 12, amber[4], 3)
        c.sparkle(22, 20, amber[4], 2)
        for (x, y) in [(18, 30), (56, 26), (28, 8), (47, 4), (60, 38)] { c.plot(x, y, amber[4].alpha(0.85)) }
    }

    // MARK: Records archive
    /// Two logs, a kettle over the fire, and the crew's book open on a stump.
    static func campfire(_ c: inout PixelCanvas) {
        shadow(&c, 6, 66)
        for (x, w) in [(6, 18), (48, 18)] {                                    // logs to sit on
            surface(&c, x, 47, w, 8, wood, 3)
            c.oval(x + (x < 30 ? w - 1 : 0), 51, 2, 4, wood[5]); c.oval(x + (x < 30 ? w - 1 : 0), 51, 1, 2, wood[3])
        }
        c.line(24, 55, 36, 14, wood[3], 2); c.line(48, 55, 36, 14, wood[4], 2) // tripod
        c.fill(35, 14, 2, 14, stone[2])
        c.oval(36, 33, 7, 6, stone[2]); c.oval(35, 32, 5, 4, stone[3]); c.fill(29, 28, 14, 2, stone[4])
        for x in stride(from: 26, to: 46, by: 5) { c.oval(x, 54, 3, 2, stone[3]); c.fill(x - 1, 53, 3, 1, stone[5]) }
        c.line(29, 52, 43, 48, wood[2], 2); c.line(43, 52, 29, 48, wood[3], 2)
        surface(&c, 52, 36, 12, 11, wood, 2)                                   // stump and book
        c.fill(50, 33, 16, 3, banner[2]); c.fill(51, 31, 7, 3, canvas[5]); c.fill(58, 31, 7, 3, canvas[6]); c.fill(58, 31, 1, 4, canvas[2])
        c.fill(52, 32, 4, 1, canvas[2]); c.fill(60, 32, 4, 1, canvas[3])
    }

    static func campfireLights(_ c: inout PixelCanvas) {
        c.glow(36, 46, 20, fire[2], 0.45)
        for (x, h, k) in [(32, 6, 1), (36, 10, 2), (40, 7, 1), (35, 6, 3), (37, 5, 4)] { c.line(x, 51, x + (x % 3 - 1), 51 - h, fire[k], 2) }
    }

    static func archive(_ c: inout PixelCanvas) {
        shadow(&c, 8, 64)
        bricks(&c, 9, 28, 54, 28, stone, base: 3, bw: 9, bh: 4)
        roof(&c, 4, 6, 64, 24, blueTile)
        eaveShadow(&c, 9, 30, 54)
        c.oval(36, 19, 4, 4, wood[1]); c.oval(36, 19, 3, 3, warm[4])          // rose window
        c.fill(36, 16, 1, 7, wood[2]); c.fill(33, 19, 7, 1, wood[2]); c.plot(35, 18, warm[6])
        // Open double door onto the shelves.
        c.fill(24, 34, 24, 22, wood[0])
        c.fill(25, 33, 22, 1, wood[0])
        let spines = [banner[3], blueTile[4], leaf[4], gold[3], wood[4], banner[2], blueTile[3], leaf[3]]
        for (s, y) in [36, 42, 48].enumerated() {
            c.fill(25, y + 5, 22, 1, wood[3])
            var x = 26
            var k = s * 3
            while x < 46 {
                let w = 1 + noise(k, s) % 2, h = 3 + noise(s, k) % 3
                c.fill(x, y + 5 - h, w, h, spines[k % spines.count])
                c.plot(x, y + 5 - h, spines[k % spines.count].mix(RGBA(0xFFFFFF), 0.35))
                x += w + (noise(k, 9) % 5 == 0 ? 1 : 0)
                k += 1
            }
        }
        planks(&c, 18, 34, 6, 22, base: 4)                                     // open door leaves
        planks(&c, 48, 34, 6, 22, base: 2)
        c.fill(19, 40, 4, 1, stone[2]); c.fill(49, 40, 4, 1, stone[2])
        c.fill(19, 50, 4, 1, stone[2]); c.fill(49, 50, 4, 1, stone[2])
        window(&c, 12, 36, 3, 10, arch: true)
        window(&c, 57, 36, 3, 10, arch: true)
        c.fill(30, 52, 12, 4, wood[3]); c.fill(30, 52, 12, 1, wood[5])        // reading desk with a book
        c.fill(32, 50, 8, 2, canvas[5]); c.fill(35, 50, 1, 2, canvas[2])
    }

    static func archiveLights(_ c: inout PixelCanvas) {
        c.glow(36, 19, 7, warm[4], 0.35)
        c.fill(41, 47, 1, 3, canvas[6]); c.plot(41, 46, fire[4])               // candle on the desk
        c.glow(41, 47, 6, warm[4], 0.45)
        windowGlow(&c, 12, 36, 3, 10); windowGlow(&c, 57, 36, 3, 10)
    }

    // MARK: Diorama backdrop
    /// A small dusk landscape behind each building, blurred in the UI for depth of field.
    @MainActor static let backdrop: PixelImage = {
        let w = 100, h = 76, horizon = 56
        var c = PixelCanvas(width: w, height: h)
        for y in 0..<horizon {
            let t = Double(y) / Double(horizon)
            let col = t < 0.6 ? RGBA(0x17263A).mix(RGBA(0x355069), t / 0.6) : RGBA(0x355069).mix(RGBA(0xC98A5A), (t - 0.6) / 0.4)
            c.fill(0, y, w, 1, col)
        }
        for x in 0..<w {
            let m = horizon - 14 - Int(7 * sin(Double(x) / 9) + 4 * sin(Double(x) / 4.1))
            c.fill(x, m, 1, horizon - m, RGBA(0x2A3A4C))
            let n = horizon - 6 - Int(3 * sin(Double(x) / 5 + 1))
            c.fill(x, n, 1, horizon - n, RGBA(0x22303A))
        }
        for i in 0..<9 {                                                       // pines
            let x = (i * 23 + 5) % w, hgt = 8 + noise(i, 3) % 6
            for r in 0..<hgt { c.fill(x - r / 3, horizon - hgt + r, r / 3 * 2 + 1, 1, RGBA(0x1B2A22)) }
        }
        for y in horizon..<h {
            let t = Double(y - horizon) / Double(h - horizon)
            c.fill(0, y, w, 1, leaf[2].mix(leaf[1], t))
            for x in stride(from: (y * 7) % 5, to: w, by: 5) { c.plot(x, y, leaf[3]) }
        }
        return c.image
    }()
}

extension RGBA {
    /// Blend toward `o` by `t` (0…1).
    func mix(_ o: RGBA, _ t: Double) -> RGBA {
        func m(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8(clamping: Int((Double(a) * (1 - t) + Double(b) * t).rounded())) }
        return RGBA(r: m(r, o.r), g: m(g, o.g), b: m(b, o.b), a: m(a, o.a))
    }
}
