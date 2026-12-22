import AppKit
import SpriteKit
import SwiftUI
import MacMinerCore

/// Icona dell'app, disegnata in pixel art come tutto il resto.
@MainActor
enum AppIcon {
    static func art() -> PixelImage {
        let N = 32, m = 2
        var img = PixelImage(width: N, height: N)
        let rock = Tiles.tile(Biome.at(depth: 60), variant: 1)
        let rock2 = Tiles.tile(Biome.at(depth: 60), variant: 2)
        func inside(_ x: Int, _ y: Int) -> Bool {
            let r = 6
            let lo = m, hi = N - 1 - m
            guard x >= lo, x <= hi, y >= lo, y <= hi else { return false }
            let cx = x < lo + r ? lo + r : (x > hi - r ? hi - r : x)
            let cy = y < lo + r ? lo + r : (y > hi - r ? hi - r : y)
            let dx = Double(x - cx), dy = Double(y - cy)
            return dx * dx + dy * dy <= Double(r * r) + 0.5
        }
        for y in 0..<N {
            for x in 0..<N where inside(x, y) {
                let t = ((x / 12 + y / 12) & 1 == 0) ? rock : rock2
                var c = t[x % 12, y % 12]
                // Luce calda della lanterna al centro, buio ai bordi.
                let d = ((Double(x) - 15.5) * (Double(x) - 15.5) + (Double(y) - 13) * (Double(y) - 13)).squareRoot() / 18
                let f = max(0.35, 1.25 - d)
                c = c.scaled(f).mixed(with: RGBA(0xFFB060), max(0, 0.25 - d * 0.3))
                img[x, y] = c
            }
        }
        // Gemma grande
        let gem = [
            "....kkkkkkk....", "...kwwCCCCCck...", "..kwCwCCCCcCck..", ".kCCCCCCCCCccck.", "kkkkkkkkkkkkkkkk",
            ".kCCwCCCCCCcck..", "..kCCCCCCCcck...", "...kCCCCCcck....", "....kCCCcck.....", ".....kCcck......", "......kck.......", ".......k........",
        ]
        let (gm, gd) = Pal.gem(.sapphire)
        let gemImg = PixelImage(rows: gem, palette: ["k": Pal.outline, "w": RGBA(0xFFFFFF), "C": gm, "c": gd])
        var canvas = PixelCanvas(width: N, height: N)
        canvas.pixels = img.pixels
        canvas.blit(gemImg, 10, 15)
        // Piccone in diagonale
        let tier = Pal.pickaxe(.iron)
        for i in 0..<14 {
            canvas.plot(7 + i, 22 - i, Pal.outline)
            canvas.plot(8 + i, 22 - i, i < 3 ? RGBA(0x3A2412) : RGBA(0x9A6233))
        }
        let head: [(Int, Int)] = [(13, 6), (14, 6), (15, 6), (16, 7), (17, 7), (18, 8), (19, 9), (20, 10), (21, 11), (22, 12), (22, 13), (23, 14), (23, 15),
                                  (12, 7), (11, 8), (10, 10)]
        for (x, y) in head { canvas.plot(x, y - 1, Pal.outline) }
        for (x, y) in head { canvas.plot(x, y + 1, Pal.pickaxe(.stone).scaled(0.7)); canvas.plot(x, y + 2, Pal.outline) }
        for (x, y) in head { canvas.plot(x, y, tier) }
        canvas.plot(16, 6, RGBA(0xFFFFFF))
        return canvas.image
    }

    static func writeIconset(to dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let a = art()
        for (size, name) in [(16, "16x16"), (32, "16x16@2x"), (32, "32x32"), (64, "32x32@2x"), (128, "128x128"),
                             (256, "128x128@2x"), (256, "256x256"), (512, "256x256@2x"), (512, "512x512"), (1024, "512x512@2x")] {
            let cg: CGImage
            if size >= a.width {
                cg = a.cgImage(scale: size / a.width)
            } else {
                let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                ctx.interpolationQuality = .high
                ctx.draw(a.cgImage(scale: 4), in: CGRect(x: 0, y: 0, width: size, height: size))
                cg = ctx.makeImage()!
            }
            writePNG(cg, to: dir.appendingPathComponent("icon_\(name).png"))
        }
    }

    static func writePNG(_ cg: CGImage, to url: URL) {
        let rep = NSBitmapImageRep(cgImage: cg)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}

/// `MacMiner --snapshot out.png [--depth N] [--squad N] [--popover]`: rende la scena (o il popover) in un PNG.
@MainActor
enum DevSnapshot {
    static func run(output: URL, args: [String]) {
        func intArg(_ name: String, _ def: Int) -> Int {
            guard let i = args.firstIndex(of: name), i + 1 < args.count else { return def }
            return Int(args[i + 1]) ?? def
        }
        var state = GameState(seed: 4242)
        state.depth = intArg("--depth", 195)
        state.maxDepth = state.depth
        state.levels[.squad] = intArg("--squad", 12)
        state.levels[.pickaxe] = intArg("--pickaxe", 24)
        state.levels[.lantern] = 4
        state.gems = Big(1234)
        state.totalPixels = Big(4_820_000)
        state.layerDamage = Balance.hp(depth: state.depth) * 0.8
        state.veinRemaining = 20

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let engine = GameEngine(state: state)

        if args.contains("--popover") {
            let model = AppModel(store: SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("macminer-snap")))
            model.engine.replaceState(state)
            let view = NSHostingView(rootView: PopoverView(model: model, staticScene: true))
            let size = view.fittingSize
            view.frame = NSRect(origin: .zero, size: size)
            let win = NSWindow(contentRect: view.frame, styleMask: .borderless, backing: .buffered, defer: false)
            win.contentView = view
            win.appearance = NSAppearance(named: .darkAqua)
            win.layoutIfNeeded()
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            try? rep.representation(using: .png, properties: [:])?.write(to: output)
            return
        }

        let view = SKView(frame: NSRect(origin: .zero, size: MineScene.sceneSize))
        let win = NSWindow(contentRect: NSRect(x: -2000, y: -2000, width: view.frame.width, height: view.frame.height),
                           styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = view
        win.orderFrontRegardless()
        let scene = MineScene(engine: engine)
        scene.quality = GraphicsQuality(rawValue: args.firstIndex(of: "--quality").map { args[$0 + 1] } ?? "high") ?? .high
        view.presentScene(scene)
        let until = Date().addingTimeInterval(1.5)
        while Date() < until {
            engine.tick(1.0 / 60)
            RunLoop.main.run(until: Date().addingTimeInterval(1.0 / 60))
        }
        guard let tex = view.texture(from: scene) else { print("snapshot: nessuna texture"); return }
        AppIcon.writePNG(tex.cgImage(), to: output)
    }
}
