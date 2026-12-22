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
        // --shift 25:600 → a 25 min shift with 600 s left (0 = over).
        if let i = args.firstIndex(of: "--shift"), i + 1 < args.count {
            let p = args[i + 1].split(separator: ":")
            if let s = p.first.flatMap({ Int($0) }).flatMap(WorkShift.init(rawValue:)) {
                state.shiftSerial = 1
                state.shiftLength = s.length
                state.shiftRemaining = p.count > 1 ? Double(p[1]) ?? s.length : s.length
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
        state.layerDamage = Balance.hp(depth: state.depth) * (Guardian.isAt(state.depth) ? Guardian.toughness * 0.45 : 0.8)
        state.bestDepth = intArg("--best", 0)
        state.veinRemaining = 20
        func word(_ name: String) -> String? { args.firstIndex(of: name).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } }
        // --tunnel river, --visit mole, --hour 22.5, --bond 40: choices, visitors, light of the day, friendship.
        if let t = word("--tunnel").flatMap(Tunnel.init(rawValue:)) { state.tunnel = t; state.tunnelDepth = Biome.at(depth: state.depth).startDepth }
        if let v = word("--visit").flatMap(Visit.init(rawValue:)) { state.visit = v; state.visitRemaining = 3000; state.visitSerial = 1 }
        Ambience.fixedHour = word("--hour").flatMap(Double.init) ?? 12
        state.pipBond = intArg("--bond", 0)
        if let o = word("--oath").flatMap(Oath.init(rawValue:)) { state.oath = o; state.seals = [.noPowder: 2, .oldWay: 1] }
        // --journal: a sample of the crew's day.
        if args.contains("--journal") {
            let now = Int(Date().timeIntervalSince1970)
            let day: [(JournalKind, String?, Int)] = [(.away, nil, 212), (.biome, Biome.at(depth: state.depth).name, 1), (.tunnel, Tunnel.river.name, 1),
                                                      (.guardian, "Mountain Troll", 1), (.diamond, nil, 1), (.shift, nil, 2), (.pip, nil, 1)]
            state.journal = day.enumerated().map { i, d in JournalEntry(at: now - (7 - i) * 61, kind: d.0, depth: state.depth, what: d.1, count: d.2) }
        }
        if let i = args.firstIndex(of: "--plumage"), i + 1 < args.count { state.plumage = Plumage(rawValue: args[i + 1]) ?? .canary }

        // --late: a game of some weeks, with something in every new corner. The flags below it change one thing each.
        if args.contains("--late") {
            state.late.combos = [.avalanche, .motherLode, .shatter, .bootCamp, .treasureMap, .fireworks, .liquidGold]
            for (i, f) in Find.allCases.enumerated() where i % 3 != 2 || i < 8 { state.late.finds[f] = 1 + i % 3 }
            state.late.trades = [0: .drummer, 1: .breaker]
            state.late.ancients = 12
            state.late.trialBest = [.draft: 640, .stair: 860, .thunder: 310]
            state.late.mineBest = [.frozen: 820, .sunken: 460]
            state.late.maps = [.crystalLake, .fossilBed]
            state.late.rankSeen = 4
            (state.contractsDone, state.layersBroken, state.shiftsDone, state.expeditionSerial) = (640, 24_000, 31, 96)
            state.seals = [.noPowder: 2, .dryTavern: 2, .oldWay: 1]
        }
        // --mastery delver:4, --trades drummer,breaker, --finds N, --look sun, --mine sunken [--high-tide], --trial stair:1800.
        if let p = word("--mastery")?.split(separator: ":"), let m = Mastery(rawValue: String(p[0])) {
            state.late.mastery = m
            for n in m.nodes where !n.isCapstone { state.late.masteryTree[n] = p.count > 1 ? Int(p[1]) : 0 }
        }
        if let t = word("--trades") { state.late.trades = Dictionary(t.split(separator: ",").compactMap { Trade(rawValue: String($0)) }.map { ($0.dwarf, $0) }) { $1 } }
        if word("--finds") != nil { state.late.finds = Dictionary(uniqueKeysWithValues: Find.allCases.prefix(intArg("--finds", 0)).map { ($0, 1) }) }
        if let l = word("--look").flatMap(PickaxeLook.init(rawValue:)) { state.late.look = l }
        if let m = word("--mine").flatMap(Mine.init(rawValue:)) {
            state.late.mine = m
            state.playTime = args.contains("--high-tide") ? 7000 : 1500
        }
        if let p = word("--trial")?.split(separator: ":"), let t = Trial(rawValue: String(p[0])) {
            let e = GameEngine(state: state)
            e.start(t)
            state = e.state
            (state.depth, state.maxDepth) = (intArg("--depth", 195), intArg("--depth", 195))
            state.late.trialLeft = p.count > 1 ? Double(p[1]) ?? 1800 : 1800
        }

        // --blast: a charge of dynamite goes off as the image is taken.
        if args.contains("--blast") { state.levels[.dynamite] = 10; state.dynamiteTimer = Balance.dynamiteInterval - 1.4 }
        // --gifts snowball,spoils and --order dig: the gifts held and the order of the crew.
        state.gifts = (word("--gifts") ?? "").split(separator: ",").compactMap { Gift(rawValue: String($0)) }
        state.order = word("--order").flatMap(CrewOrder.init(rawValue:)) ?? .steady

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let engine = GameEngine(state: state)

        if args.contains("--menu-bar") {
            menuBar(output: output)
            return
        }
        if args.contains("--pip-sheet") {
            let rep = NSBitmapImageRep(cgImage: PipArt.sheet().cgImage(scale: 4))
            try? rep.representation(using: .png, properties: [:])?.write(to: output)
            return
        }
        if args.contains("--gift-sheet") {
            let rep = NSBitmapImageRep(cgImage: GiftArt.sheet().cgImage(scale: 6))
            try? rep.representation(using: .png, properties: [:])?.write(to: output)
            return
        }
        if args.contains("--find-sheet") {
            let rep = NSBitmapImageRep(cgImage: FindArt.sheet().cgImage(scale: 6))
            try? rep.representation(using: .png, properties: [:])?.write(to: output)
            return
        }
        if args.contains("--guardians") {
            guardians(output: output)
            return
        }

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
                                        expeditionBack: e.isExpeditionBack, shiftOver: e.isShiftOver, auto: args.contains("--auto") ? autoReport(state) : nil)
            }
            if let r = Relic(rawValue: intArg("--relic", 0) - 1) { model.rehearse(.relic(r)) }
            // --card fork|road|visit|shaft|oath: what can open over the scene.
            switch word("--card") {
            case "fork": model.card = .fork
            case "gift": model.card = .gift
            case "gifts": model.card = .gifts
            case "orders": model.card = .orders
            case "road": model.card = .road(.pickaxe)
            case "visit": model.card = .visit
            case "shaft": model.rehearse(.shaft(number: 2, shards: 12))
            case "trade": model.card = .trade(model.engine.tradeToChoose?.id ?? 0)
            case "letter": model.card = .letter
            case "ancient": model.card = .ancient
            case "trial": model.card = .trial
            case "collection": model.rehearse(.collection(.crystals))
            case "rank": model.rehearse(.rank(.shaftwright))
            case "medal": model.rehearse(.trial(.stair, depth: 860, record: true, medals: 2, shards: 15))
            case "oath": model.rehearse(.oath(.noPowder, shards: 6))
            default: break
            }
            model.nextOath = word("--next-oath").flatMap(Oath.init(rawValue:))
            model.nextMine = word("--next-mine").flatMap(Mine.init(rawValue:)) ?? .old
            // --part feats|shafts, mastery, relics|pairs|numbers: the part of the building to show.
            model.hallPart = word("--part").flatMap(HallPart.init) ?? .rebirth
            model.shardPart = word("--part").flatMap(ShardPart.init) ?? .tree
            model.museumPart = word("--part").flatMap(MuseumPart.init) ?? .finds
            model.tab = word("--tab").flatMap(PopoverTab.init) ?? .shop
            model.villagePage = word("--village").flatMap(VillageView.Page.init)
            if let seconds = word("--bench").flatMap(Double.init) {
                benchWindow(model, seconds: seconds)
                return
            }
            let view = NSHostingView(rootView: PopoverView(model: model, staticScene: true, sceneImage: args.contains("--with-scene") ? renderScene(engine: GameEngine(state: state), args: args) : nil))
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

    /// `--popover --bench SEC`: processor time of the whole window, live, off the screen.
    private static func benchWindow(_ model: AppModel, seconds: Double) {
        model.isPopoverOpen = true
        let view = NSHostingView(rootView: PopoverView(model: model))
        view.frame = NSRect(origin: .zero, size: view.fittingSize)
        let win = NSWindow(contentRect: view.frame.offsetBy(dx: -2000, dy: -2000), styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = view
        win.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(3))
        let from = processorTime(), start = Date(), frames = model.scene?.framesDrawn ?? 0
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        let wall = Date().timeIntervalSince(start)
        print(String(format: "window, %@: %.1f%% CPU, %.0f fps", model.villagePage?.rawValue ?? model.tab.rawValue, (processorTime() - from) / wall * 100,
                     Double((model.scene?.framesDrawn ?? 0) - frames) / wall))
    }

    /// Seconds of processor time used so far.
    private static func processorTime() -> Double {
        var r = rusage()
        getrusage(RUSAGE_SELF, &r)
        return Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6
    }

    /// Sheet of the guardians (eyes open, shut, angry) and of the relics.
    private static func guardians(output: URL) {
        let side = GuardianArt.size + 8
        var c = PixelCanvas(width: side * 4, height: side * 3 + 36)
        c.clear(RGBA(0x2A2D3A))
        for (i, g) in Guardian.allCases.enumerated() {
            for (j, e) in [GuardianArt.Eyes.open, .shut, .angry].enumerated() {
                c.blit(GuardianArt.draw(g, eyes: e), i * side + 4, j * side + 4)
            }
        }
        for r in Relic.allCases {
            c.blit(GuardianArt.relics[r]!, r.rawValue % 10 * 28 + 4, side * 3 + 4 + r.rawValue / 10 * 16)
            c.blit(GuardianArt.shadows[r]!, r.rawValue % 10 * 28 + 17, side * 3 + 4 + r.rawValue / 10 * 16)
        }
        let rep = NSBitmapImageRep(cgImage: c.image.cgImage(scale: 4))
        try? rep.representation(using: .png, properties: [:])?.write(to: output)
    }

    /// The menu bar item in every state (columns: beard empty, half, full with the icon alone; rows: lamp off, on),
    /// for a light and a dark menu bar, 4 pixels per point.
    private static func menuBar(output: URL) {
        let cell = NSSize(width: 100, height: 30), scale: CGFloat = 4
        let root = NSView(frame: NSRect(x: 0, y: 0, width: cell.width * 3, height: cell.height * 4))
        for (row, (dark, lit)) in [(false, false), (false, true), (true, false), (true, true)].enumerated() {
            let strip = NSBox(frame: NSRect(x: 0, y: cell.height * CGFloat(3 - row), width: root.frame.width, height: cell.height))
            strip.boxType = .custom
            strip.borderWidth = 0
            strip.contentViewMargins = .zero
            strip.fillColor = NSColor(white: dark ? 0.13 : 0.96, alpha: 1)
            strip.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            root.addSubview(strip)
            for (column, step) in [0, MenuBarIcon.steps / 2, MenuBarIcon.steps].enumerated() {
                let button = NSButton(frame: NSRect(x: cell.width * CGFloat(column) + 8, y: 4, width: column == 2 ? 34 : 88, height: 22))
                button.isBordered = false
                button.imagePosition = .imageLeading
                button.image = MenuBarIcon.image(step: step, lit: lit)
                button.attributedTitle = NSAttributedString(string: column == 2 ? "" : " 4.82K/s", attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .medium),
                    .foregroundColor: NSColor.labelColor])
                let lamp = MenuBarLamp(frame: button.bounds)
                lamp.isLit = lit
                button.addSubview(lamp)
                strip.contentView?.addSubview(button)
            }
        }
        let win = NSWindow(contentRect: root.frame, styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = root
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(root.frame.width * scale), pixelsHigh: Int(root.frame.height * scale),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = root.frame.size
        root.cacheDisplay(in: root.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: output)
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
        // --weak-spot N: a weak spot in sight, after N hits in a row.
        if let i = args.firstIndex(of: "--weak-spot") {
            engine.isWatched = true
            for hit in 0...(i + 1 < args.count ? Int(args[i + 1]) ?? 0 : 0) {
                while engine.weakSpot == nil { engine.tick(0.1) }
                if hit < (i + 1 < args.count ? Int(args[i + 1]) ?? 0 : 0) { engine.strikeWeakSpot() }
            }
        }
        if let i = args.firstIndex(of: "--pip"), i + 1 < args.count { scene.pip.rehearse(args[i + 1]) }
        // --bench SEC: processor time of the scene and of one closed-popover second, no image.
        if let i = args.firstIndex(of: "--bench"), i + 1 < args.count, let seconds = Double(args[i + 1]) {
            RunLoop.main.run(until: Date().addingTimeInterval(2))
            let from = processorTime(), frames = scene.framesDrawn, start = Date()
            RunLoop.main.run(until: Date().addingTimeInterval(seconds))
            let wall = Date().timeIntervalSince(start)
            print(String(format: "scene %.1f%% CPU, %.0f fps", (processorTime() - from) / wall * 100, Double(scene.framesDrawn - frames) / wall))
            let t = processorTime()
            for _ in 0..<1000 { engine.tick(1); _ = engine.needsAttention; _ = BarStat.title([.pixels, .gems, .depth], engine: engine) }
            print(String(format: "closed: %.3f ms a second", (processorTime() - t)))
            return nil
        }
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
