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
        state.purchases = intArg("--purchases", state.levels.values.reduce(0, +))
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
        // --days N: the sheets of the last N days; --tales N: parts of stories heard, --told: none ready.
        for i in (0..<intArg("--days", 0)).reversed() {
            let k = JournalKind.allCases, a = k[i * 7 % k.count], b = k[(i * 5 + 3) % k.count]
            let what: [JournalKind: String] = [.guardian: "Lava Wyrm", .ancient: "Ancient Warden", .relic: Relic.allCases[i % 15].name, .find: Find.allCases[i % 20].name, .firstGem: "Ruby", .biome: "Crystal Caverns",
                                               .tunnel: Tunnel.river.name, .road: "Heavy Hands", .gift: "Snowball", .hire: "Maggra", .dwarf: "Ilsa", .oath: Oath.oldWay.name, .mole: "3 rubies", .combo: "Avalanche",
                                               .trade: "Drummer", .rank: "Master", .trial: Trial.stair.name, .mine: Mine.frozen.name]
            state.late.days.append(DayPage(day: Int(Date().timeIntervalSince1970 / 86400) - i, depth: 1240 - i * 9, shifts: i % 4, notes: a == b ? [.init(kind: a, what: what[a])] : [.init(kind: a, what: what[a]), .init(kind: b, what: what[b], count: 1 + i % 3)]))
        }
        for i in 0..<intArg("--tales", 0) { state.late.tales[Tale.allCases[i / Tale.parts], default: 0] += 1 }
        if args.contains("--told") { state.late.taleDay = Int(Date().timeIntervalSince1970 / 86400) }
        PipArt.cap = word("--feast") == "winter"
        if let i = args.firstIndex(of: "--plumage"), i + 1 < args.count { state.plumage = Plumage(rawValue: args[i + 1]) ?? .canary }

        // --late: a game of some weeks, with something in every new corner. The flags below it change one thing each.
        if args.contains("--late") {
            state.late.combos = [.avalanche, .motherLode, .shatter, .bootCamp, .treasureMap, .fireworks, .liquidGold]
            for (i, f) in Find.allCases.enumerated() where i % 3 != 2 || i < 8 { state.late.finds[f] = 1 + i % 3 }
            state.late.trades = [0: .drummer, 1: .breaker]
            state.late.ancients = 12
            state.lode = 14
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

        // --fresh SEC: what somebody new finds after SEC seconds, in place of everything above.
        if let i = args.firstIndex(of: "--fresh"), i + 1 < args.count { state = newcomer(after: Double(args[i + 1]) ?? 0) }

        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let engine = GameEngine(state: state)

        if args.contains("--menu-bar") {
            menuBar(output: output)
            return
        }
        // --notch closed|tucked|open: the mine around the notch, on a gray menu bar. With --bench SEC, live on the screen.
        if let mode = word("--notch") {
            if let seconds = word("--bench").flatMap(Double.init) { benchNotch(state, seconds: seconds, open: mode == "open") }
            else { notch(mode, state: state, counter: word("--counter").flatMap(NotchCounter.init) ?? .depth, gem: args.contains("--cheer") ? .emerald : nil, act: word("--play").flatMap(NotchAct.init), frames: max(1, intArg("--frames", 1)), output: output) }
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
        if args.contains("--den-sheet") {
            let rep = NSBitmapImageRep(cgImage: denSheet(state).cgImage(scale: 4))
            try? rep.representation(using: .png, properties: [:])?.write(to: output)
            return
        }
        if args.contains("--keep-sheet") {
            try? NSBitmapImageRep(cgImage: keepSheet(state).cgImage(scale: 4)).representation(using: .png, properties: [:])?.write(to: output)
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
            model.isPreview = true
            model.engine.replaceState(state)
            // Whatever an earlier run left in the temporary folder is no news.
            model.forgetAway()
            // --away HOURS: the "Welcome back" card, in two absences as on a Mac that wakes up by itself.
            if let hours = word("--away").flatMap(Double.init) {
                for part in [0.98, 0.02] {
                    model.engine.markSaved(Date(timeIntervalSinceNow: -hours * 3600 * part))
                    if let r = model.engine.applyOffline() { model.wasAway(r) }
                }
            }
            // The model dresses Pip for today; an image is for all year.
            PipArt.cap = word("--feast") == "winter"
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
            model.journalPart = word("--part").flatMap(JournalView.Part.init)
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

    /// A new game played for a while by somebody who clicks the rock for a minute and buys what the Shop calls the best every four seconds,
    /// but claims, chooses and trains nothing.
    private static func newcomer(after seconds: Double) -> GameState {
        let e = GameEngine(state: GameState(seed: 4242))
        for step in 1..<max(2, Int(seconds * 10)) {
            e.tick(0.1)
            if step < 600, step % 10 == 0 { e.manualHit() }
            if step % 40 == 0 { for c in [Currency.pixels, .gems] { if let id = e.bestBuy(in: c), e.canAfford(id) { e.buy(id) } } }
        }
        return e.state
    }

    /// `--popover --bench SEC [--clicks N]`: processor time of the whole window, live, off the screen, with N clicks a second on the rock;
    /// and how long the main thread was held up at a time (over 16 ms the scene drops a frame).
    private static func benchWindow(_ model: AppModel, seconds: Double) {
        model.isPopoverOpen = true
        let view = NSHostingView(rootView: PopoverView(model: model))
        view.frame = NSRect(origin: .zero, size: view.fittingSize)
        let win = NSWindow(contentRect: view.frame.offsetBy(dx: -2000, dy: -2000), styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = view
        win.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(3))
        let args = CommandLine.arguments
        let clicks = args.firstIndex(of: "--clicks").flatMap { $0 + 1 < args.count ? Double(args[$0 + 1]) : nil } ?? 0
        if clicks > 0 {
            RunLoop.main.add(Timer(timeInterval: 1 / clicks, repeats: true) { _ in MainActor.assumeIsolated { model.engine.manualHit() } }, forMode: .common)
        }
        let from = processorTime(), start = Date(), frames = model.scene?.framesDrawn ?? 0
        // One turn of the run loop at a time: a long one is a stall.
        var turns: [Double] = [], woke = 0.0
        let observer = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity([.afterWaiting, .beforeWaiting]).rawValue, true, 1_000_000_000) { _, what in
            let now = CACurrentMediaTime()
            if what == .afterWaiting { woke = now } else if woke > 0 { turns.append((now - woke) * 1000); woke = 0 }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes)
        let wall = Date().timeIntervalSince(start)
        turns.sort()
        print(String(format: "window, %@: %.1f%% CPU, %.0f fps; main thread: longest %.1f ms, 99%% under %.1f ms, %d over 8 ms, %d over 16 ms",
                     model.villagePage?.rawValue ?? model.tab.rawValue, (processorTime() - from) / wall * 100,
                     Double((model.scene?.framesDrawn ?? 0) - frames) / wall, turns.last ?? 0, turns.isEmpty ? 0 : turns[turns.count * 99 / 100],
                     turns.filter { $0 > 8 }.count, turns.filter { $0 > 16 }.count))
    }

    private static func notch(_ mode: String, state: GameState, counter: NotchCounter, gem: GemType?, act: NotchAct?, frames: Int, output: URL) {
        let e = GameEngine(state: state), v = NotchView(notch: NSSize(width: 220, height: 38)), size = NSSize(width: 520, height: mode == "open" ? 262 : 60)
        let root = NSBox(frame: NSRect(origin: .zero, size: size))
        root.boxType = .custom
        root.borderWidth = 0
        root.contentViewMargins = .zero
        root.fillColor = NSColor(white: 0.55, alpha: 1)
        v.show(counter: counter, depth: e.state.depth, layer: e.layerProgress, oil: e.isOnShift ? 1 - e.shiftProgress : nil)
        let s = mode == "open" ? v.openFrameSize : v.closedSize
        v.frame = NSRect(x: size.width / 2 - v.notch.width / 2 - v.notchX(in: s.width), y: size.height - s.height, width: s.width, height: s.height)
        root.contentView?.addSubview(v)
        let win = NSWindow(contentRect: root.frame, styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = root
        v.dress(tier: PickaxeTier.at(level: e.level(.pickaxe)), look: e.state.late.look, plumage: e.state.plumage, asleep: e.isOnShift, resting: false, calm: act == nil)
        v.furnish(e)
        v.show(news: NotchNews.now(e, lit: !CommandLine.arguments.contains("--quiet")))
        if let gem { v.cheer(gem) }
        if let i = CommandLine.arguments.firstIndex(of: "--stroke").flatMap({ Int(CommandLine.arguments[$0 + 1]) }) { v.hold(stroke: min(max(0, i), NotchView.strokeFrames - 1)) }
        let args = CommandLine.arguments, feast = args.firstIndex(of: "--feast").map { args[$0 + 1] }
        let den = DenState(e, feasts: feast.map { [Feast(rawValue: $0) ?? .winter] } ?? [])
        v.den.calm = true
        v.den.show(den)
        let news = NotchNews.now(e, lit: !CommandLine.arguments.contains("--quiet"), inside: true)
        v.say(NotchCaption.text(e, den, news), ready: news != nil)
        if CommandLine.arguments.contains("--read"), let p = e.state.late.days.last {
            v.den.read(p, bird: e.state.pipName)
            v.say(NotchCaption.hint(.sheet, e, hour: Ambience.hour), ready: false)
        }
        v.setTucked(mode == "tucked", animated: false)
        v.setOpen(mode == "open", animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        // --play ACT --frames N: the scene as it moves, 0.5 s apart, one under the other. The window is off the screen.
        if let act {
            win.setFrameOrigin(NSPoint(x: -4000, y: 0))
            win.orderFrontRegardless()
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
            v.perform(act, biome: e.biome)
        }
        let rows = act == nil ? 1 : frames, w = Int(size.width * 2), h = Int(size.height * 2)
        guard let sheet = CGContext(data: nil, width: w, height: h * rows, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
        for i in 0..<rows {
            guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
            rep.size = size
            if act == nil {
                root.cacheDisplay(in: root.bounds, to: rep)
            } else if let c = NSGraphicsContext(bitmapImageRep: rep)?.cgContext, let moving = v.layer?.presentation() {
                RunLoop.main.run(until: Date().addingTimeInterval(0.5))
                c.setFillColor(CGColor(gray: 0.55, alpha: 1))
                c.fill(CGRect(origin: .zero, size: size))
                c.translateBy(x: v.frame.minX, y: size.height)
                c.scaleBy(x: 1, y: -1)
                (v.layer?.presentation() ?? moving).render(in: c)
            }
            if let image = rep.cgImage { sheet.draw(image, in: CGRect(x: 0, y: h * (rows - 1 - i), width: w, height: h)) }
        }
        guard let image = sheet.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: output)
    }

    /// The room of the den, and everybody in every stance.
    private static func denSheet(_ state: GameState) -> PixelImage {
        let e = GameEngine(state: state)
        var c = PixelCanvas(width: 6 * 46, height: DenArt.height + 5 * 46)
        c.clear(RGBA(0x2A2D3A))
        c.blit(DenArt.room(e.biome, hour: Ambience.hour, finds: Find.allCases.filter { e.copies($0) > 0 }.suffix(DenArt.places)), 0, 0)
        for i in 0..<3 { c.blit(DenArt.fire(i, high: i == 2), 194 + i * 27, 40) }
        for (i, l) in [(12, true), (6, true), (0, true), (12, false), (0, false)].enumerated() {
            c.blit(NotchArt.lantern(level: l.0, lit: l.1), 196 + i * 12, 4); c.blit(NotchArt.lantern(level: l.0, lit: l.1, small: true), 196 + i * 12, 22)
        }
        for who in 0..<5 {
            let held: MinerArt.Held = [.mug, .sausage, .gem, .book, .pack][who]
            for (i, img) in [MinerArt.figure(who), MinerArt.figure(who, .walk(0), holding: who == 4 ? .pack : .nothing), MinerArt.figure(who, .walk(1)), MinerArt.figure(who, .sit, holding: held, blink: true),
                             MinerArt.figure(who, .stretch), MinerArt.figure(who, .sit, holding: .sip)].enumerated() { c.blit(img, i * 46 + 1, DenArt.height + who * 46 + 1) }
        }
        return c.image
    }

    /// `--keep-sheet`: the den with everything in it, by feast and trophy, and a drawing for every kind of day.
    private static func keepSheet(_ state: GameState) -> PixelImage {
        let e = GameEngine(state: state), kinds = JournalKind.allCases
        var c = PixelCanvas(width: 6 * 76, height: 2 * (DenArt.height + 4) + (kinds.count + 5) / 6 * 50 + 30)
        c.clear(RGBA(0x2A2D3A))
        for (i, f) in Feast.allCases.enumerated() {
            let keeps = DenArt.Keeps(things: i == 3 ? [] : Keepsake.allCases, rebirths: 23, trophy: Guardian.allCases[i], feasts: [f], gems: [.quartz, .ruby, .emerald])
            c.blit(DenArt.room(e.biome, hour: i == 2 ? 2 : 12, finds: Array(Find.allCases.prefix(i * 3)), keeps: keeps), i % 2 * (DenArt.width + 4), i / 2 * (DenArt.height + 4))
        }
        let what: [JournalKind: String] = [.guardian: "Lava Wyrm", .ancient: "Ancient Crystal Golem", .relic: Relic.allCases[3].name, .find: Find.allCases[5].name, .firstGem: "Ruby"]
        for (i, k) in kinds.enumerated() {
            c.blit(DayArt.drawing(DayPage(day: 20_000 + i, depth: 340, shifts: 1, notes: [.init(kind: k, what: what[k])])), i % 6 * 76 + 1, 2 * (DenArt.height + 4) + i / 6 * 50)
        }
        PipArt.cap = true
        for (i, p) in PipArt.Pose.allCases.enumerated() { c.blit(PipArt.image(.canary, p), i * 28 + 1, c.height - 28) }
        c.blit(NotchArt.sheet, 230, c.height - 20); c.blit(NotchArt.story, 245, c.height - 20)
        return c.image
    }

    /// `--notch open --bench SEC`: the real panel on the screen, off, closed and open in turn (`closed`: without the last); processor time of
    /// the app and of WindowServer, which draws the sprites. Other apps move the second number: compare the rounds.
    private static func benchNotch(_ state: GameState, seconds: Double, open: Bool) {
        let model = AppModel(store: SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("macminer-snap")))
        model.engine.replaceState(state)
        let before = model.notch
        model.notch = true
        guard NotchController.notch() != nil else { print("no notch on this Mac"); return }
        func pump(_ s: Double) {
            let until = Date().addingTimeInterval(s)
            while let left = Optional(until.timeIntervalSinceNow), left > 0 {
                if let ev = NSApp.nextEvent(matching: .any, until: until, inMode: .default, dequeue: true) { NSApp.sendEvent(ev) }
            }
        }
        let c = NotchController(model: model)
        model.onBarChange = { c.update() }
        for round in 1...(open ? 3 : 2) {
            for mode in open ? ["off", "closed", "open"] : ["off", "closed"] {
                model.notch = mode != "off"
                c.rebuild()
                pump(0.4)
                if mode == "open" { c.open(); c.holdOpen = true; pump(0.8) }
                let from = processorTime(), server = windowServerTime(), start = Date(), frames = model.scene?.framesDrawn ?? 0
                pump(seconds)
                let wall = Date().timeIntervalSince(start)
                print(String(format: "round %d %@: app %.2f%%, WindowServer %.1f%%, scene %.0f fps, panel %@", round, mode.padding(toLength: 6, withPad: " ", startingAt: 0),
                             (processorTime() - from) / wall * 100, (windowServerTime() - server) / wall * 100,
                             Double((model.scene?.framesDrawn ?? 0) - frames) / wall, c.panelReport))
                fflush(stdout)
                c.holdOpen = false
                c.close(animated: false)
            }
        }
        model.notch = before
    }

    private static func windowServerTime() -> Double {
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: "/bin/ps")
        p.arguments = ["-Axo", "cputime,comm"]
        p.standardOutput = out
        try? p.run()
        let text = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        guard let time = text.split(separator: "\n").first(where: { $0.contains("WindowServer") })?.split(separator: " ").first else { return 0 }
        return time.split(separator: ":").reduce(0) { $0 * 60 + (Double($1.replacingOccurrences(of: ",", with: ".")) ?? 0) }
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
