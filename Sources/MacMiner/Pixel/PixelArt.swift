import AppKit
import CoreGraphics
import MacMinerCore

// MARK: - Colori e immagini in pixel

/// Pixel RGBA non premoltiplicato (8 bit per canale).
struct RGBA: Equatable, Sendable {
    var r: UInt8, g: UInt8, b: UInt8, a: UInt8

    static let clear = RGBA(r: 0, g: 0, b: 0, a: 0)

    init(r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    init(_ hex: UInt32, alpha: UInt8 = 255) {
        r = UInt8((hex >> 16) & 0xFF); g = UInt8((hex >> 8) & 0xFF); b = UInt8(hex & 0xFF); a = alpha
    }

    func alpha(_ v: Double) -> RGBA { RGBA(r: r, g: g, b: b, a: UInt8(clamping: Int(Double(a) * v))) }

    func scaled(_ f: Double) -> RGBA {
        func c(_ x: UInt8) -> UInt8 { UInt8(clamping: Int((Double(x) * f).rounded())) }
        return RGBA(r: c(r), g: c(g), b: c(b), a: a)
    }

    func mixed(with o: RGBA, _ t: Double) -> RGBA {
        func m(_ x: UInt8, _ y: UInt8) -> UInt8 { UInt8(clamping: Int((Double(x) * (1 - t) + Double(y) * t).rounded())) }
        return RGBA(r: m(r, o.r), g: m(g, o.g), b: m(b, o.b), a: m(a, o.a))
    }

    /// Rotazione della tinta (per i biomi dei cicli profondi).
    func hueRotated(_ degrees: Double) -> RGBA {
        guard degrees != 0 else { return self }
        let ns = NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
        var h: CGFloat = 0, s: CGFloat = 0, v: CGFloat = 0, al: CGFloat = 0
        ns.getHue(&h, saturation: &s, brightness: &v, alpha: &al)
        let nh = (h + CGFloat(degrees / 360)).truncatingRemainder(dividingBy: 1)
        let out = NSColor(hue: nh < 0 ? nh + 1 : nh, saturation: s, brightness: v, alpha: 1).usingColorSpace(.sRGB)!
        return RGBA(r: UInt8(out.redComponent * 255), g: UInt8(out.greenComponent * 255), b: UInt8(out.blueComponent * 255), a: a)
    }

    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
}

/// Immagine in pixel (sprite, tile, testo). Riga 0 in alto.
struct PixelImage: Sendable {
    let width: Int
    let height: Int
    var pixels: [RGBA]

    init(width: Int, height: Int, fill: RGBA = .clear) {
        self.width = width
        self.height = height
        pixels = Array(repeating: fill, count: width * height)
    }

    /// Da righe di caratteri; `.` è trasparente.
    init(rows: [String], palette: [Character: RGBA]) {
        width = rows.map(\.count).max() ?? 0
        height = rows.count
        pixels = Array(repeating: .clear, count: width * height)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                pixels[y * width + x] = palette[ch] ?? RGBA(0xFF00FF)
            }
        }
    }

    subscript(x: Int, y: Int) -> RGBA {
        get { pixels[y * width + x] }
        set { pixels[y * width + x] = newValue }
    }

    func cgImage(scale: Int = 1) -> CGImage {
        let w = width * scale, h = height * scale
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let p = pixels[(y / scale) * width + (x / scale)]
                let i = (y * w + x) * 4
                let a = Double(p.a) / 255
                bytes[i] = UInt8(Double(p.r) * a); bytes[i + 1] = UInt8(Double(p.g) * a)
                bytes[i + 2] = UInt8(Double(p.b) * a); bytes[i + 3] = p.a
            }
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }

    /// NSImage nitida: `scale` pixel del dispositivo per pixel dell'immagine (su Retina, punti = pixel/2).
    func nsImage(pointScale: Int = 1, template: Bool = false) -> NSImage {
        let cg = cgImage(scale: pointScale * 2)
        let img = NSImage(cgImage: cg, size: NSSize(width: width * pointScale, height: height * pointScale))
        img.isTemplate = template
        return img
    }
}

/// Tela su cui si disegna la scena, un pixel alla volta.
struct PixelCanvas: Sendable {
    let width: Int
    let height: Int
    var pixels: [RGBA]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        pixels = Array(repeating: .clear, count: width * height)
    }

    mutating func clear(_ c: RGBA = .clear) {
        for i in pixels.indices { pixels[i] = c }
    }

    /// Disegna un pixel con fusione alfa ("over").
    @inline(__always)
    mutating func plot(_ x: Int, _ y: Int, _ c: RGBA) {
        guard x >= 0, y >= 0, x < width, y < height, c.a > 0 else { return }
        let i = y * width + x
        if c.a == 255 {
            pixels[i] = c
            return
        }
        let d = pixels[i]
        let sa = Double(c.a) / 255, da = Double(d.a) / 255
        let oa = sa + da * (1 - sa)
        guard oa > 0 else { return }
        func ch(_ s: UInt8, _ dd: UInt8) -> UInt8 {
            UInt8(clamping: Int(((Double(s) * sa + Double(dd) * da * (1 - sa)) / oa).rounded()))
        }
        pixels[i] = RGBA(r: ch(c.r, d.r), g: ch(c.g, d.g), b: ch(c.b, d.b), a: UInt8(clamping: Int(oa * 255)))
    }

    mutating func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: RGBA) {
        let x0 = max(0, x), x1 = min(width, x + w), y0 = max(0, y), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            for xx in x0..<x1 { plot(xx, yy, c) }
        }
    }

    mutating func blit(_ img: PixelImage, _ x: Int, _ y: Int, flip: Bool = false, alpha: Double = 1,
                       sx: Int = 0, sy: Int = 0, sw: Int? = nil, sh: Int? = nil) {
        let w = sw ?? img.width, h = sh ?? img.height
        for j in 0..<h {
            let ty = y + j
            if ty < 0 || ty >= height { continue }
            for i in 0..<w {
                let tx = x + (flip ? w - 1 - i : i)
                if tx < 0 || tx >= width { continue }
                var p = img.pixels[(sy + j) * img.width + sx + i]
                if p.a == 0 { continue }
                if alpha < 1 { p = p.alpha(alpha) }
                plot(tx, ty, p)
            }
        }
    }

    /// Copia i pixel in una texture (premoltiplicati, riga 0 in basso come vuole SpriteKit).
    func writeTexture(into buffer: UnsafeMutableRawPointer, length: Int) {
        let out = buffer.bindMemory(to: UInt8.self, capacity: length)
        for y in 0..<height {
            let srcRow = (height - 1 - y) * width
            for x in 0..<width {
                let p = pixels[srcRow + x]
                let i = (y * width + x) * 4
                guard i + 3 < length else { return }
                let a = UInt16(p.a)
                out[i] = UInt8((UInt16(p.r) * a) / 255)
                out[i + 1] = UInt8((UInt16(p.g) * a) / 255)
                out[i + 2] = UInt8((UInt16(p.b) * a) / 255)
                out[i + 3] = p.a
            }
        }
    }

    var image: PixelImage {
        var img = PixelImage(width: width, height: height)
        img.pixels = pixels
        return img
    }
}

// MARK: - Palette e sprite

enum Pal {
    static let outline = RGBA(0x1A1420)

    static let base: [Character: RGBA] = [
        "k": RGBA(0x1A1420), "Y": RGBA(0xF7C843), "y": RGBA(0xC48A1C), "L": RGBA(0xFFF6C2), "T": RGBA(0xFFD36B),
        "S": RGBA(0xF2B48A), "s": RGBA(0xC97F5A), "E": RGBA(0x2A1A14), "W": RGBA(0x6B4A2B), "K": RGBA(0x4A2F22),
        "G": RGBA(0xB9C2CF), "g": RGBA(0x6D7787), "H": RGBA(0x9A6233), "h": RGBA(0x5E3A1D), "N": RGBA(0xEFE3C2),
        "A": RGBA(0xD9772B), "a": RGBA(0x9C4A1C), "U": RGBA(0x4F7A3A), "u": RGBA(0x2F4D24),
        "C": RGBA(0x5EE0FF), "c": RGBA(0x2A8FC0), "w": RGBA(0xFFFFFF), "r": RGBA(0xE23B3B), "R": RGBA(0xC8443A),
        "M": RGBA(0x8B5A2B), "m": RGBA(0x5A3A1C), "P": RGBA(0x7A7F8C), "p": RGBA(0x4B4F5A), "t": RGBA(0xE07A1F),
        "V": RGBA(0x9B6BFF), "O": RGBA(0xFF7B2E),
    ]

    /// Colori di ogni nano (barba, tunica, elmo), nello stesso ordine di `Dwarf.crew`.
    static let dwarves: [[Character: RGBA]] = [
        ["A": RGBA(0xD9772B), "a": RGBA(0x9C4A1C), "U": RGBA(0x4F7A3A), "u": RGBA(0x2F4D24)],
        ["A": RGBA(0x3A2A24), "a": RGBA(0x1E1512), "U": RGBA(0x3D5FA8), "u": RGBA(0x26407A), "G": RGBA(0x8F96A3)],
        ["A": RGBA(0xF0C24A), "a": RGBA(0xB0821A), "U": RGBA(0x6A3D8A), "u": RGBA(0x43245A)],
        ["A": RGBA(0xE8E4DC), "a": RGBA(0xA8A294), "U": RGBA(0x8A3B3B), "u": RGBA(0x5A2222), "G": RGBA(0xC9A24A), "g": RGBA(0x8A6A2A)],
    ]

    static func palette(dwarf i: Int) -> [Character: RGBA] {
        base.merging(dwarves[i % dwarves.count]) { _, new in new }
    }

    static func gem(_ g: GemType) -> (main: RGBA, dark: RGBA) {
        switch g {
        case .quartz: (RGBA(0xEFEAFF), RGBA(0xA59CC9))
        case .ruby: (RGBA(0xFF4D6D), RGBA(0xA3213B))
        case .sapphire: (RGBA(0x4D8BFF), RGBA(0x22489E))
        case .emerald: (RGBA(0x3DDC84), RGBA(0x1D7F49))
        case .amethyst: (RGBA(0xB06BFF), RGBA(0x5E2FA3))
        case .diamond: (RGBA(0xC8FBFF), RGBA(0x5FB8C9))
        }
    }

    static func pickaxe(_ t: PickaxeTier) -> RGBA {
        switch t {
        case .wood: RGBA(0xB07A45)
        case .stone: RGBA(0x9AA0AA)
        case .iron: RGBA(0xDFE5EE)
        case .gold: RGBA(0xFFD25E)
        case .diamond: RGBA(0x7FF4FF)
        case .obsidian: RGBA(0x8A5CD6)
        }
    }
}

enum Sprites {
    /// Nano 10×12 (elmo con corna e lampada, barba folta), rivolto a destra.
    static let dwarfRows = ["N..kkkk..N", "NkkGGGGTkN", ".kggggggk.", ".kSESSESk.", ".kSSssSSk.", "kAAAAAAAAk",
                            "kAaAAAAaAk", "SUkAAAAkUS", ".UUkAAkUU.", ".kWWkkWWk.", ".kuk..kuk.", ".kKKk.kKKk"]
    static let dwarfFaceRows = ["............", ".N..kkkk..N.", ".NkkGGGGkkN.", "..kGGGGTGk..", "..kggggggk..", "..kSESSESk..",
                                "..kSSssSSk..", ".kAAAAAAAAk.", ".kAaAAAAaAk.", "..kAAaaAAk..", "...kAAAAk...", "....kAAk...."]

    @MainActor static let dwarves: [PixelImage] = (0..<Dwarf.crew.count).map { PixelImage(rows: dwarfRows, palette: Pal.palette(dwarf: $0)) }
    @MainActor static let dwarfFaces: [PixelImage] = (0..<Dwarf.crew.count).map { PixelImage(rows: dwarfFaceRows, palette: Pal.palette(dwarf: $0)) }

    static let gemIconRows = ["..kkkkk..", ".kwCCCck.", "kCwCCCcck", ".kCCCcck.", "..kCcck..", "...kck...", "....k...."]
    @MainActor static let gemIcon = PixelImage(rows: gemIconRows, palette: Pal.base)
    @MainActor static let pixelIcon = PixelImage(rows: ["kkkkkkk", "kTTkCCk", "kTTkCCk", "kkkkkkk", "kVVkOOk", "kVVkOOk", "kkkkkkk"], palette: Pal.base)

    /// Piccone 16×16 per la menu bar (immagine template).
    static let menuPickRows = ["................", "......####......", "...##########...", ".#####.##.#####.", "###....##....###",
                               "##.....##.....##", "#......##......#", ".......##.......", ".......##.......", ".......##.......",
                               ".......##.......", ".......##.......", ".......##.......", ".......##.......", ".......##.......", "................"]

    static func menuPick(_ color: RGBA) -> PixelImage { PixelImage(rows: menuPickRows, palette: ["#": color]) }

    /// Gemma piccola incastonata nei blocchi (5×4).
    static func embeddedGem(_ g: GemType) -> PixelImage {
        let (m, d) = Pal.gem(g)
        return PixelImage(rows: [".CwC.", "CCCCd", ".CCd.", "..d.."], palette: ["C": m, "d": d, "w": RGBA(0xFFFFFF)])
    }

    /// Icona 9×7 di una gemma colorata.
    static func gemIcon(_ g: GemType) -> PixelImage {
        let (m, d) = Pal.gem(g)
        return PixelImage(rows: gemIconRows, palette: ["k": Pal.outline, "w": RGBA(0xFFFFFF), "C": m, "c": d])
    }

    /// Icone del negozio, 12×12.
    static let shopRows: [UpgradeID: [String]] = [
        .pickaxe: ["............", "....gGGg....", "..gGGGGGGg..", ".gGg.hH.gGg.", ".g...hH...g.", ".....hH.....",
                   ".....hH.....", ".....hH.....", ".....hH.....", ".....hH.....", ".....hh.....", "............"],
        .squad: dwarfFaceRows,
        .cart: ["............", "...TrT.CT...", "..rTTrTCrT..", ".kMMMMMMMMk.", ".kMmMmMmMMk.", "..kMMMMMMk..",
                "..kmmmmmmk..", "...kpk.kpk..", "...pPp.pPp..", "....p...p...", "kkkkkkkkkkkk", "............"],
        .lantern: ["....kkkk....", "....k..k....", "...kkkkkk...", "...kTLLTk...", "...kLwwLk...", "...kLwwLk...",
                   "...kTLLTk...", "...kkkkkk...", "....kkkk....", "............", "............", "............"],
        .drill: ["............", ".kkkkk......", ".kRRRkGg....", ".kRRRkGGGg..", ".kRRRkGGGGGg", ".kRRRkGGGg..",
                 ".kRRRkGg....", ".kkkkk......", "..kHk.......", "..kHk.......", "..kkk.......", "............"],
        .dynamite: ["........T...", ".......TwT..", "........k...", ".......k....", "..kkkkkk....", ".krrrrrrk...",
                    ".kWWWWWWk...", ".krrrrrrk...", ".krrrrrrk...", ".kWWWWWWk...", ".krrrrrrk...", "..kkkkkk...."],
        .geologist: ["............", "...kkkk.....", "..kCCCwk....", ".kCwCCCCk...", ".kCCCCcCk...", ".kCCCcCCk...",
                     "..kCcCCk....", "...kkkkHh...", ".......HHh..", "........HHh.", ".........Hh.", "............"],
        .elevator: [".....kk.....", ".....kk.....", "..kkkkkkkk..", "..kPPPPPPk..", "..kPkTTkPk..", "..kPkTTkPk..",
                    "..kPkkkkPk..", "..kPPPPPPk..", "..kppppppk..", "..kkkkkkkk..", "............", "............"],
    ]

    @MainActor static let shopIcons: [UpgradeID: PixelImage] = shopRows.mapValues { PixelImage(rows: $0, palette: Pal.palette(dwarf: 0)) }
}

// MARK: - Tile procedurali dei biomi

enum Tiles {
    static let size = 12

    struct Style {
        let palette: [RGBA]  // 0 scuro … 4 chiaro
        let ore: RGBA
        let glow: RGBA?
    }

    static let styles: [Style] = [
        Style(palette: [0x24150E, 0x3B2418, 0x5A3722, 0x7A4C2E, 0x94603A].map { RGBA($0) }, ore: RGBA(0xD8B26A), glow: nil),
        Style(palette: [0x16171F, 0x2A2D3A, 0x3D4252, 0x525A6E, 0x6B7489].map { RGBA($0) }, ore: RGBA(0xE0A050), glow: nil),
        Style(palette: [0x140E22, 0x2A1F3D, 0x3E2C5C, 0x56407E, 0x7058A0].map { RGBA($0) }, ore: RGBA(0xD6A8FF), glow: RGBA(0xB07BFF)),
        Style(palette: [0x160808, 0x2B1414, 0x4A1F1A, 0x6A2A1F, 0x8A3A24].map { RGBA($0) }, ore: RGBA(0xFF9A3A), glow: RGBA(0xFF6A20)),
        Style(palette: [0x0C0C12, 0x1A1A24, 0x2C2A3A, 0x3E3A50, 0x5A5470].map { RGBA($0) }, ore: RGBA(0xFFD56A), glow: RGBA(0xFFCF5A)),
    ]

    /// Stile del bioma, con la tinta ruotata nei cicli profondi.
    @MainActor private static var styleCache: [Int: Style] = [:]

    @MainActor static func style(for biome: Biome) -> Style {
        let key = biome.style * 100_000 + biome.cycle
        if let s = styleCache[key] { return s }
        let s = computeStyle(biome)
        styleCache[key] = s
        return s
    }

    private static func computeStyle(_ biome: Biome) -> Style {
        let s = styles[biome.style]
        let rot = Double(biome.cycle) * 47
        guard rot != 0 else { return s }
        return Style(palette: s.palette.map { $0.hueRotated(rot) }, ore: s.ore.hueRotated(rot), glow: s.glow?.hueRotated(rot))
    }

    @MainActor private static var cache: [String: PixelImage] = [:]

    static func h(_ a: Int, _ b: Int, _ s: Int) -> Double { WorldHash.unit(a, b, UInt64(bitPattern: Int64(s)), seed: 12345) }

    @MainActor static func tile(_ biome: Biome, variant v: Int) -> PixelImage {
        let key = "\(biome.style)_\(biome.cycle)_\(v)"
        if let t = cache[key] { return t }
        let p = style(for: biome).palette
        var img = PixelImage(width: size, height: size)
        for j in 0..<size {
            for i in 0..<size {
                let n = h(i / 3 + v * 17, j / 3 + biome.style * 31, v) * 0.65 + h(i, j, v * 7 + biome.style) * 0.35
                var idx = n < 0.28 ? 1 : n < 0.62 ? 2 : n < 0.9 ? 3 : 4
                if i == 0 || j == 0 { idx = min(4, idx + 1) }
                if i == size - 1 || j == size - 1 { idx = max(0, idx - 2) }
                img[i, j] = p[idx]
            }
        }
        let sx = 2 + Int(h(v, biome.style, 3) * 7), sy = 2 + Int(h(biome.style, v, 5) * 7)
        for s in 0..<3 { img[sx + s, sy + (s % 2)] = p[0] }
        cache[key] = img
        return img
    }
}
