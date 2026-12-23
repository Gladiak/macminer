import Foundation
import MacMinerCore

/// The animation uses the same fixed foot anchor for every pose. Two sprite pixels
/// fit in one world pixel, including the space above the head for the pickaxe.
enum MinerArt {
    static let width = 56, height = 50
    static let origin = 26, floorY = 46
    static let sequenceDuration = 6.4
    static let sequenceFrames = 320
    /// Crew upgrades hurry the strokes, up to 24%: more would be unreadable.
    static func pace(swings: Double) -> Double { 1 + 0.12 * min(2, max(0, swings - 1)) }
    struct Station {
        let x: Int
        let rowsUp: Int
        let flip: Bool
        let loops: Int
        let offset: Double
        var frameCount: Int { Int((Double(sequenceFrames) / Double(loops)).rounded()) }
        var impactX: Int { x + (flip ? -6 : (rowsUp == 2 ? 6 : 8)) }

        // Maximum visible reach in sprite pixels, measured from the boot anchor.
        var reach: Int {
            let ground = MineArt.height(x)
            let direction = flip ? -1 : 1
            for distance in 1...14 where MineArt.height(x + direction * distance) < ground {
                return distance * 2 - (flip ? 2 : 1)
            }
            return MinerArt.width - MinerArt.origin - 1
        }
    }

    /// One shared sequence. Ilsa has two hits per loop, the second is one-handed.
    static let stations = [
        Station(x: 91, rowsUp: 0, flip: false, loops: 5, offset: 0.02),
        Station(x: 112, rowsUp: 2, flip: false, loops: 4, offset: 0.49),
        Station(x: 71, rowsUp: 2, flip: true, loops: 4, offset: 0.32),
        Station(x: 144, rowsUp: 4, flip: false, loops: 3, offset: 0.92),
    ]

    static func portrait(_ id: Int) -> PixelImage {
        var c = PixelCanvas(width: 24, height: 24)
        face(&c, id == Den.scout ? 2 : id, 13, 3, 0, 0, paint: id)
        return c.image
    }

    // MARK: Palettes
    static let ink = RGBA(0x140f17)
    static let colors: [Character: RGBA] = [
        "k": ink, "d": RGBA(0x36212a), "b": RGBA(0x663431), "l": RGBA(0xb36236), "m": RGBA(0xe28c47),
        "y": RGBA(0xffc33c), "Y": RGBA(0xffeb88), "W": RGBA(0xfffee4), "g": RGBA(0xa8591c), "G": RGBA(0xe89218),
        "s": RGBA(0xc05b3a), "S": RGBA(0xffa45b), "F": RGBA(0xffd48c), "r": RGBA(0x70241d),
        "o": RGBA(0xb93b13), "O": RGBA(0xdc631e), "A": RGBA(0xff9d29),
        "t": RGBA(0x11383b), "u": RGBA(0x376335), "U": RGBA(0x639738), "L": RGBA(0xacd74f),
        "p": RGBA(0x364058), "P": RGBA(0x697f99), "i": RGBA(0xbcd8dd), "I": RGBA(0xf1ffff),
    ]
    private static let shifts: [[Character: RGBA]] = [
        [:],
        [
            "t": RGBA(0x132344), "u": RGBA(0x214487), "U": RGBA(0x3e76c4), "L": RGBA(0x91cfff),
            "r": RGBA(0x201624), "o": RGBA(0x362638), "O": RGBA(0x89553a), "A": RGBA(0x965839),
            "s": RGBA(0x993c2e), "S": RGBA(0xe57940), "F": RGBA(0xffb76b),
        ],
        [
            "t": RGBA(0x11313c), "u": RGBA(0x09636a), "U": RGBA(0x198f87), "L": RGBA(0x8cfff3),
            "r": RGBA(0x7d3e12), "o": RGBA(0xb87519), "O": RGBA(0xf7b733), "A": RGBA(0xffeb89),
            "s": RGBA(0xb55235), "S": RGBA(0xff945d), "F": RGBA(0xffe6a3),
            "P": RGBA(0x167e9e), "i": RGBA(0x43f3fa), "I": RGBA(0xe0ffff),
        ],
        [
            "t": RGBA(0x541e2d), "u": RGBA(0x922737), "U": RGBA(0xcf4332), "L": RGBA(0xff8550),
            "r": RGBA(0x52536a), "o": RGBA(0x91a0ad), "O": RGBA(0xe2e1cf), "A": RGBA(0xfffff1),
            "P": RGBA(0xb57625), "i": RGBA(0xffd05a), "I": RGBA(0xfffbab),
        ],
        // Maggra: only without a pickaxe, in the den and around the notch.
        [
            "t": RGBA(0x3a2410), "u": RGBA(0x7c4b1c), "U": RGBA(0xb97b2d), "L": RGBA(0xecbd66),
            "r": RGBA(0x1e1210), "o": RGBA(0x3a221c), "O": RGBA(0x60392a), "A": RGBA(0x8c5a3c),
        ],
    ]
    private static let palettes = shifts.map { colors.merging($0) { _, v in v } }
    static let paints = palettes.enumerated().map { id, p in
        p.merging([
            "k": RGBA(0x20161a), "j": RGBA(0x492c21), "n": RGBA(0x79432b), "B": RGBA(0xa3673c),
            "M": RGBA(0xe59a50), "q": RGBA(0x373944), "Q": RGBA(0x555f70), "h": RGBA(0x99a6ae),
            "H": RGBA(0xe6efe5), "e": RGBA(0x311a11), "f": RGBA(0xffe6ae), "v": RGBA(0x92452a),
            "S": RGBA(id == 1 ? 0xd98051 : 0xfab473), "F": RGBA(id == 1 ? 0xf1a967 : 0xffd092),
            "a": RGBA(0xf78545), "X": RGBA(0xfef5c8), "z": RGBA(0x163326), "Z": RGBA(0x6a8f36),
            "D": RGBA(0x3c5a28), "V": RGBA(0x9fc44a), "C": RGBA(0x58eeed), "c": RGBA(0x1b8c91),
            "w": RGBA(0xfffef3), "R": RGBA(0x813424),
        ]) { _, v in v }
    }

    // MARK: Pose interpolation
    private static func interpolate(_ t: Double, _ keys: [[Double]]) -> [Double] {
        let i = keys.firstIndex { $0[0] > t } ?? (keys.count - 1)
        let a = keys[i - 1]
        let b = keys[i]
        return zip(a, b).map { $0 + ($1 - $0) * (t - a[0]) / (b[0] - a[0]) }
    }
    private struct Motion {
        let f: Double
        var tap = false
    }
    private static func phase(_ id: Int, _ time: Double) -> Motion {
        let q = time - floor(time)
        switch id {
        case 1:
            return Motion(
                f: interpolate(
                    q,
                    [
                        [0, 0], [0.12, 5], [0.38, 14], [0.54, 18], [0.62, 20], [0.695, 23], [0.75, 25], [0.83, 27.5], [1, 32],
                    ])[1])
        case 2:
            let tap = q >= 0.59
            let p = tap ? (q - 0.59) / 0.41 : q / 0.59
            return Motion(
                f: interpolate(p, [[0, 0], [0.1, 5], [0.41, 17], [0.5, 20], [0.71, 25], [0.77, 27], [1, 32]])[1], tap: tap)
        case 3:
            return Motion(
                f: interpolate(
                    q,
                    [[0, 0], [0.14, 2], [0.25, 6], [0.52, 18], [0.64, 20], [0.70, 22], [0.80, 25], [0.855, 28], [1, 32]])[1])
        default: return Motion(f: q * 32)
        }
    }
    // Frame, hip, head, near grip, angle, elbow and beard offset. Feet use a common floor.
    private static let keyframes: [[Double]] = [
        [0, 0, -5, 1, -19, 7, -7, -21, -6, -6, 0],
        [2, 0, -5, 1, -19, 7, -7, -25, -6, -6, 0],
        [5, 0, -4, 2, -18, 8, -6, -18, -6, -6, 0],
        [7, -1, -5, 1, -19, 8, -9, -40, -4, -6, 1],
        [10, -1, -6, 0, -20, 8, -14, -68, -1, -9, 1],
        [13, -2, -7, -2, -21, 2, -21, -100, -4, -12, 1],
        [16, -2, -7, -3, -21, -5, -21, -123, -8, -14, 1],
        [19, -2, -6, -3, -20, -6, -21, -136, -10, -13, 0],
        [20, -2, -6, -3, -20, -6, -21, -137, -10, -13, 0],
        [21, -1, -6, -2, -20, -5, -21, -125, -9, -14, -1],
        [22, 0, -7, -1, -21, 1, -22, -99, -6, -14, -2],
        [23, 1, -6, 1, -20, 7, -19, -61, -2, -12, -2],
        [24, 1, -5, 3, -17, 8, -11, -21, 1, -8, -2],
        [25, 1, -4, 4, -16, 8, -6, 7, 1, -6, -1],
        [26, 1, -4, 5, -15, 8, -6, 7, 1, -5, 0],
        [27, 1, -4, 5, -15, 8, -6, 7, 1, -5, 1],
        [28, 1, -4, 4, -16, 8, -6, 7, 1, -5, 1],
        [30, 0, -5, 2, -17, 8, -7, -5, -4, -6, 1],
        [32, 0, -5, 1, -19, 7, -7, -21, -6, -6, 0],
    ]
    private static func pose(_ frame: Double, _ id: Int, _ tap: Bool) -> [Double] {
        var p = interpolate(frame, keyframes)
        let wind = max(0, min(1, (frame - 5) / 10, (25 - frame) / 4))
        let hit = max(0, min(1, (frame - 22) / 3, (32 - frame) / 4))
        switch id {
        case 1:
            p[1] += 0.7 * hit - wind
            p[2] += 0.65 - hit
            p[3] -= wind
            p[4] -= 1 + wind
            p[5] += (1 - hit) * (1.2 - 2.2 * wind)
            p[6] -= 1.1 * wind
            p[7] -= 6 * wind
            p[8] -= 2 * (1 - hit)
            p[9] -= wind
        case 2:
            p[2] -= 0.6 * wind
            p[4] += 2.0 - hit
            p[3] -= hit
            p[8] += 0.9
            p[9] += 1
            let n = tap ? 1.0 : 0.0
            p[5] += wind * (4.2 + n * 5) - 0.6 * (1 - hit)
            p[6] += wind * (2.5 + n * 3.5) + 0.4 * hit
            p[7] += wind * (17 + 39 * n) + 6 * hit
            p[8] += wind * (2 + n * 3)
            p[9] += wind * (1 + n * 2)
            p[4] += n * wind
            p[3] += n * wind * 2
        case 3:
            p[2] -= 0.75
            p[3] += 1.25 * (1 - hit)
            p[4] -= 1.6 * (1 - hit)
            p[5] += wind * 3.5
            p[6] -= wind
            p[7] += wind * 12
            p[8] += 1.5 * wind
            p[9] -= 1.1 * (1 - hit)
        default: break
        }
        return p
    }

    // MARK: Character art
    static func face(_ c: inout PixelCanvas, _ id: Int, _ x: Int, _ top: Int, _ f: Double, _ sway: Int, paint: Int? = nil, blink: Bool = false) {
        let p = paints[paint ?? id]
        let down = f >= 24.6 && f < 29
        let y = top
        func art(_ dx: Int, _ dy: Int, _ rows: [String]) { c.art(x + dx, y + dy, rows, p) }
        if id == 2 {
            let bounce = roundInt(2 * sin((f - 8) * Double.pi / 16))
            art(
                -13 + bounce, 3,
                ["...kkkkkk..", "..kAAOOOOk.", ".kAOooorOk.", "kAOorkkkok.", "kOok....kk.", "kok........", "kk........."])
            art(-9, 2, [".kkk.", "kLCUk", "kUcuk", ".kkk."])
        }
        if id == 3 {
            art(
                -5 + sway, min(11, floorY - y - 9),
                [
                    ".kroOAOAOOk.", "kroOAAoOAAOk", "koOOAoOOAoOk", ".koOOoOOoOk.", ".krOOroOoOk.", "..koOkroOk..",
                    "..kok.kOOk..", "...k..kok...", ".......k....",
                ])
        }
        if id == 0 || id == 1 {
            art(
                -4 + sway, id == 1 ? 12 : 10,
                id == 1
                    ? ["koOAOOroOAOOk", "koOOorroOOook", "kroOoroOorrok", ".krorororork.", "..kkkkrkkkk.."]
                    : [".koOOOOOOok", "..koAOoOOk.", "..kroOOook.", "...kgYygk..", "....kOOk...", "....kok....", ".....k....."])
        }
        art(
            -7, 4,
            [
                "..kroooooooork..",
                ".kroOOOSSSSSSsk.",
                ".koOOSSFFFFFFSk.",
                "koOoSSvveFFSeFk.",
                "krOSFSFweFFSwFk.",
                "kroSvSFkeFFSkFk.",
                ".krSSsSFFSFSSSk.",
                "..koOOSSFSSSSk..",
                "...krrooosssk...",
            ])
        if blink { art(-7, 7, ["koOoSSFFFFFSFFk.", "krOSFSFFFFFSFFk.", "kroSvSFkkFFSkFk."]) }
        if id == 0 {
            art(
                -7, 0,
                [
                    "....kkkkkkkk....",
                    "...kgyYYyyyGkk..",
                    "..kGyYYyGygWXYk.",
                    ".kgGyyyyGykwwYk.",
                    ".kggGyyGggkYYgk.",
                    "kgyyyYyyyyyGGGgk",
                    "kgggGGgggggggkkk",
                ])
            art(-5, 11, [".roOAOoSSSOOk", "..oOOroooorok", "..krOOrroOOk.", "...kroOOook.."])
        } else if id == 1 {
            art(
                -9, 0,
                [
                    ".....kkkkkkkkk....",
                    "...kkQhhHHHhQQkk..",
                    "..kQhHhQhhQhhQQQk.",
                    ".kQhHhQQQhQQQhQqk.",
                    ".kqQhQQQqhQqqQqqk.",
                    "kqQqhqqqqhqqqqQQqk",
                    "kQhyhQhyhQhyhQhyhk",
                    ".kkqqqqqqqqqqqqkk.",
                ])
            art(-12, -1, ["kk....", "kXk...", "kXHkk.", "kYHHhk", ".kYhQk", "..kqk."])
            art(6, -1, ["...kk", "..kXk", ".kXXk", "kHhYk", "kQhk.", ".kk.."])
            art(-5, 11, ["roOAAOoSSSOAOk.", "koOOookkkroOk..", "kroooroooorrk..", "..kkroooook...."])
        } else if id == 2 {
            art(
                -7, 0,
                [
                    "....kkkkkkk....",
                    "..kkBnBBMBBkk..",
                    ".knBBMMMBBBBnk.",
                    "knBBBnnngyygnk.",
                    "kjnnnjjgyLCygk.",
                    "kyGyyyygyCcygyk",
                    "koOOAroggggggkk",
                    "kOOor..........",
                ])
            art(-5, 11, [".roOOSFFFFFSk", "..koAOSvvSSk.", "..kroOOooOk..", "...kkroOOk..."])
            art(-1 + sway, 13, ["koAOOk", "kOoOk.", ".kyyk.", ".kOAk.", "..kk.."])
        } else {
            art(
                -8, 0,
                [
                    ".....kkkkkkkk...",
                    "...kkGyyyyGGgk..",
                    "..kgGyyYYyyyGgk.",
                    ".kgGGyyYYyGGGgk.",
                    ".kggGGyyyGGgggk.",
                    ".kbnynbnbnybnkk.",
                    "kgyyyYYYyyyyGGgk",
                    "kkgggggggggggkkk",
                ])
            art(-5, 11, [".oOAAAOSSSOAOk.", ".koOOOorrroOk..", "..kroOOAAOoOk..", "...kroOOooOk..."])
        }
        if down {
            art(0, 8, ["FFFFFSF", "eeFFSeF", "SFSSFSS"])
        }
    }
    static func frame(id: Int, phase progress: Double, tier: PickaxeTier, look: PickaxeLook = .plain) -> PixelImage {
        let m = phase(id, progress)
        let f = m.f
        let p = pose(f, id, m.tap)
        let pal = paints[id]
        let big = id == 1
        let small = id == 2
        let side = big || small
        var c = PixelCanvas(width: width, height: height)
        let X = origin
        let Y = floorY
        let hx = X + roundInt(p[1] * 1.15)
        let hy = Y + roundInt(p[2] * 1.13)
        let back = max(0.0, min(1.0, (f - 10) / 4, (24 - f) / 2.5))
        let x = X + roundInt(p[3] * (side ? 0.84 : 1.04) + back * (side ? 3 : 1.3)) - (side ? 2 : 1)
        let y = Y + roundInt(p[4] * 1.23)
        let sx = (hx + x) / 2 - (big ? 5 : 4)
        let sy = hy - 5
        let ex = X + roundInt(p[8] * 1.09 - back * (small ? 2.8 : 1.2))
        let ey = Y + roundInt(p[9] * 1.13)
        let ready = max(0, min(1, (9 - f) / 2)) + max(0, min(1, (f - 29) / 3))
        let a = (p[7] - (side ? ready * 15 : 0)) * Double.pi / 180
        let factor = side ? 0.98 : 1.2
        let ux = min(p[5] * factor, side ? 8 : 10) - back * (small && !m.tap ? 3.8 : 0)
        let uy = p[6] * 1.2 - back * (small ? 2.2 : 0)
        let dx = cos(a)
        let dy = sin(a)
        func point(_ u: Double, _ v: Double = 0) -> (Int, Int) {
            (X + roundInt(ux + u * dx - v * dy), Y + roundInt(uy + u * dy + v * dx))
        }
        let (gx, gy) = point(0)
        let (ax, ay) = point(-3.2)
        let w = m.tap ? 0 : max(0, min(1, (f - 4) / 6, (31.5 - f) / 3.5))
        let nx = roundInt(Double(hx - (big ? 7 : 6)) * (1 - w) + Double(ax) * w)
        let ny = roundInt(Double(hy) * (1 - w) + Double(ay) * w)
        for s in [-1, 1] {
            let foot = X + s * 4
            c.line(hx + s * 3, hy, foot, Y - 3, ink, 6)
            c.line(hx + s * 3, hy, foot, Y - 3, pal["Q"]!, 4)
            if s < 0 && f > 24 && f < 29 {
                c.art(foot - 3, Y - 6, [".kkk...", "knnnk..", "kBggnk.", ".kBnBBk", "..knnnk", "...kkkk"], pal)
            } else {
                c.art(foot - 3, Y - 6, [".kkkkk.", "kBBnnnk", "kjgygnk", "knnnBMk", "kjnBBnk", "kkkkkkk"], pal)
            }
        }
        c.line(hx + 3, sy, gx, gy, ink, 5)
        c.line(hx + 3, sy, gx, gy, pal["u"]!, 3)
        let waist = min(Y - 6, hy)
        if big {
            c.fill(hx - 9, waist - 8, 17, 10, ink)
            c.fill(hx - 8, waist - 7, 15, 8, pal["U"]!)
        }
        c.art(
            hx - 7, waist - 9,
            [
                "..kkkkkkkkkkk..", ".kuLLUUUuUUuuk.", "kuULUUnBUUUUuuk", "kUUUunBUUUUuUuk", "kUuunBUuUUuuuuk", "kuunBUuuuuttutk",
                "ktututttuuuuttk", "kjnjjggyYggbbjk", "kbnMbgyjjygbnjk", "kjnbjgYYYYgbnjk", "ktuUuuggggUutuk", ".kkkkkkkkkkkkk.",
            ], pal)
        var tool = PixelCanvas(width: c.width, height: c.height)
        // Preserve the crew's individual trim while the blade changes with the upgrade.
        let material = Pal.pickaxe(tier)
        let steel = tier == .iron
        let edgeColor = steel ? pal["I"]! : material.mixed(with: RGBA(0xfff9d6), 0.60)
        let blade = steel ? pal["i"]! : material
        let shadow = steel ? pal["P"]! : material.scaled(0.55)
        let shaft = (side ? 8.7 : 11.0) + back * (big ? 2 : 0)
        let start = point(-5)
        let end = point(shaft)
        tool.line(start.0, start.1, end.0, end.1, pal["n"]!, 2)
        tool.line(start.0, start.1, end.0, end.1, pal["M"]!)
        let radius = small ? 5.3 : 6.25
        for j in -25...25 {
            let v = radius * Double(j) / 25
            let u = shaft - 0.09 * v * v
            let q = point(u, v)
            // The look of a rank paints over the metal.
            let paint = look == .plain ? nil : Pal.head(look, at: Double(j + 25) / 50, lit: false)
            let shadow = paint?.scaled(0.55) ?? shadow, blade = paint ?? blade
            let edgeColor = look == .plain ? edgeColor : Pal.head(look, at: Double(j + 25) / 50, lit: true)
            if abs(j) < 19 || (big && j < 0) {
                let b = point(u - 1.6, v)
                tool.line(q.0, q.1, b.0, b.1, shadow)
            }
            let edge = point(u + 0.8, v)
            tool.line(q.0, q.1, edge.0, edge.1, blade)
            tool.plot(edge.0, edge.1, edgeColor)
        }
        let r = point(shaft - 1)
        tool.fill(r.0 - 1, r.1 - 1, 3, 3, pal["g"]!)
        tool.fill(r.0, r.1 - 1, 2, 2, pal["y"]!)
        func hold(_ c: inout PixelCanvas) {
            c.outline(tool.image)
            c.art(gx - 2, gy - 2, [".kkk.", "kFFSk", "kSSsk", ".kbk."], pal)
        }
        hold(&c)
        face(&c, id, x, y, f, roundInt(p[10]))
        if f > 10 && f < 24 { hold(&c) }
        let arm = big ? 5 : 3
        for s in [arm + 2, arm] {
            c.line(sx, sy, ex, ey, s == arm ? pal["U"]! : ink, s)
            c.line(ex, ey, nx, ny, s == arm ? pal["n"]! : ink, s)
        }
        c.line(ex, ey - 1, nx, ny - 1, pal["B"]!, 2)
        c.line(sx, sy, ex, ey, pal["U"]!, arm)
        c.line(sx, sy - 1, ex, ey - 1, pal["L"]!)
        if big {
            c.art(
                sx - 4, sy - 3, ["..kkkkk..", ".kHhhhQk.", "kHhQQQQqk", "khQQQQqqk", "kQyqqqyqk", "kqqqqqqqk", ".kkkkkkk."], pal)
        } else {
            c.art(sx - 3, sy - 2, [".kkkk..", "kLLUUu.", "kUUUuu.", "kuuut..", ".t....."], pal)
        }
        c.art(nx - 2, ny - 2, [".kkk.", "kFFSk", "kSSsk", "kygnk", "kjnk."], pal)
        // Leave the ledge walls clear as chips fly out from the contact point.
        let room = stations[id].reach

        if 22.5 <= f && f < 25 {
            for j in 0...12 {
                let t = f - Double(j) * 0.074
                let h = pose(t, id, m.tap)
                let b = h[7] * Double.pi / 180
                let xx = X + roundInt(h[5] * factor + (shaft + 1) * cos(b))
                let yy = Y + roundInt(h[6] * 1.2 + (shaft + 1) * sin(b))
                if xx <= X + room { c.plot(xx, yy, pal[j < 4 ? "W" : "y"]!) }
            }
        }
        let dt = (f + 7).truncatingRemainder(dividingBy: 32)
        if dt < 6 {
            let tx = X + (side ? 12 : 16)
            if dt < 1.5 {
                c.sparkle(tx, Y - 2, pal["Y"]!, 4)
                c.line(tx - 3, Y - 5, tx + 1, Y - 1, pal["Y"]!)
                c.line(tx + 3, Y - 5, tx, Y - 2, pal["W"]!)
                c.fill(tx - 1, Y - 3, 3, 3, pal["W"]!)
            }
            for (j, v) in [(-0.9, 1.3), (0.85, 2.25), (-0.4, 1.8), (1.6, 1.4)].enumerated() {
                let u = dt + 0.2
                let yy = Y - 1 + roundInt(-v.1 * u * 2 + 0.64 * u * u)
                let xx = tx + roundInt(v.0 * u * 2)
                if yy < Y && xx < X + room { c.fill(xx, yy, 2, 1, pal[j == 0 ? "i" : (dt < 2 ? "W" : "y")]!) }
            }
        }
        return c.image
    }

}
