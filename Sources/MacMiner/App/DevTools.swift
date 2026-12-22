import AppKit
import SpriteKit
import SwiftUI
import MacMinerCore

/// `MacMiner --snapshot out.png [--depth N] [--squad N] [--popover] [--tab T] [--buy-mode x1|x10|max]`:
/// renders the scene (or the popover) to a PNG.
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
        state.gems = Big(args.firstIndex(of: "--gems").flatMap { Double(args[$0 + 1]) } ?? 1234)
        state.purchases = intArg("--purchases", 0)
        state.shards = intArg("--shards", 0)
        state.lifetimeShards = intArg("--lifetime-shards", state.shards)
        state.rebirths = intArg("--rebirths", 0)
        if let i = args.firstIndex(of: "--dwarves"), i + 1 < args.count {
            for (id, v) in args[i + 1].split(separator: ",").enumerated() { if let n = Int(v), n > 0 { state.dwarfLevels[id] = n } }
        }
        if args.contains("--hired") { state.hires = Set(Hire.allCases) }
        // --expedition deep:5400 → the Deep survey with 5400 s left (0 = back with the pack).
        if let i = args.firstIndex(of: "--expedition"), i + 1 < args.count {
            let p = args[i + 1].split(separator: ":")
            if let x = Expedition.allCases.first(where: { "\($0)" == p.first.map(String.init) }) {
                state.expeditionSerial = 1
                state.expeditionLength = x.length
                state.expeditionRemaining = p.count > 1 ? Double(p[1]) ?? x.length : x.length
            }
        }
        // --inlays ruby:3,quartz:2 fills the sockets in order; --found N sets every gem's finds.
        if let i = args.firstIndex(of: "--found"), i + 1 < args.count, let n = Int(args[i + 1]) {
            for g in GemType.allCases { state.gemsFound[g] = max(0, n >> g.rawValue) }
        }
        if let i = args.firstIndex(of: "--inlays"), i + 1 < args.count {
            for (k, item) in args[i + 1].split(separator: ",").enumerated() {
                let p = item.split(separator: ":")
                if let g = GemType.allCases.first(where: { $0.name.lowercased() == p.first?.lowercased() }) {
                    state.sockets[k] = Inlay(gem: g, grade: p.count > 1 ? Int(p[1]) ?? 1 : 1)
                }
            }
        }
        if let i = args.firstIndex(of: "--ale"), i + 1 < args.count, let sec = Double(args[i + 1]) { state.aleRemaining = sec; state.aleCooldown = Tavern.aleCooldown }
        state.pixels = Big(args.firstIndex(of: "--pixels").flatMap { Double(args[$0 + 1]) } ?? 25_000)
        state.totalPixels = Big(482_000_000)
        state.layerDamage = Balance.hp(depth: state.depth) * 0.8
        state.veinRemaining = 20

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let engine = GameEngine(state: state)

        if args.contains("--popover") {
            let model = AppModel(store: SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("macminer-snap")))
            model.engine.replaceState(state)
            switch args.firstIndex(of: "--buy-mode").flatMap({ $0 + 1 < args.count ? args[$0 + 1] : nil }) {
            case "x10": model.buyMode = .ten
            case "max": model.buyMode = .max
            default: model.buyMode = .one
            }
            if args.contains("--recap") {
                // A sample "Since you last looked" summary, as after two hours with the popover closed.
                let e = model.engine
                model.recap = LookRecap(elapsed: 2 * 3600 + 10 * 60, meters: 18, pixels: e.pixelsPerSecond * 7800,
                                        gems: e.expectedGemsPerSecond * 7800, contractsReady: e.contractsReady,
                                        rebirthReady: e.canRebirth, purchasesWaiting: e.spendPreview().purchases, aleReady: e.canDrinkAle,
                                        expeditionBack: e.isExpeditionBack, auto: args.contains("--auto") ? autoReport(state) : nil)
            }
            let tab = args.firstIndex(of: "--tab").flatMap { PopoverTab(rawValue: args[$0 + 1]) } ?? .shop
            let view = NSHostingView(rootView: PopoverView(model: model, staticScene: true, sceneImage: args.contains("--with-scene") ? renderScene(engine: GameEngine(state: state), args: args) : nil, initialTab: tab, villagePage: args.firstIndex(of: "--village").flatMap { VillageView.Page(rawValue: args[$0 + 1]) }))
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

        // --frames N: N images a fifth of a second apart (out-0.png, out-1.png…), to check the motion.
        let count = max(1, intArg("--frames", 1))
        var index = 0
        let last = renderScene(engine: engine, args: args, extraFrames: count - 1) { image in
            let name = output.deletingPathExtension().lastPathComponent + "-\(index).png"
            AppIcon.writePNG(image, to: output.deletingLastPathComponent().appendingPathComponent(name))
            index += 1
        }
        guard let last else { print("snapshot: no texture"); return }
        if count == 1 { AppIcon.writePNG(last, to: output) }
    }

    /// Two hours of "Auto Spend best" from `state`, for the sample summary.
    private static func autoReport(_ state: GameState) -> SpendReport {
        let e = GameEngine(state: state)
        var r = SpendReport()
        for _ in 0..<Int(7200 / AutoSpend.interval) { e.tick(AutoSpend.interval); r.merge(e.autoSpend()) }
        return r
    }

    /// Runs the scene off-screen for a second and a half and captures one frame.
    private static func renderScene(engine: GameEngine, args: [String], extraFrames: Int = 0,
                                    each: ((CGImage) -> Void)? = nil) -> CGImage? {
        let view = SKView(frame: NSRect(origin: .zero, size: MineScene.sceneSize))
        let win = NSWindow(contentRect: NSRect(x: -2000, y: -2000, width: view.frame.width, height: view.frame.height),
                           styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = view
        win.orderFrontRegardless()
        let scene = MineScene(engine: engine)
        scene.quality = GraphicsQuality(rawValue: args.firstIndex(of: "--quality").map { args[$0 + 1] } ?? "high") ?? .high
        view.presentScene(scene)
        func play(_ seconds: Double) -> CGImage? {
            let until = Date().addingTimeInterval(seconds)
            while Date() < until {
                engine.tick(1.0 / 60)
                RunLoop.main.run(until: Date().addingTimeInterval(1.0 / 60))
            }
            return view.texture(from: scene)?.cgImage()
        }
        var image = play(1.5)
        guard extraFrames > 0 else { return image }
        for k in 0...extraFrames {
            if k > 0 { image = play(0.2) }
            if let image { each?(image) }
        }
        return image
    }
}
