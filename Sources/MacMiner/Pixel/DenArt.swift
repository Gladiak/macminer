import Foundation
import MacMinerCore

/// The crew's den: a room in the rock with a fire, a bunk and a shelf. One picture for what stays still, small sprites
/// for the rest.
enum DenArt {
    /// In art pixels; on the screen they are twice as large.
    static let width = 192, height = 86
    static let floor = 74
    /// Feet, or the middle of the thing.
    static let leftSeat = 80, rightSeat = 129, standing = 155, fireX = 105, doorX = 17, bunkX = 51
    static let pip = (x: 42, y: 33), pack = (x: 56, y: 82), mole = (x: 9, y: 82)
    /// Bottom left corner of the sheet of the day, on the post by the bunk.
    static let note = (x: 29, y: 56)
    static let sky = (x: 74, y: 17, r: 9)
    static let table = (x: 162, y: 57, w: 27)
    /// Bottom left corner of each lantern.
    static func lantern(_ s: WorkShift) -> (x: Int, y: Int) { s == .short ? (165, table.y) : (177, table.y) }
    /// Eight finds on two boards.
    static let places = 8
    static func place(_ i: Int) -> (x: Int, y: Int) { (138 + (i % 4) * 13, i < 4 ? 8 : 24) }
    static let shelf = (x: 135, w: 54)

    private static let wood = VillageArt.wood, stone = VillageArt.stone

    @MainActor static func room(_ biome: Biome, hour: Double, finds: [Find], keeps: Keeps = Keeps()) -> PixelImage {
        var c = PixelCanvas(width: width, height: height)
        let p = Tiles.style(for: biome).palette, tint = Ambience.tint(hour)
        VillageArt.bricks(&c, 0, 0, width, floor, [p[0].scaled(0.6), p[0], p[1], p[1].mixed(with: p[2], 0.5), p[2], p[3]], base: 2, bw: 15, bh: 9)
        VillageArt.planks(&c, 0, floor, width, height - floor, base: 2, vertical: false, pw: 4)
        c.fill(0, floor, width, 1, wood[1])
        sky(&c, hour)
        door(&c, p)
        // Beams, and two props that hold them.
        for x in [33, 126] { post(&c, x, 4) }
        beam(&c, 0, 2, width)
        bunk(&c)
        if keeps.things.contains(.rug) { KeepArt.rug(&c) }
        seat(&c, leftSeat - 9)
        seat(&c, rightSeat - 8)
        hearth(&c)
        boards(&c, finds)
        table(&c)
        KeepArt.draw(&c, keeps.things, rebirths: keeps.rebirths, trophy: keeps.trophy)
        KeepArt.draw(&c, keeps.feasts)
        // The fire lights the room: warm and near, dark in the corners. The hour colors it a little.
        for y in 0..<height {
            for x in 0..<width {
                let dx = Double(x - fireX), dy = Double(y - 60) * 1.25, d = sqrt(dx * dx + dy * dy)
                let near = max(0, 1 - d / 105), light = 0.52 + 0.68 * near
                let v = c.pixels[y * width + x]
                guard v.a > 0 else { continue }
                let warm = v.mixed(with: RGBA(r: 255, g: 158, b: 74, a: 255), 0.16 * near * near)
                func ch(_ a: UInt8, _ t: UInt8) -> UInt8 { UInt8(clamping: Int(Double(a) * light * (0.55 + 0.45 * Double(t) / 255))) }
                c.pixels[y * width + x] = isSky(x, y) ? v : RGBA(r: ch(warm.r, tint.r), g: ch(warm.g, tint.g), b: ch(warm.b, tint.b), a: 255)
            }
        }
        KeepArt.lights(&c, keeps.feasts, gems: keeps.gems)
        return c.image
    }

    /// What the game and the season add to the room.
    struct Keeps: Equatable {
        var things: [Keepsake] = [], rebirths = 0, trophy: Guardian?, feasts: [Feast] = [], gems: [GemType] = []
    }

    private static func isSky(_ x: Int, _ y: Int) -> Bool { let dx = x - sky.x, dy = y - sky.y; return dx * dx + dy * dy < (sky.r - 2) * (sky.r - 2) }

    /// A hole all the way up: the hour of the player's day.
    @MainActor private static func sky(_ c: inout PixelCanvas, _ hour: Double) {
        let night = Ambience.night(hour), dusk = max(0, 1 - abs(hour - 19.5) / 2), dawn = max(0, 1 - abs(hour - 6.8) / 1.5)
        c.oval(sky.x, sky.y, sky.r, sky.r, stone[1])
        for a in 0..<12 {
            let t = Double(a) * .pi / 6
            c.fill(sky.x + roundInt(Double(sky.r - 1) * cos(t)) - 1, sky.y + roundInt(Double(sky.r - 1) * sin(t)) - 1, 3, 3, stone[a % 3 == 0 ? 4 : 3])
        }
        for y in -sky.r...sky.r {
            for x in -sky.r...sky.r where isSky(sky.x + x, sky.y + y) {
                let h = Double(y + sky.r) / Double(sky.r * 2)
                let day = RGBA(0x5FB4EA).mixed(with: RGBA(0xBFE6F7), h), warm = RGBA(0xE77F5A).mixed(with: RGBA(0xFFD79A), h), dark = RGBA(0x121B3C).mixed(with: RGBA(0x24345F), h)
                c.plot(sky.x + x, sky.y + y, day.mixed(with: warm, min(1, max(dusk, dawn) * 1.5)).mixed(with: dark, night))
            }
        }
        if night > 0.5 {
            c.oval(sky.x + 1, sky.y - 1, 3, 3, RGBA(0xF4EFD0)); c.oval(sky.x + 3, sky.y - 2, 2, 2, RGBA(0x18224A))
            for (x, y) in [(-4, -4), (-3, 4), (5, 3), (-5, 1)] { c.plot(sky.x + x, sky.y + y, RGBA(0xFFFFFF)) }
        } else {
            for (x, y, w) in [(-5, 1, 5), (-4, 0, 3), (0, 4, 5), (1, 3, 3)] { c.fill(sky.x + x, sky.y + y, w, 1, RGBA(0xFFFFFF).alpha(0.85)) }
        }
    }

    private static func beam(_ c: inout PixelCanvas, _ x: Int, _ y: Int, _ w: Int) {
        VillageArt.surface(&c, x, y, w, 5, wood, 3, key: 3)
        c.fill(x, y + 5, w, 1, wood[0])
        for i in stride(from: 18, to: w, by: 47) { c.fill(x + i, y + 1, 1, 3, stone[4]) }
    }
    private static func post(_ c: inout PixelCanvas, _ x: Int, _ y: Int) {
        c.fill(x - 1, y, 6, floor - y, wood[0])
        VillageArt.surface(&c, x, y, 4, floor - y, wood, 3, key: 5)
        c.fill(x - 2, floor - 3, 8, 3, stone[2])
    }

    /// The way to the mine: a mouth in the rock, rails and a far lamp.
    private static func door(_ c: inout PixelCanvas, _ p: [RGBA]) {
        c.oval(doorX, 44, 13, 16, stone[2]); c.fill(doorX - 13, 44, 27, floor - 44, stone[2])
        for (i, y) in stride(from: 40, to: floor, by: 8).enumerated() { for x in [doorX - 13, doorX + 10] { c.fill(x, y, 4, 7, stone[i % 2 == 0 ? 3 : 4]) } }
        c.oval(doorX, 44, 10, 13, RGBA(0x07060C)); c.fill(doorX - 10, 44, 21, floor - 44, RGBA(0x07060C))
        c.line(doorX - 8, floor + 8, doorX - 1, 56, stone[4]); c.line(doorX + 9, floor + 8, doorX + 2, 56, stone[4])
        for (y, w) in [(58, 5), (62, 8), (67, 11), (73, 15), (80, 19)] { c.fill(doorX - w / 2, y, w, y > 66 ? 2 : 1, wood[3]) }
        c.glow(doorX + 1, 50, 9, VillageArt.warm[3], 0.5)
        c.fill(doorX, 49, 2, 2, VillageArt.warm[5])
    }

    private static func bunk(_ c: inout PixelCanvas) {
        for x in [37, 66] { VillageArt.surface(&c, x, 33, 3, floor - 33, wood, 4, key: x) }
        for (y, blanket) in [(43, VillageArt.blueTile), (67, VillageArt.redTile)] {
            c.fill(39, y - 4, 28, 4, blanket[3]); c.fill(39, y - 4, 28, 1, blanket[5])
            for x in stride(from: 42, to: 66, by: 6) { c.fill(x, y - 3, 2, 3, blanket[2]) }
            c.fill(39, y - 6, 8, 4, VillageArt.canvas[5]); c.fill(39, y - 3, 8, 1, VillageArt.canvas[3])
            VillageArt.surface(&c, 37, y, 32, 3, wood, 4, key: y)
        }
        VillageArt.surface(&c, 37, 33, 32, 3, wood, 4, key: 1)
        for y in stride(from: 48, to: floor, by: 6) { c.fill(69, y, 5, 1, wood[4]) }
        c.fill(73, 44, 1, floor - 44, wood[4])
    }

    /// The blanket over whoever sleeps in the lower bunk: only the head shows.
    static let cover: PixelImage = {
        var c = PixelCanvas(width: 20, height: 10)
        c.oval(9, 8, 9, 7, VillageArt.redTile[3])
        for x in [4, 9, 14] { c.line(x, 2 + abs(x - 9) / 3, x, 9, VillageArt.redTile[2]) }
        c.fill(5, 1, 9, 1, VillageArt.redTile[5])
        return c.image
    }()

    /// Someone in the lower bunk.
    static let bed = (x: 37, y: 45, w: 32, h: 24)
    static func sleeper(_ who: Int) -> PixelImage {
        var c = PixelCanvas(width: bed.w, height: bed.h)
        MinerArt.face(&c, who == Den.scout ? 2 : who, 12, 3, 0, 0, paint: who, blink: true)
        c.blit(cover, 12, 13)
        return c.image
    }

    private static func seat(_ c: inout PixelCanvas, _ x: Int) {
        VillageArt.surface(&c, x, floor - 2, 17, 7, wood, 3, key: x)
        c.oval(x + 16, floor + 1, 2, 3, wood[5]); c.oval(x + 16, floor + 1, 1, 1, wood[3])
    }

    private static func hearth(_ c: inout PixelCanvas) {
        c.fill(fireX, 7, 1, 34, stone[3])                                                                  // chain and kettle
        c.oval(fireX, 46, 7, 6, stone[0]); c.oval(fireX, 46, 6, 5, stone[1]); c.oval(fireX - 1, 45, 4, 3, stone[2]); c.fill(fireX - 7, 41, 15, 2, stone[3]); c.line(fireX + 6, 45, fireX + 9, 42, stone[3], 2)
        for x in stride(from: fireX - 12, through: fireX + 12, by: 6) { c.oval(x, floor + 5, 3, 2, stone[3]); c.fill(x - 1, floor + 3, 3, 1, stone[5]) }
        c.line(fireX - 8, floor + 3, fireX + 8, floor - 1, wood[2], 3); c.line(fireX + 8, floor + 3, fireX - 8, floor - 1, wood[3], 3)
    }

    @MainActor private static func boards(_ c: inout PixelCanvas, _ finds: [Find]) {
        for y in [20, 36] {
            for x in [shelf.x + 4, shelf.x + shelf.w - 6] { c.fill(x, y + 2, 2, 4, stone[3]) }
            VillageArt.surface(&c, shelf.x, y, shelf.w, 3, wood, 4, key: y)
            c.fill(shelf.x, y + 3, shelf.w, 1, wood[0])
        }
        for (i, f) in finds.prefix(places).enumerated() { let p = place(i); if let icon = FindArt.icons[f] { c.blit(icon, p.x, p.y) } }
        if finds.isEmpty {                                                                                  // a web and its owner
            for (x, y) in [(0, 9), (5, 8), (9, 5), (10, 0)] { c.line(shelf.x + 1, 23, shelf.x + 1 + x, 23 + y, RGBA(0xB9C2CF).alpha(0.5)) }
            c.line(shelf.x + 1, 28, shelf.x + 6, 23, RGBA(0xB9C2CF).alpha(0.5)); c.line(shelf.x + 9, 24, shelf.x + 9, 30, RGBA(0xB9C2CF).alpha(0.5)); c.fill(shelf.x + 8, 30, 3, 2, stone[1])
        }
    }

    private static func table(_ c: inout PixelCanvas) {
        for x in [table.x + 2, table.x + table.w - 5] { VillageArt.surface(&c, x, table.y + 3, 3, floor + 4 - table.y - 3, wood, 3, key: x) }
        VillageArt.surface(&c, table.x, table.y, table.w, 3, wood, 5, key: 9)
        c.fill(table.x, table.y + 3, table.w, 1, wood[1])
    }

    // MARK: What moves

    static let flames = 6
    /// Base in the middle of the bottom edge. Poked, it jumps.
    static func fire(_ i: Int, high: Bool = false) -> PixelImage {
        var c = PixelCanvas(width: 26, height: 30)
        let f = VillageArt.fire, t = Double(i) * 2 * .pi / Double(flames)
        for (x, h, phase) in [(8, 7.0, 0.0), (17, 8.0, 2.1), (13, 13.0, 4.0), (11, 9.0, 1.2), (15, 10.0, 5.1)] {
            let top = (h + 2.4 * sin(t + phase)) * (high ? 1.6 : 1), lean = 1.6 * sin(t + phase * 1.7)
            for (k, w, share) in [(1, 3, 1.0), (2, 3, 0.78), (3, 2, 0.52), (4, 1, 0.28)] {
                for y in 0..<max(1, roundInt(top * share)) {
                    let up = Double(y) / max(1, top * share), half = Double(w) * (1 - up * up)
                    let mid = x + roundInt(lean * up)
                    c.fill(mid - roundInt(half / 2), 29 - y, max(1, roundInt(half)), 1, f[k])
                }
            }
        }
        for j in 0..<(high ? 6 : 2) { c.plot(6 + (j * 5 + i * 3) % 15, 28 - (i * 4 + j * 9) % (high ? 27 : 20), f[3]) }
        return c.image
    }
}
