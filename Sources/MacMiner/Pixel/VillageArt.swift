import Foundation

/// The Village buildings, drawn in code like the rest of the pixel art (36×30 each).
enum VillageArt {
    enum Building: CaseIterable { case tavern, forge, expeditions, guildHall, shards, records }

    static let size = (w: 36, h: 30)

    // Palette (pixel art, not UI: the scene palette family).
    static let ink = RGBA(0x1A1420)
    static let woodD = RGBA(0x4A2F22), wood = RGBA(0x8B5A2B), woodL = RGBA(0xB9814A)
    static let plaster = RGBA(0xE6D3A8), plasterD = RGBA(0xBFA57A)
    static let stoneD = RGBA(0x4B4F5A), stone = RGBA(0x7A7F8C), stoneL = RGBA(0xA9AEB8)
    static let roofR = RGBA(0xB0483B), roofRD = RGBA(0x75302A)
    static let roofS = RGBA(0x4F5A6E), roofSD = RGBA(0x343B4A)
    static let roofB = RGBA(0x3E6A8C), roofBD = RGBA(0x274861)
    static let light = RGBA(0xFFD36B), lightL = RGBA(0xFFF1B8)
    static let fire = RGBA(0xFF7B2E), fireL = RGBA(0xFFC24A)
    static let canvas = RGBA(0xE9DDBF), canvasD = RGBA(0xB8A784)
    static let brass = RGBA(0xF7C843), bronze = RGBA(0xD9772B)
    static let core = RGBA(0xFFB347), coreL = RGBA(0xFFE3A3), coreD = RGBA(0xC4661C)
    static let grass = RGBA(0x4F7A3A), grassD = RGBA(0x2F4D24)

    @MainActor static let sprites: [Building: PixelImage] = Dictionary(uniqueKeysWithValues: Building.allCases.map { ($0, draw($0)) })

    static func draw(_ b: Building) -> PixelImage {
        var c = PixelCanvas(width: size.w, height: size.h)
        switch b {
        case .tavern: tavern(&c)
        case .forge: forge(&c)
        case .expeditions: camp(&c)
        case .guildHall: guildHall(&c)
        case .shards: shrine(&c)
        case .records: archive(&c)
        }
        return outlined(c.image)
    }

    /// A one-pixel ink outline around the shape.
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

    /// A pitched roof from (x0, top) spanning `w`, `h` rows tall.
    static func roof(_ c: inout PixelCanvas, _ x0: Int, _ top: Int, _ w: Int, _ h: Int, _ col: RGBA, _ dark: RGBA) {
        for r in 0..<h {
            let inset = (h - 1 - r) * (w / 2) / h
            c.fill(x0 + inset, top + r, w - 2 * inset, 1, r % 2 == 0 ? col : dark.mix(col, 0.5))
        }
        c.fill(x0, top + h - 1, w, 1, dark)
    }

    static func window(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int = 4, _ h: Int = 4) {
        c.fill(x - 1, y - 1, w + 2, h + 2, woodD)
        c.fill(x, y, w, h, light)
        c.fill(x, y, w, 1, lightL)
        c.fill(x + w / 2, y, 1, h, woodD)
    }

    static func tavern(_ c: inout PixelCanvas) {
        c.fill(5, 14, 26, 14, plaster)                          // walls
        c.fill(5, 27, 26, 1, plasterD)
        for x in [5, 17, 30] { c.fill(x, 14, 1, 14, wood) }     // timber frame
        c.fill(5, 20, 26, 1, wood)
        c.line(5, 20, 11, 14, wood); c.line(30, 20, 24, 14, wood)
        roof(&c, 2, 4, 32, 11, roofR, roofRD)
        c.fill(24, 2, 4, 6, stone); c.fill(24, 2, 4, 1, stoneL)  // chimney
        window(&c, 8, 16); window(&c, 23, 16)
        c.fill(15, 21, 6, 7, woodD); c.fill(16, 22, 4, 6, wood) // door
        c.plot(19, 25, brass)
        c.fill(1, 17, 4, 1, woodD); c.fill(1, 18, 1, 5, woodD)  // hanging sign with a mug
        c.fill(0, 19, 4, 5, woodL)
        c.fill(1, 20, 2, 3, brass); c.plot(3, 21, brass)
    }

    static func forge(_ c: inout PixelCanvas) {
        c.fill(3, 13, 30, 15, stone)                            // stone walls with courses
        for y in stride(from: 15, to: 28, by: 3) { c.fill(3, y, 30, 1, stoneD.mix(stone, 0.5)) }
        roof(&c, 1, 5, 34, 9, roofS, roofSD)
        c.fill(25, 0, 6, 10, stoneD); c.fill(25, 0, 6, 1, stone) // chimney with fire
        c.fill(26, 0, 4, 1, fire); c.plot(27, 0, fireL)
        c.fill(8, 17, 14, 11, ink)                              // open front, glowing hearth
        c.fill(9, 18, 12, 10, RGBA(0x3A1E14))
        c.glow(15, 25, 6, fire, 0.9)
        c.fill(11, 24, 8, 2, stoneD)                            // anvil
        c.fill(13, 26, 4, 2, stoneD); c.fill(11, 24, 8, 1, stoneL)
        window(&c, 25, 17, 4, 4)
    }

    static func camp(_ c: inout PixelCanvas) {
        for r in 0..<17 {                                        // tent
            let half = r * 11 / 16
            c.fill(14 - half, 11 + r, half * 2 + 1, 1, r % 3 == 0 ? canvasD : canvas)
        }
        c.line(14, 11, 14, 27, canvasD)
        for r in 6..<17 { let half = (r - 6) * 4 / 10; c.fill(14 - half, 11 + r, half * 2 + 1, 1, RGBA(0x3A2A20)) }
        c.fill(29, 3, 1, 25, woodD)                             // flag pole and banner
        c.fill(30, 3, 5, 4, bronze); c.fill(30, 6, 4, 1, RGBA(0x9C4A1C))
        c.fill(24, 24, 7, 4, wood); c.fill(24, 24, 7, 1, woodL) // pack with a rolled map
        c.fill(23, 22, 9, 2, canvas); c.plot(23, 22, canvasD); c.plot(31, 23, canvasD)
        c.fill(31, 27, 4, 1, woodD); c.plot(32, 26, fire); c.plot(33, 25, fireL); c.plot(33, 26, fire) // campfire
    }

    static func guildHall(_ c: inout PixelCanvas) {
        c.fill(2, 26, 32, 2, stoneD); c.fill(4, 24, 28, 2, stone) // steps
        c.fill(4, 12, 28, 2, stoneL)                              // architrave
        for x in [6, 12, 21, 27] {                                // columns
            c.fill(x, 14, 3, 10, stoneL); c.fill(x + 2, 14, 1, 10, stone)
        }
        c.fill(15, 14, 6, 10, RGBA(0x2A2230))                     // doorway with a banner
        c.fill(16, 14, 4, 6, bronze); c.plot(17, 20, bronze); c.plot(18, 20, bronze)
        c.plot(17, 16, brass); c.plot(18, 16, brass)
        for r in 0..<8 {                                          // pediment
            let inset = (7 - r) * 2
            c.fill(2 + inset, 4 + r, 32 - inset * 2, 1, r == 7 ? stone : stoneL)
        }
        c.fill(16, 7, 4, 3, brass)                               // crest
    }

    static func shrine(_ c: inout PixelCanvas) {
        c.glow(18, 13, 13, core, 0.35)
        c.fill(8, 24, 20, 4, stone); c.fill(8, 24, 20, 1, stoneL) // plinth
        c.fill(11, 21, 14, 3, stoneD); c.fill(11, 21, 14, 1, stone)
        let p = [coreD, core, RGBA(0xFFCF7A), coreL, RGBA(0xFFF8E0)]
        c.shard(12, 21, 9, 2, -2, p)                             // the big Core Shard and two small ones
        c.shard(24, 21, 8, 2, 2, p)
        c.shard(18, 21, 18, 3, 1, p)
        c.sparkle(26, 5, coreL, 2)
    }

    static func archive(_ c: inout PixelCanvas) {
        c.fill(6, 11, 24, 17, stone)                              // building
        for y in stride(from: 13, to: 28, by: 3) { c.fill(6, y, 24, 1, stoneD.mix(stone, 0.5)) }
        roof(&c, 4, 3, 28, 9, roofB, roofBD)
        c.oval(18, 7, 2, 2, light)                                // round window in the gable
        c.fill(10, 15, 16, 9, woodD)                              // bookshelves seen through the door
        let spines = [RGBA(0xB0483B), RGBA(0x3E6A8C), RGBA(0x4F7A3A), brass, RGBA(0x8B5A2B)]
        for (i, x) in stride(from: 11, to: 25, by: 2).enumerated() {
            c.fill(x, 16, 1, 3, spines[i % spines.count]); c.fill(x, 20, 1, 3, spines[(i + 2) % spines.count])
        }
        c.fill(10, 19, 16, 1, wood); c.fill(10, 23, 16, 1, wood)
        c.fill(4, 27, 28, 1, stoneD)
    }
}

extension RGBA {
    /// Blend toward `o` by `t` (0…1).
    func mix(_ o: RGBA, _ t: Double) -> RGBA {
        func m(_ a: UInt8, _ b: UInt8) -> UInt8 { UInt8(clamping: Int((Double(a) * (1 - t) + Double(b) * t).rounded())) }
        return RGBA(r: m(r, o.r), g: m(g, o.g), b: m(b, o.b), a: m(a, o.a))
    }
}
