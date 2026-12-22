import AppKit
import CoreImage
import MacMinerCore

/// Icona dell'app in HD-2D: pixel art 48×48 (nano col piccone alzato davanti a una gemma sospesa,
/// in una caverna di cristallo) composta a 1024 px con luci morbide, sfondo sfocato, bokeh e vignetta.
@MainActor
enum AppIcon {
    static let N = 48
    static let S = 1024
    /// Ogni pixel dell'arte vale 17 px: corpo dell'icona 816×816, centrato.
    static let px = 17.0
    static let margin = (1024.0 - 48 * 17) / 2

    // MARK: Sprite

    static let dwarfRows = [
        ".N...kkkkkk...N.",
        ".Nk.kGGGGGGk.kN.",
        "..NkGGwGGGGTkN..",
        "...kGGGGGGTLk...",
        "..kggggggggggk..",
        "..kSSSSSSSSSSk..",
        "..kSEkSSSSkESk..",
        "..kSSSSssSSSSk..",
        ".kAAAASSssSAAAk.",
        "kAAAAAAAAAAAAAAk",
        "kAaAAAAAAAAAAaAk",
        "SkAaAAAAAAAAaAkS",
        "UUkAAaAAAAaAAkUU",
        "UUUkAAAAAAAAkUUU",
        ".kWWWkAAAAkWWWk.",
        ".kuuuYkAAkYuuuk.",
        ".kuuuukkkkuuuuk.",
        ".kKKKk....kKKKk.",
        "kKKKKk....kKKKKk",
    ]

    static let gemRows = [
        "....kkkkkkk....",
        "...kwLLLCCcck..",
        "..kwLLwLCCCcck.",
        ".kLLLLLCCCCccck",
        "kcccccccccddddk",
        ".kLCCCCCCccddk.",
        "..kLCCCCCccdk..",
        "...kCCCCccdk...",
        "....kCCCcdk....",
        ".....kCcdk.....",
        "......kck......",
        ".......k.......",
    ]

    static var gemPalette: [Character: RGBA] {
        ["k": RGBA(0x0E1A2A), "w": RGBA(0xFFFFFF), "L": RGBA(0xC8FBFF), "C": RGBA(0x5EE0FF), "c": RGBA(0x2A8FC0), "d": RGBA(0x1B4F7A)]
    }

    static var dwarfPalette: [Character: RGBA] {
        Pal.palette(dwarf: 0).merging(["Y": RGBA(0xF7C843), "w": RGBA(0xFFFFFF), "L": RGBA(0xFFF6C2)]) { _, n in n }
    }

    // MARK: Piani in pixel

    static let dwarfX = 6, dwarfY = 15
    static let gemX = 29, gemY = 15
    static let floorY = 34

    static func floorTop(_ x: Int) -> Int {
        floorY + (Tiles.h(x / 3, 7, 91) < 0.3 ? 1 : 0) - (x >= 26 && x <= 44 ? (x >= 31 && x <= 39 ? 2 : 1) : 0)
    }

    static func background() -> PixelCanvas {
        var c = PixelCanvas(width: N, height: N)
        let wall = Biome.at(depth: 250)
        for ty in 0..<5 {
            for tx in 0..<5 {
                c.blit(Tiles.tile(wall, variant: Int(Tiles.h(tx, ty, 3) * 4)), tx * 12 - 6, ty * 12 - 4)
            }
        }
        // Puntelli di legno e una trave
        for x in [3, 41] {
            c.fill(x, 0, 4, N, RGBA(0x3E2612))
            c.fill(x, 0, 1, N, RGBA(0x7A4C2B))
        }
        c.fill(3, 6, 42, 4, RGBA(0x3E2612))
        c.fill(3, 6, 42, 1, RGBA(0x7A4C2B))
        // Cristalli nelle pareti
        for (x, y, h) in [(10, 20, 5), (13, 22, 3), (38, 17, 6), (35, 20, 3), (24, 12, 4), (45, 26, 4)] {
            for j in 0..<h {
                let w = max(1, (h - j) / 2)
                c.fill(x - w / 2, y - j, w, 1, j == h - 1 ? RGBA(0xF0D8FF) : RGBA(0xB07BFF))
            }
        }
        // Lo sfondo è lontano: più scuro.
        for i in c.pixels.indices { c.pixels[i] = c.pixels[i].scaled(0.55) }
        return c
    }

    static func midground() -> PixelCanvas {
        var c = PixelCanvas(width: N, height: N)
        let floor = Biome.at(depth: 250)
        let pal = Tiles.style(for: floor).palette
        // Pavimento a rilievi, con bordo illuminato
        for x in 0..<N {
            let top = floorTop(x)
            for y in top..<N {
                let t = Tiles.tile(floor, variant: (x / 12 + y / 12) % 4)
                c.plot(x, y, t[x % 12, y % 12])
            }
            c.plot(x, top, pal[4])
            c.plot(x, top + 1, pal[3])
        }
        // Piedistallo di roccia sotto la gemma
        for y in 0..<4 {
            c.fill(33 - y, floorTop(36) - 1 - (3 - y), 6 + 2 * y, 1, y == 0 ? pal[4] : pal[2 + y % 2])
        }
        // Cristalli in primo piano
        for (x, y, h, col) in [(2, floorTop(2), 6, RGBA(0xB07BFF)), (4, floorTop(4), 4, RGBA(0x9B6BFF)), (45, floorTop(45), 7, RGBA(0x5EE0FF)), (43, floorTop(43), 4, RGBA(0x2A8FC0))] {
            for j in 0..<h {
                let w = max(1, (h - j + 1) / 2)
                c.fill(x - w / 2, y - j, w, 1, j >= h - 2 ? RGBA(0xFFFFFF).mixed(with: col, 0.4) : col)
                c.plot(x - w / 2 - 1, y - j, Pal.outline)
                c.plot(x - w / 2 + w, y - j, Pal.outline)
            }
        }
        // Il nano
        c.blit(PixelImage(rows: dwarfRows, palette: dwarfPalette), dwarfX, dwarfY)
        // Piccone alzato (manico spesso 2 px, testa di diamante)
        let hand = (x: Double(dwarfX + 15), y: Double(dwarfY + 11))
        let tip = (x: 29.0, y: 4.0)
        let len = ((tip.x - hand.x) * (tip.x - hand.x) + (tip.y - hand.y) * (tip.y - hand.y)).squareRoot()
        let dx = (tip.x - hand.x) / len, dy = (tip.y - hand.y) / len
        func put(_ x: Double, _ y: Double, _ col: RGBA) { c.plot(Int(x.rounded()), Int(y.rounded()), col) }
        for i in stride(from: 0.0, through: len, by: 0.5) {
            put(hand.x + dx * i - dy * 1.2, hand.y + dy * i + dx * 1.2, Pal.outline)
            put(hand.x + dx * i + dy * 1.2, hand.y + dy * i - dx * 1.2, Pal.outline)
        }
        for i in stride(from: 0.0, through: len, by: 0.5) {
            put(hand.x + dx * i, hand.y + dy * i, RGBA(0x9A6233))
            put(hand.x + dx * i + dy * 0.6, hand.y + dy * i - dx * 0.6, RGBA(0x5E3A1D))
        }
        let nx = -dy, ny = dx
        let metal = RGBA(0x7FF4FF), metalDark = RGBA(0x2A8FC0)
        for pass in 0..<2 {
            for j in stride(from: -7.0, through: 7.0, by: 0.5) {
                let back = j * j / 16
                let x = tip.x + nx * j - dx * back, y = tip.y + ny * j - dy * back
                if pass == 0 {
                    for o in [(-1.0, 0.0), (1, 0), (0, -1), (0, 1)] { put(x + o.0, y + o.1, Pal.outline) }
                } else {
                    put(x, y, abs(j) > 6 ? RGBA(0xFFFFFF) : metal)
                    put(x - dx, y - dy, metalDark)
                }
            }
        }
        // La gemma sospesa
        c.blit(PixelImage(rows: gemRows, palette: gemPalette), gemX, gemY)
        // Gemme incastonate nel pavimento
        for (x, y, g) in [(9, 40, GemType.ruby), (22, 44, .emerald), (37, 41, .amethyst), (14, 46, .sapphire)] {
            c.blit(Sprites.embeddedGem(g), x, y)
        }
        // Scintille e schegge
        for (x, y, col) in [(31, 2, RGBA(0xFFFFFF)), (33, 5, RGBA(0xFFF3C4)), (27, 1, RGBA(0xFFD36B)), (35, 3, RGBA(0x7FF4FF)),
                            (44, 12, RGBA(0xFFFFFF)), (28, 13, RGBA(0xC8FBFF)), (42, 30, RGBA(0x5EE0FF)), (21, 31, RGBA(0xFFD36B)),
                            (46, 16, RGBA(0xC8FBFF)), (40, 10, RGBA(0xFFFFFF)), (27, 20, RGBA(0x7FF4FF)), (45, 22, RGBA(0x5EE0FF)),
                            (25, 3, RGBA(0xFFFFFF)), (30, 0, RGBA(0xFFD36B))] {
            c.plot(x, y, col)
        }
        return c
    }

    static func foreground() -> PixelCanvas {
        var c = PixelCanvas(width: N, height: N)
        let dark = RGBA(0x07050C), rim = RGBA(0x5A3A6A)
        for y in 0..<N {
            // Masso in basso a sinistra e stalattite in alto a destra
            let wl = y > 36 ? Int(Double(y - 36) * 1.1 + 2 + 2 * sin(Double(y) * 0.9)) : 0
            if wl > 0 { c.fill(0, y, wl, 1, dark); c.plot(wl, y, rim) }
            let wr = y < 13 ? Int(Double(13 - y) * 0.8 + 1 + 1.5 * sin(Double(y) * 1.3)) : 0
            if wr > 0 { c.fill(N - wr, y, wr, 1, dark); c.plot(N - wr - 1, y, rim) }
        }
        return c
    }

    // MARK: Composizione

    struct Light { let x, y, r: Double; let col: RGBA; let i: Double }

    static let lights: [Light] = [
        Light(x: Double(dwarfX + 11), y: Double(dwarfY + 3), r: 25, col: RGBA(0xFFB060), i: 1.25), // lanterna
        Light(x: Double(dwarfX + 11), y: Double(dwarfY + 3), r: 4, col: RGBA(0xFFF6C2), i: 1.2),
        Light(x: 10.5, y: 41.5, r: 4, col: RGBA(0xFF4D6D), i: 0.7),
        Light(x: 23.5, y: 45.5, r: 4, col: RGBA(0x3DDC84), i: 0.7),
        Light(x: 38.5, y: 42.5, r: 4, col: RGBA(0xB06BFF), i: 0.7),
        Light(x: Double(gemX) + 7.5, y: Double(gemY) + 5, r: 24, col: RGBA(0x5EE0FF), i: 1),      // gemma
        Light(x: 29, y: 4, r: 8, col: RGBA(0xFFF3C4), i: 0.8),                                     // testa del piccone
        Light(x: 10, y: 19, r: 7, col: RGBA(0xB07BFF), i: 0.6),
        Light(x: 38, y: 15, r: 8, col: RGBA(0xB07BFF), i: 0.6),
        Light(x: 45, y: 29, r: 7, col: RGBA(0x5EE0FF), i: 0.7),
        Light(x: 3, y: 31, r: 6, col: RGBA(0xB07BFF), i: 0.6),
    ]

    static func pt(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: margin + x * px, y: Double(S) - (margin + y * px))
    }

    static func cg(_ c: RGBA, _ a: Double) -> CGColor {
        CGColor(srgbRed: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255, blue: CGFloat(c.b) / 255, alpha: CGFloat(a))
    }

    static func makeContext() -> CGContext {
        CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    static func radial(_ ctx: CGContext, at p: CGPoint, radius: CGFloat, _ stops: [(CGFloat, CGColor)]) {
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: stops.map(\.1) as CFArray, locations: stops.map(\.0))!
        ctx.drawRadialGradient(g, startCenter: p, startRadius: 0, endCenter: p, endRadius: radius, options: [])
    }

    static func render() -> CGImage {
        let body = CGRect(x: margin, y: margin, width: 48 * px, height: 48 * px)
        let shape = CGPath(roundedRect: body, cornerWidth: body.width * 0.225, cornerHeight: body.width * 0.225, transform: nil)
        let ctx = makeContext()

        // Ombra dell'icona
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.5))
        ctx.addPath(shape)
        ctx.setFillColor(CGColor(gray: 0.05, alpha: 1))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(shape)
        ctx.clip()
        ctx.interpolationQuality = .none

        // Sfondo sfocato
        let bg = background().image.cgImage(scale: 17)
        let ci = CIImage(cgImage: bg).clampedToExtent().applyingGaussianBlur(sigma: 9).cropped(to: CGRect(x: 0, y: 0, width: bg.width, height: bg.height))
        let blurred = CIContext().createCGImage(ci, from: ci.extent)!
        ctx.draw(blurred, in: body)
        // Scena nitida
        ctx.draw(midground().image.cgImage(scale: 17), in: body)

        // Rocce in primo piano, scure e fuori fuoco (profondità HD-2D)
        let fgImg = foreground().image.cgImage(scale: 17)
        let fci = CIImage(cgImage: fgImg).clampedToExtent().applyingGaussianBlur(sigma: 14).cropped(to: CGRect(x: 0, y: 0, width: fgImg.width, height: fgImg.height))
        let fgBlurred = CIContext().createCGImage(fci, from: fci.extent)!

        // Buio con i buchi delle luci
        let dark = makeContext()
        dark.setFillColor(CGColor(srgbRed: 0.03, green: 0.02, blue: 0.07, alpha: 0.84))
        dark.fill(CGRect(x: 0, y: 0, width: S, height: S))
        dark.setBlendMode(.destinationOut)
        for L in lights {
            radial(dark, at: pt(L.x, L.y), radius: L.r * px, [(0, CGColor(gray: 0, alpha: L.i)), (0.4, CGColor(gray: 0, alpha: L.i * 0.8)), (1, CGColor(gray: 0, alpha: 0))])
        }
        ctx.draw(dark.makeImage()!, in: CGRect(x: 0, y: 0, width: S, height: S))

        ctx.draw(fgBlurred, in: body)

        // Bagliori additivi
        ctx.setBlendMode(.plusLighter)
        for L in lights {
            radial(ctx, at: pt(L.x, L.y), radius: L.r * px * 0.85, [(0, cg(L.col, 0.42 * L.i)), (0.35, cg(L.col, 0.16 * L.i)), (1, cg(L.col, 0))])
        }
        // Raggi dalla gemma
        let gc = pt(Double(gemX) + 7.5, Double(gemY) + 5)
        for (k, ang) in [-1.25, -0.75, -0.25, 0.3, 0.85, 1.4, 2.3, 2.9].enumerated() {
            ctx.saveGState()
            ctx.translateBy(x: gc.x, y: gc.y)
            ctx.rotate(by: CGFloat(ang))
            let w: CGFloat = k % 2 == 0 ? 26 : 14
            let len: CGFloat = k % 2 == 0 ? 520 : 360
            let path = CGMutablePath()
            path.move(to: CGPoint(x: 0, y: -w / 6))
            path.addLine(to: CGPoint(x: len, y: -w))
            path.addLine(to: CGPoint(x: len, y: w))
            path.addLine(to: CGPoint(x: 0, y: w / 6))
            path.closeSubpath()
            ctx.addPath(path)
            ctx.clip()
            let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                               colors: [cg(RGBA(0x9FF0FF), 0.22), cg(RGBA(0x5EE0FF), 0)] as CFArray, locations: [0, 1])!
            ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: len, y: 0), options: [])
            ctx.restoreGState()
        }
        // Bokeh in primo piano, fuori fuoco
        let bokeh: [(Double, Double, Double, RGBA, Double)] = [
            (5, 5, 2.6, RGBA(0xFFD36B), 0.22), (43, 4, 3.2, RGBA(0x5EE0FF), 0.2), (40, 42, 3.8, RGBA(0xB07BFF), 0.18),
            (8, 41, 2.4, RGBA(0x5EE0FF), 0.16), (22, 8, 1.4, RGBA(0xFFF3C4), 0.3), (46, 20, 1.8, RGBA(0xC8FBFF), 0.25),
            (17, 44, 1.6, RGBA(0xFFB060), 0.22), (31, 39, 1.2, RGBA(0xFFFFFF), 0.25),
        ]
        for (x, y, r, col, a) in bokeh {
            radial(ctx, at: pt(x, y), radius: r * px, [(0, cg(col, a)), (0.7, cg(col, a * 0.75)), (1, cg(col, 0))])
        }
        ctx.setBlendMode(.normal)

        // Vignetta e color grading (ombre fredde in alto, calde in basso)
        let vg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                            colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0.65)] as CFArray,
                            locations: [0, 0.55, 1])!
        ctx.drawRadialGradient(vg, startCenter: CGPoint(x: S / 2, y: S / 2 + 20), startRadius: 0,
                               endCenter: CGPoint(x: S / 2, y: S / 2 + 20), endRadius: body.width * 0.72, options: [.drawsAfterEndLocation])
        ctx.setBlendMode(.softLight)
        let grade = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                               colors: [cg(RGBA(0xFF8C3C), 0.35), cg(RGBA(0x2878AA), 0.45)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(grade, start: CGPoint(x: 0, y: body.minY), end: CGPoint(x: 0, y: body.maxY), options: [])
        ctx.setBlendMode(.normal)
        ctx.restoreGState()

        // Bordo sottile, luce dall'alto
        ctx.saveGState()
        ctx.addPath(shape)
        ctx.setLineWidth(5)
        ctx.replacePathWithStrokedPath()
        ctx.clip()
        let rim = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                             colors: [CGColor(gray: 1, alpha: 0.28), CGColor(gray: 1, alpha: 0.04)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(rim, start: CGPoint(x: 0, y: body.maxY), end: CGPoint(x: 0, y: body.minY), options: [])
        ctx.restoreGState()

        return ctx.makeImage()!
    }

    static func writeIconset(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let full = render()
        for (size, name) in [(16, "16x16"), (32, "16x16@2x"), (32, "32x32"), (64, "32x32@2x"), (128, "128x128"),
                             (256, "128x128@2x"), (256, "256x256"), (512, "256x256@2x"), (512, "512x512"), (1024, "512x512@2x")] {
            let img: CGImage
            if size == S {
                img = full
            } else {
                let c = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                c.interpolationQuality = .high
                c.draw(full, in: CGRect(x: 0, y: 0, width: size, height: size))
                img = c.makeImage()!
            }
            writePNG(img, to: dir.appendingPathComponent("icon_\(name).png"))
        }
    }

    static func writePNG(_ cg: CGImage, to url: URL) {
        let rep = NSBitmapImageRep(cgImage: cg)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
