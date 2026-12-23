import Foundation
import MacMinerCore

/// Pip the canary: a round head, a dark outline and a long slanted tail, facing right, at the crew's pixel density.
/// The silhouette and the nine plumages follow the author's reference sheet (2026-12-22).
@MainActor
enum PipArt {
    enum Pose: CaseIterable { case perch, blink, back, sing, sleep, preen, wingsUp, wingsDown }

    /// Row of the claws' bottom edge and column of the feet, where Pip touches the perch.
    static let width = 26, height = 26, feetX = 12, feetY = 24

    private static let ink = RGBA(0x17111A)

    // H/h head, L cheek, B/b back, W/w wing, C/c belly, T/t tail.
    private static func palette(_ p: Plumage) -> [Character: RGBA] {
        func ramp(_ v: [UInt32]) -> [Character: RGBA] {
            var out: [Character: RGBA] = ["K": ink, "P": RGBA(0xB8693A), "p": RGBA(0xF0A860), "F": RGBA(0xC27A48)]
            for (k, c) in zip("HhLBbWwCcTt", v) { out[k] = RGBA(c) }
            return out
        }
        return switch p {
        case .canary: ramp([0xFFD23C, 0xFFE981, 0xFFF6DC, 0xF7BC2C, 0xE8A421, 0xDB8E1C, 0xB5691A, 0xFFB43A, 0xE98B22, 0xB9791C, 0x8A5516])
        case .bluebird: ramp([0x62C3F2, 0x9BDDFA, 0xFFFFFF, 0x4BA6E6, 0x3C8BD6, 0x3F74CC, 0x3056A4, 0xF7FAFF, 0xCBDCEB, 0x2F63B4, 0x234882])
        case .moss: ramp([0xA8D63B, 0xCBEB6B, 0xDDF28E, 0x7FC13A, 0x5DAA35, 0x459A3A, 0x2F7A39, 0x9BD33A, 0x74B332, 0xB9D84A, 0x5C8E2E])
        case .robin: ramp([0x5FBDE8, 0x93DAF4, 0x7CCDF0, 0x4A9BDA, 0x3B80C6, 0x3A6BB4, 0x2A4E8C, 0xF5733A, 0xD65324, 0x2C5D96, 0x1F416C])
        case .lagoon: ramp([0x74CFCB, 0xA6E8E0, 0x8EDCD6, 0x4FB1C0, 0x3B95B0, 0x347BA0, 0x27597C, 0xF9823C, 0xDA5E26, 0x5FA9BC, 0x3A7690])
        case .lovebird: ramp([0xEF4E37, 0xFF8259, 0xF66A44, 0xA5D63F, 0x7FC23B, 0x52AA3C, 0x35843A, 0xFBFBF4, 0xCFD9E2, 0x3FA045, 0x2A7436])
        case .sunset: ramp([0xF38A2C, 0xFFB259, 0xFFF3DE, 0xE0762A, 0x8A7BE0, 0x6E8FD8, 0x3F7D9A, 0xFFE0A8, 0xF2BB6E, 0xD23A2A, 0x9A2420])
        case .ember: ramp([0xEE4136, 0xFF7654, 0xF4553C, 0xF9912F, 0xF07C28, 0xE0611F, 0xB4401C, 0xFF9F33, 0xEE7A27, 0xF08A2C, 0xA83A1C])
        case .dusk: ramp([0x9A92F5, 0xC0BBFF, 0xB3ADFC, 0x877DE6, 0x7568D2, 0x6A5CBE, 0x4F4396, 0xF4F4FF, 0xCDD0EC, 0x5A4DA6, 0x413679])
        }
    }

    private static let body = [
        "..........................",
        "..........................",
        "..........................",
        "..........................",
        "..........................",
        "..........................",
        "..........................",
        "..........................",
        "..........................",
        "........KBBBBBBLLCCCK.....",
        ".......KBBBBBBBLCCCCK.....",
        "......KbWWBBBBBCCCCCCK....",
        ".....KbWWWWBBBBCCCCCCK....",
        ".....KWWWWWWBBBCCCCCCK....",
        "....KwWWWWWWBBCCCCCCCK....",
        "...KwwwWWWWWBCCCCCCCcK....",
        "..KTwwwwWWWBCCCCCCCcK.....",
        ".KTTKKwwwwWCCCCCCccK......",
        "KTTK..KKwwccccccccK.......",
        "KtTK....KKKcccccKK........",
        "KtK........KKKKK..........",
        "KK..........F..F..........",
        "............F..F..........",
        "...........FF.FF..........",
        "..........................",
        "..........................",
    ]
    private static let head = [
        "...KKKKK...",
        ".KKhhhHHK..",
        "KHhhHHHHHK.",
        "KHhHHHHHHHK",
        "KHHHHHHHHHK",
        "KHHHHHHHHLK",
        "KHHHHHHHLLK",
        "KHHHHHHLLLK",
        "BHHHHHHLLK.",
        "BBHHHHLLL..",
    ]

    private static var cache: [String: PixelImage] = [:]
    /// The red cap of the winter weeks (`Feast.winter`).
    static var cap = false
    private static let capRows = ["....KKKKKK...", "..KKRRRRRrK..", ".KRRRRRRRRRK.", "KWWKWWWWWWWK.", "KWWKwWwWwWwK.", ".KK.........."]
    private static let capColors: [Character: RGBA] = ["K": ink, "R": RGBA(0xD8403A), "r": RGBA(0xF26A54), "W": RGBA(0xF7F3E8), "w": RGBA(0xCFCBC0)]

    static func image(_ p: Plumage, _ pose: Pose) -> PixelImage {
        let key = "\(p.rawValue)-\(pose)-\(cap)"
        if let i = cache[key] { return i }
        let i = draw(p, pose)
        cache[key] = i
        return i
    }

    private static func draw(_ p: Plumage, _ pose: Pose) -> PixelImage {
        let pal = palette(p)
        var c = PixelCanvas(width: width, height: height)
        let flying = pose == .wingsUp || pose == .wingsDown
        // Asleep it sinks into its feathers; in flight the feet are tucked in.
        let rows = body.enumerated().map { y, row in flying && y > 20 ? String(repeating: ".", count: 26) : row }
        c.blit(PixelImage(rows: rows, palette: pal), 0, 0)

        let hx = pose == .preen ? 6 : pose == .sleep ? 8 : pose == .back ? 8 : 9
        let hy = pose == .sleep ? 4 : pose == .preen ? 3 : pose == .sing ? 0 : 1
        if pose == .sing { c.fill(9, 9, 11, 1, pal["L"]!) }
        c.blit(PixelImage(rows: head, palette: pal), hx, hy)
        // Close the outline where the head meets the body.
        for y in hy + 8..<12 where c.pixels[y * width + hx - 1].a == 0 { c.plot(hx - 1, y, ink) }

        if cap { c.blit(PixelImage(rows: capRows, palette: capColors), pose == .back || pose == .preen ? hx : hx - 2, hy - 1, flip: pose == .back || pose == .preen) }

        let turned = pose == .back || pose == .preen
        let ex = turned ? hx + 2 : hx + 6, ey = hy + 4
        switch pose {
        case .blink, .sleep, .preen: c.fill(ex - (turned ? 0 : 1), ey, 3, 1, ink)
        default:
            c.fill(ex, ey - 1, 2, 3, ink)
            c.plot(ex, ey - 1, RGBA(0xFFFFFF))
        }
        // Beak: right, or left when the head is turned.
        func beak(_ x: Int, _ y: Int, _ d: Int) {
            c.fill(d > 0 ? x - 1 : x - 3, y - 1, 5, 4, ink)
            c.fill(d > 0 ? x - 1 : x - 2, y, 4, 1, pal["p"]!)
            c.fill(d > 0 ? x - 1 : x - 1, y + 1, 3, 1, pal["P"]!)
        }
        let bx = turned ? hx - 1 : hx + 11
        if pose == .sing {
            c.fill(bx - 1, ey - 2, 5, 5, ink)
            c.fill(bx - 1, ey - 1, 4, 1, pal["p"]!)
            c.plot(bx - 1, ey, RGBA(0xC2453A))
            c.fill(bx - 1, ey + 1, 3, 1, pal["P"]!)
        } else {
            beak(bx, ey + (pose == .preen ? 2 : 0), turned ? -1 : 1)
        }
        if flying {
            let up = pose == .wingsUp
            for i in 0..<9 {
                let w = 8 - i * 2 / 3
                let y = up ? 11 - i : 12 + i, x = 5 - (up ? i / 2 : -i / 3)
                c.fill(x - 1, y, w + 2, 1, ink)
                c.fill(x, y, w, 1, i < 3 ? pal["W"]! : i < 6 ? pal["b"]! : pal["w"]!)
            }
            c.fill(up ? 1 : 8, up ? 2 : 21, 4, 1, ink)
        }
        return c.image
    }

    // MARK: The swing

    /// A plank on two ropes: Pip's place in the shaft.
    static let swingWidth = 34
    static let swing: PixelImage = {
        var c = PixelCanvas(width: swingWidth, height: 8)
        let wood = VillageArt.wood
        c.fill(0, 1, swingWidth, 5, ink)
        c.fill(1, 2, swingWidth - 2, 1, wood[5])
        c.fill(1, 3, swingWidth - 2, 1, wood[4])
        c.fill(1, 4, swingWidth - 2, 1, wood[2])
        for x in [6, 15, 25] { c.fill(x, 2, 4, 1, wood[3]) }
        for x in [3, swingWidth - 5] { c.fill(x, 0, 2, 7, RGBA(0xB59A6C)); c.plot(x + 1, 6, RGBA(0x7A6240)) }
        return c.image
    }()
    static let rope: PixelImage = {
        var c = PixelCanvas(width: 2, height: 8)
        for y in 0..<8 { c.plot(0, y, RGBA(y % 4 < 2 ? 0xB59A6C : 0x8E7449)); c.plot(1, y, RGBA(y % 4 < 2 ? 0x7A6240 : 0x5E4A30)) }
        return c.image
    }()

    /// Little signs over its head: a heart, a note, a z.
    static func sign(_ rows: [String], _ color: RGBA) -> PixelImage {
        var c = PixelCanvas(width: (rows.map(\.count).max() ?? 0) + 2, height: rows.count + 2)
        c.outline(PixelImage(rows: rows, palette: ["#": color, "o": RGBA(0xFFFFFF)]), 1, 1)
        return c.image
    }
    static let heart = sign([".##.##.", "#o####.", "#######", ".#####.", "..###..", "...#..."].map { $0 }, RGBA(0xF38BA8))
    static let note = sign(["..###", "..#.#", "..#..", "..#..", "###..", "###.."], RGBA(0xF9E2AF))
    static let unsure = sign([".###.", "#...#", "...#.", "..#..", ".....", "..#.."], RGBA(0xF9E2AF))
    static let sleepy = sign(["####", "..#.", ".#..", "####"], RGBA(0xCDD6F4))

    /// Every plumage in every pose, for the snapshot tool.
    static func sheet() -> PixelImage {
        var c = PixelCanvas(width: Pose.allCases.count * 28 + 40, height: Plumage.allCases.count * 28)
        c.clear(RGBA(0x2A2D3A))
        for (j, p) in Plumage.allCases.enumerated() {
            for (i, pose) in Pose.allCases.enumerated() { c.blit(image(p, pose), i * 28 + 1, j * 28 + 1) }
        }
        let x = Pose.allCases.count * 28 + 2
        c.blit(swing, x, 20); c.blit(heart, x, 40); c.blit(note, x + 12, 40); c.blit(sleepy, x + 22, 40)
        return c.image
    }
}
