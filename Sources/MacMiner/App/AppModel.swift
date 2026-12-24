import AppKit
import Observation
import ServiceManagement
import SpriteKit
import UniformTypeIdentifiers
import UserNotifications
import MacMinerCore

/// What the menu bar item shows next to the dwarf: any combination, in this order (none: the icon alone).
enum BarStat: String, CaseIterable, Identifiable {
    case pixels, gems, depth
    var id: String { rawValue }
    var label: String {
        switch self {
        case .pixels: "px/s"
        case .gems: "◆"
        case .depth: "m"
        }
    }
    var name: String {
        switch self {
        case .pixels: "Pixels per second"
        case .gems: "Gems"
        case .depth: "Depth in meters"
        }
    }

    /// The saved choice. Until 1.0.0 it was one of three modes, under the key "barMode".
    static func saved(in defaults: UserDefaults) -> Set<BarStat> {
        if let raw = defaults.stringArray(forKey: "barStats") { return Set(raw.compactMap(BarStat.init)) }
        switch defaults.string(forKey: "barMode") {
        case "icon": return []
        case "pixelsAndGems": return [.pixels, .gems]
        default: return [.pixels]
        }
    }

    /// The menu bar text and what VoiceOver says for it.
    @MainActor static func title(_ stats: Set<BarStat>, engine e: GameEngine) -> (text: String, spoken: String) {
        var text: [String] = [], spoken: [String] = []
        for stat in allCases where stats.contains(stat) {
            switch stat {
            case .pixels:
                let rate = NumberFormat.rate(e.pixelsPerSecond)
                text.append(e.isPaused ? "paused" : rate + "/s")
                spoken.append(e.isPaused ? "paused" : rate + " pixels per second")
            case .gems:
                text.append("◆ " + NumberFormat.short(e.state.gems))
                spoken.append(NumberFormat.short(e.state.gems) + " gems")
            case .depth:
                text.append("\(e.state.depth) m")
                spoken.append("\(e.state.depth) meters deep")
            }
        }
        return (text.joined(separator: "  "), spoken.joined(separator: ", "))
    }
}

enum BuyMode: String, CaseIterable, Identifiable {
    case one, ten, max
    var id: String { rawValue }
    var label: String {
        switch self {
        case .one: "×1"
        case .ten: "×10"
        case .max: "MAX"
        }
    }
}

/// What changed since the popover was last closed, shown when it opens again (companion game).
struct LookRecap: Equatable {
    let elapsed: Double
    let meters: Int
    let pixels: Big
    let gems: Big
    let contractsReady: Int
    let rebirthReady: Bool
    let purchasesWaiting: Int
    let aleReady: Bool
    let expeditionBack: Bool
    let shiftOver: Bool
    var choiceWaiting = false
    /// What the foreman picked meanwhile.
    var foreman: [String] = []
    /// What "Auto Spend best" did meanwhile (nil when it is off).
    let auto: SpendReport?
}

struct Toast: Identifiable, Equatable {
    enum Kind: Equatable { case gem(GemType), unlock, biome, vein, contract, relic(Relic), pip, page, find(Find), letter, info }
    let id = UUID()
    let kind: Kind
    let text: String
    /// A second, smaller line.
    var detail: String?
}

/// App state around the engine: timing, saves, settings, notifications.
@MainActor
@Observable
final class AppModel {
    let engine: GameEngine
    let store: SaveStore

    /// No save was found: somebody is here for the first time.
    @ObservationIgnored private(set) var isNewGame = false
    /// A snapshot of the dev tools: nobody plays by itself in it.
    @ObservationIgnored var isPreview = false
    var isPopoverOpen = false { didSet { popoverChanged() } }
    /// What the crew did while the app wasn't running, for the "Welcome back" card.
    var offlineReport: OfflineReport? { away.flatMap { $0.isWorthTelling ? $0 : nil } }
    /// Every absence since the player last looked, added up.
    private var away: OfflineReport?
    func wasAway(_ r: OfflineReport) { away = away?.joined(with: r) ?? r }
    func forgetAway() { away = nil }
    var recap: LookRecap?
    var toast: Toast?
    /// The card open over the scene, and the big news still to show (the first is on screen).
    var card: SceneCard?
    private(set) var moments: [Moment] = []
    /// The oath and the mountain picked in the Guild Hall for the next shaft.
    var nextOath: Oath?
    var nextMine = Mine.old
    /// Where the player is: the tab, the open building (nil: the overview) and the part of each building with more than
    /// one. Here and not in the views, so a card can lead to a panel and nothing is lost on the way back.
    var tab = PopoverTab.shop
    var villagePage: VillageView.Page?
    var hallPart = HallPart.rebirth
    var shardPart = ShardPart.tree
    var museumPart = MuseumPart.finds
    /// For the snapshots: the Journal picks its own part.
    var journalPart: JournalView.Part?
    /// Goes up when gems reach the counter: its icon jumps.
    private(set) var gemPulse = 0
    var buyMode: BuyMode = .one
    var loadError: String?

    var barStats: Set<BarStat> { didSet { defaults.set(barStats.map(\.rawValue).sorted(), forKey: "barStats"); onBarChange?() } }
    var quality: GraphicsQuality { didSet { defaults.set(quality.rawValue, forKey: "quality"); scene?.quality = quality } }
    var notifyRareGems: Bool { didSet { defaults.set(notifyRareGems, forKey: "notifyRare"); if notifyRareGems { requestNotifications() } } }
    /// "Auto Spend best": the engine plays by itself while the popover is closed.
    var autoSpend: Bool { didSet { defaults.set(autoSpend, forKey: "autoSpend"); autoReport = SpendReport(); onBarChange?() } }
    /// Brunilda makes the usual choices while the popover is closed, once she knows them.
    var foreman: Bool { didSet { defaults.set(foreman, forKey: "foreman"); foremanTook = []; onBarChange?() } }
    /// Brunilda and Pip around the notch, on the Macs that have one.
    var notch: Bool { didSet { defaults.set(notch, forKey: "notch"); onNotchChange?() } }
    var notchCounter: NotchCounter { didSet { defaults.set(notchCounter.rawValue, forKey: "notchCounter"); onBarChange?() } }
    /// The last answer of macOS, see `checkLogin()`: asking takes a call to another process, and the views read this all the time.
    private(set) var launchAtLogin = false

    /// Asks macOS away from the main thread, so the scene never waits. When the Settings open: it can change in System Settings too.
    func checkLogin() async {
        launchAtLogin = await Task.detached { SMAppService.mainApp.status == .enabled }.value
    }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            showToast(.info, "Launch at login unavailable: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// When the popover was last closed, with the counters to compare against.
    /// When the crew calls: the light in the menu bar and the sign beside Pip.
    @ObservationIgnored private(set) var lamp = Lamp(rested: Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "lampRested")))
    @ObservationIgnored private var wasLooking = false
    @ObservationIgnored private var lastLook: (date: Date, depth: Int, pixels: Big, gems: Big)?
    /// What "Auto Spend best" did since the popover was closed.
    @ObservationIgnored private var autoReport = SpendReport()
    @ObservationIgnored private var lastAuto = Date.distantPast
    /// What the foreman picked since the popover was closed.
    @ObservationIgnored private var foremanTook: [String] = []
    @ObservationIgnored private var recapTask: Task<Void, Never>?
    /// Shorter gaps get no summary.
    static let recapMinimum: Double = 10 * 60

    @ObservationIgnored var onBarChange: (() -> Void)?
    @ObservationIgnored var onNotchChange: (() -> Void)?
    @ObservationIgnored var onRequestClosePopover: (() -> Void)?
    @ObservationIgnored var onRequestOpenPopover: (() -> Void)?
    @ObservationIgnored private(set) var scene: MineScene?
    @ObservationIgnored private(set) var skView: SKView?
    /// Holds the scene's view, so that a stuck one can be replaced.
    @ObservationIgnored private let sceneHost = NSView(frame: NSRect(origin: .zero, size: MineScene.sceneSize))
    @ObservationIgnored private var watchdog = SceneWatchdog()
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var lastSave = Date()
    @ObservationIgnored private var lastRefresh = Date.distantPast
    @ObservationIgnored private var lastBar = Date.distantPast
    @ObservationIgnored private var lastNotification = Date.distantPast
    @ObservationIgnored private var toastTask: Task<Void, Never>?

    /// Only the packaged app plays the real game: a bare executable is a development build.
    static var isDevelopment: Bool { Bundle.main.bundleURL.pathExtension != "app" }

    init(store: SaveStore = .standard(development: AppModel.isDevelopment)) {
        self.store = store
        barStats = BarStat.saved(in: .standard)
        quality = GraphicsQuality(rawValue: UserDefaults.standard.string(forKey: "quality") ?? "") ?? .high
        notifyRareGems = UserDefaults.standard.object(forKey: "notifyRare") as? Bool ?? false

        autoSpend = UserDefaults.standard.bool(forKey: "autoSpend")
        foreman = UserDefaults.standard.bool(forKey: "foreman")
        notch = UserDefaults.standard.bool(forKey: "notch")
        notchCounter = NotchCounter(rawValue: UserDefaults.standard.string(forKey: "notchCounter") ?? "") ?? .depth

        var state = GameState()
        var error: String?
        switch store.load() {
        case .success(let s)?: state = s
        case .failure(let e)?:
            error = e.localizedDescription
            try? FileManager.default.copyItem(at: store.saveURL,
                                              to: store.directory.appendingPathComponent("save-unreadable-\(Int(Date().timeIntervalSince1970)).json"))
        case nil: isNewGame = true
        }
        engine = GameEngine(state: state)
        loadError = error
        if let error { showToast(.info, "Save file unreadable, starting a new game. (\(error))") }

        if let r = engine.applyOffline() { wasAway(r) }
        engine.addListener { [weak self] e in self?.handle(e) }
        turnPages()
        lastTick = Date()
        startTimer()
        Task { await checkLogin() }
    }

    // MARK: Company

    /// Something waits. "Auto Spend best" collects everything but the Rebirth, the choices and the pack of a work shift.
    private var isSomethingWaiting: Bool { autoSpend ? engine.canRebirth || engine.isShiftOver || engine.hasChoice : engine.needsAttention }

    /// Once a second with the menu bar item. The rest between two calls outlives the app.
    func updateLamp(looking: Bool) {
        let rested = lamp.rested
        lamp.update(waiting: isSomethingWaiting, shiftOver: engine.isShiftOver, onShift: engine.isOnShift, looking: looking, at: Date())
        if lamp.rested.timeIntervalSince(rested) > 60 || (looking && !wasLooking) { defaults.set(lamp.rested.timeIntervalSince1970, forKey: "lampRested") }
        wasLooking = looking
    }

    /// The sheets of the days, and what the crew wears for the season.
    private func turnPages() {
        engine.writeDays()
        PipArt.cap = engine.feasts.contains(.winter)
    }

    // MARK: Timing

    private func startTimer() {
        timer?.invalidate()
        let interval = isPopoverOpen ? 0.1 : 1.0
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = interval * 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let now = Date()
        let dt = now.timeIntervalSince(lastTick)
        lastTick = now
        if dt > 5 {
            // The Mac slept or the app was stalled: count it as offline time.
            engine.markSaved(now.addingTimeInterval(-dt))
            if let r = engine.applyOffline(now: now), !engine.isPaused { wasAway(r) }
        } else if dt > 0 {
            engine.tick(dt)
        }
        if autoSpend || foreman, !isPopoverOpen, !isPreview, now.timeIntervalSince(lastAuto) >= AutoSpend.interval {
            lastAuto = now
            // Choices first: a gift taken now already counts for the purchases.
            if foreman { foremanTook += engine.foremanRound() }
            if autoSpend { autoReport.merge(engine.autoSpend()) }
        }
        if now.timeIntervalSince(lastSave) >= 30 { save() }
        if isPopoverOpen { watchScene(now) }
        // The screen needs the numbers twice a second, the menu bar once.
        if isPopoverOpen, now.timeIntervalSince(lastRefresh) >= 0.45 {
            lastRefresh = now
            engine.refresh()
        }
        if now.timeIntervalSince(lastBar) >= 0.9 {
            lastBar = now
            onBarChange?()
        }
    }

    private func popoverChanged() {
        startTimer()
        skView?.isPaused = !isPopoverOpen
        card = nil
        engine.isWatched = isPopoverOpen
        engine.refresh()
        onBarChange?()
        if isPopoverOpen {
            engine.greetPip()
            scene?.snapCamera()
            watchdog.opened(at: Date())
        }
    }

    /// Called once the popover is on screen: the view was told to run before it had a window.
    func popoverShown() { restartScene() }

    private func watchScene(_ now: Date) {
        guard let scene, let window = skView?.window else { return }
        switch watchdog.check(frames: scene.framesDrawn, visible: window.occlusionState.contains(.visible), at: now) {
        case .none: break
        case .restart: restartScene()
        case .rebuild: rebuildScene()
        }
    }

    private func restartScene() {
        guard isPopoverOpen, let skView else { return }
        skView.isPaused = true
        skView.isPaused = false
        scene?.isPaused = false
    }

    /// A new view for the same scene.
    private func rebuildScene() {
        skView?.presentScene(nil)
        skView?.removeFromSuperview()
        skView = nil
        _ = makeSceneView()
    }

    // MARK: Companion

    /// Called when the popover closes.
    func markLooked() {
        let s = engine.state
        lastLook = (Date(), s.maxDepth, s.totalPixels, s.totalGems)
        forgetAway()
        recap = nil
        autoReport = SpendReport()
        foremanTook = []
    }

    /// Called when the popover opens: a short summary if it stayed closed for a while.
    func prepareRecap() {
        guard let look = lastLook, offlineReport == nil else { return }
        let elapsed = Date().timeIntervalSince(look.date)
        guard elapsed >= Self.recapMinimum else { return }
        let e = engine, s = e.state
        recap = LookRecap(elapsed: elapsed, meters: max(0, s.maxDepth - look.depth),
                          pixels: s.totalPixels - look.pixels, gems: s.totalGems - look.gems,
                          contractsReady: e.contractsReady, rebirthReady: e.canRebirth,
                          purchasesWaiting: e.spendPreview().purchases, aleReady: e.canDrinkAle,
                          expeditionBack: e.isExpeditionBack, shiftOver: e.isShiftOver, choiceWaiting: e.hasChoice,
                          auto: autoSpend ? autoReport : nil)
        recap?.foreman = foremanTook
        recapTask?.cancel()
        recapTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled else { return }
            self?.recap = nil
        }
    }

    /// "Spend best": one round of the automatic player, then says what it did.
    func spendBest() {
        let r = engine.autoSpend(byHand: true)
        recap = nil
        if r.purchases > 0 || r.rounds > 0 || r.expeditionsSent > 0 || r.contractsClaimed > 0 || r.expedition != nil || r.shift != nil {
            var parts: [String] = []
            if r.purchases > 0 {
                parts.append("Bought \(r.purchases): " + r.bought.prefix(2).map { $0.count > 1 ? "\($0.name) ×\($0.count)" : $0.name }.joined(separator: ", ")
                             + (r.bought.count > 2 ? "…" : ""))
            }
            if let loot = r.expedition { parts.append("Maggra's pack: +\(NumberFormat.short(loot.gems)) gems") }
            if let loot = r.shift { parts.append("Shift: +\(NumberFormat.short(loot.gems)) gems") }
            if r.contractsClaimed > 0 { parts.append("\(r.contractsClaimed) \(r.contractsClaimed == 1 ? "contract" : "contracts")") }
            if r.rounds > 0 { parts.append("ale poured") }
            if r.expeditionsSent > 0 { parts.append("Maggra sent") }
            showToast(.info, parts.joined(separator: " · "))
            save()
            onBarChange?()
        } else if let s = r.savingFor {
            showToast(.info, "Saving for \(s.name): \(NumberFormat.short(s.missing)) \(s.gems ? "gems" : "pixels") to go")
        } else {
            showToast(.info, "Nothing to buy yet")
        }
    }

    func togglePause() {
        engine.isPaused.toggle()
        onBarChange?()
    }

    // MARK: Scene

    func makeSceneView() -> NSView {
        if skView != nil { return sceneHost }
        let v = SKView(frame: NSRect(origin: .zero, size: MineScene.sceneSize))
        v.ignoresSiblingOrder = false
        v.focusRingType = .none
        v.allowsTransparency = false
        v.preferredFramesPerSecond = quality.framesPerSecond
        let s = scene ?? MineScene(engine: engine)
        s.quality = quality
        s.onGemsLanded = { [weak self] in self?.gemPulse += 1 }
        v.presentScene(s)
        v.isPaused = !isPopoverOpen
        v.autoresizingMask = [.width, .height]
        v.frame = sceneHost.bounds
        sceneHost.addSubview(v)
        s.isPaused = false
        scene = s
        skView = v
        return sceneHost
    }

    // MARK: Events

    private func handle(_ e: GameEvent) {
        switch e {
        case let .layerBroken(_, finds, _):
            guard let best = finds.max(by: { $0.type.rawValue < $1.type.rawValue }) else { return }
            let total = finds.reduce(Big.zero) { $0 + $1.value }
            let n = finds.count
            showToast(.gem(best.type), "\(best.type.name)\(n > 1 ? " ×\(n)" : "") found! +\(NumberFormat.short(total))")
            if best.type.isRare { notifyRare(best.type, value: total) }
        case let .unlocked(id):
            showToast(.unlock, "Unlocked: \(UpgradeSpec.spec(id).name)!")
        case let .biomeEntered(b):
            showToast(.biome, "Entering \(b.name)")
        case .veinStarted:
            showToast(.vein, "Gem vein! Chance ×\(Int(Balance.veinChanceMultiplier))")
        case let .dwarfJoined(d):
            showToast(.info, "\(d.name) joins the crew!")
        case let .contractCompleted(c):
            showToast(.contract, "Contract complete: \(c.title)")
        case let .hired(h):
            showToast(.info, "\(h.name) joins the Tavern!")
        case let .inlaid(i):
            showToast(.info, "\(i.gem.name) set in the pickaxe, grade \(i.grade)")
        case let .socketOpened(n):
            showToast(.unlock, "New socket in the pickaxe! (\(n) of \(Forge.maxSockets))")
        case .expeditionReturned:
            showToast(.info, "Maggra is back with a pack!")
            notifyExpedition()
        case let .shiftOver(s):
            showToast(.info, "Shift over! \(engine.finds(of: s)) rare gems for you")
            notifyShift(s)
        case let .expeditionClaimed(loot), let .shiftClaimed(loot):
            showToast(.gem(loot.found.keys.max { $0.rawValue < $1.rawValue } ?? .sapphire),
                      "\(Self.describe(loot)) · +\(NumberFormat.short(loot.gems))")
        case let .guardianFelled(g, depth, relic, loot):
            if let relic {
                moments.append(.relic(relic))
            } else {
                let ancient = Ancient.isAt(depth)
                showToast(.info, "\(engine.guardianName(at: depth) ?? g.name) felled!\(ancient ? "" : " " + Self.describe(loot))",
                          detail: ancient ? Self.describe(loot) : nil, seconds: ancient ? 5 : 2.6)
            }
        case .aleStarted:
            showToast(.info, "A round for everyone! Pixels ×\(Int(engine.aleStrength))")
        case .rebirthAvailable:
            showToast(.info, "Rebirth available in the Village!")
        case let .reborn(shards):
            moments.append(.shaft(number: engine.state.rebirths + 1, shards: shards))
        case let .oathKept(o, _, shards):
            moments.append(.oath(o, shards: shards))
        case let .stakeDriven(depth, shards):
            showToast(.biome, "A Guild stake at \(depth) m: +\(shards) Core Shards", detail: "Entering \(engine.biome.name)", seconds: 5)
        case let .tunnelChosen(t):
            showToast(.biome, t == .mainShaft ? "Straight down, then" : "Into the \(t.name)")
        case let .pathChosen(p):
            showToast(.unlock, "\(p.name): \(p.effect)")
        case let .giftTaken(g):
            showToast(.unlock, "\(g.name) is yours until the Rebirth")
        case let .weakSpotStruck(_, _, _, find):
            if let find { showToast(.gem(find.type), "\(find.type.name) shaken loose! +\(NumberFormat.short(find.value))") }
        case .pageFound where !engine.isOpen(.journal):
            // It waits in the Journal, which isn't open yet.
            break
        case let .pageFound(p):
            showToast(.page, "A page in the rubble: \(p.title)")
        case let .visitArrived(v):
            showToast(.info, v == .mole ? "Something knocks from below" : v == .grotto ? "The wall opens on a glowing cave" : "There is a light, far away")
        case .visitEnded:
            if card == .visit { card = nil }
        case let .visitAccepted(v, loot):
            if let loot, let best = loot.found.keys.max(by: { $0.rawValue < $1.rawValue }) { showToast(.gem(best), Self.describe(loot) + " for the collection") }
            if v == .stranger { showToast(.info, "It waved back. Then it went out.") }
        case let .comboFound(c):
            showToast(.unlock, "\(c.name)! Two gifts that get along", detail: c.effect, seconds: 6)
        case let .masteryChosen(m):
            showToast(.unlock, "The crew studies: \(m.name)")
        case let .tradeChosen(t):
            let pairs = engine.pairs(with: t)
            showToast(.unlock, "\(Dwarf.crew[t.dwarf].name) is the \(t.name)", detail: pairs.first.map { "\($0.name): \($0.effect)" }, seconds: pairs.isEmpty ? 2.6 : 5)
        case let .findAdded(f, completed):
            if completed { moments.append(.collection(f.set)) }
            else { showToast(.find(f), engine.copies(f) > 1 ? "Another \(f.name.lowercased()) for the Museum" : "For the Museum: \(f.name)") }
        case let .promoted(r):
            moments.append(.rank(r))
        case .letterArrived:
            showToast(.letter, "A letter from Maggra")
        case let .mapFound(p):
            showToast(.letter, "Maggra brought a map: \(p.name)", detail: p.prize, seconds: 5)
        case let .placeExplored(p):
            showToast(.letter, "\(p.name) found", detail: p.prize, seconds: 5)
        case .trialStarted:
            card = nil
            scene?.snapCamera()
        case let .trialOver(t, depth, record, medals, shards):
            if card == .trial { card = nil }
            scene?.snapCamera()
            moments.append(.trial(t, depth: depth, record: record, medals: medals, shards: shards))
        case let .pipGrew(level):
            let plumage = Plumage.allCases[level]
            showToast(.pip, "\(engine.state.pipName): \(engine.pipTitle.lowercased())", detail: "New plumage in Settings: \(plumage.name)", seconds: 5)
        default:
            break
        }
    }

    func showToast(_ kind: Toast.Kind, _ text: String, detail: String? = nil, seconds: Double = 2.6) {
        // Good news with two lines stays readable for its whole time.
        if toast?.detail != nil, detail == nil { return }
        // Common gems don't cover a more important toast that's still visible.
        if case .gem(let g) = kind, !g.isRare, let current = toast, !current.kind.isGem { return }
        toast = Toast(kind: kind, text: text, detail: detail)
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    // MARK: Shop

    func claim(_ contractID: Int) {
        if engine.claimContract(contractID) { onBarChange?() }
    }

    func purchaseCount(_ id: UpgradeID) -> Int {
        switch buyMode {
        case .one: 1
        case .ten: 10
        case .max: max(1, engine.maxAffordable(id))
        }
    }

    func buy(_ id: UpgradeID) {
        if engine.buy(id, count: purchaseCount(id)) { onBarChange?() }
    }

    // MARK: Saves

    func save() {
        lastSave = Date()
        turnPages()
        engine.markSaved(lastSave)
        do {
            try store.save(engine.state)
        } catch {
            showToast(.info, "Save failed: \(error.localizedDescription)")
        }
    }

    func exportSave() {
        onRequestClosePopover?()
        NSApp.activate()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "MacMiner-\(f.string(from: Date())).json"
        panel.title = "Export save"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SaveCodec.encode(engine.state).write(to: url, options: .atomic)
        } catch {
            alert("Export failed", error.localizedDescription)
        }
    }

    func importSave() {
        onRequestClosePopover?()
        NSApp.activate()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.title = "Import save"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            alert("Couldn't read the file", url.lastPathComponent)
            return
        }
        switch SaveCodec.decode(data) {
        case .failure(let e):
            alert("Invalid save file", e.localizedDescription)
        case .success(let file):
            let cur = engine.state, new = file.state
            let df = DateFormatter()
            df.dateStyle = .medium
            df.timeStyle = .short
            func line(_ s: GameState) -> String {
                "\(s.depth) m · \(NumberFormat.short(s.gems)) gems · \(NumberFormat.short(s.totalPixels)) pixels · \(NumberFormat.duration(s.playTime)) played"
            }
            let text = """
            Current:  \(line(cur))
            File:        \(line(new))
            Saved on \(df.string(from: file.savedAt)).

            Your current game will be replaced. A backup copy is saved in \
            Application Support/\(store.directory.lastPathComponent)/backups.
            """
            let a = NSAlert()
            a.messageText = "Import this save?"
            a.informativeText = text
            a.addButton(withTitle: "Import")
            a.addButton(withTitle: "Cancel")
            guard a.runModal() == .alertFirstButtonReturn else { return }
            do {
                try store.backup(cur, reason: "before-import")
            } catch {
                alert("Backup failed", "Import canceled: \(error.localizedDescription)")
                return
            }
            engine.replaceState(new)
            engine.markSaved(Date())
            forgetAway()
            scene?.snapCamera()
            save()
            showToast(.info, "Save imported")
        }
    }

    func resetGame() {
        onRequestClosePopover?()
        NSApp.activate()
        let a = NSAlert()
        a.messageText = "Start over from scratch?"
        a.informativeText = "Depth, gems and upgrades will be reset. A backup copy is saved in Application Support/\(store.directory.lastPathComponent)/backups."
        a.alertStyle = .warning
        a.addButton(withTitle: "Start over")
        a.addButton(withTitle: "Cancel")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        do {
            try store.backup(engine.state, reason: "before-reset")
        } catch {
            alert("Backup failed", "Reset canceled: \(error.localizedDescription)")
            return
        }
        engine.replaceState(GameState())
        forgetAway()
        scene?.snapCamera()
        save()
    }

    /// Rebirth: confirmation, backup, then the new run.
    func rebirth() {
        guard engine.canRebirth else { return }
        let shards = engine.shardsOnOffer
        onRequestClosePopover?()
        NSApp.activate()
        let a = NSAlert()
        let oath = nextOath.flatMap { engine.openOaths.contains($0) && engine.areOathsOpen ? $0 : nil }
        let mine = engine.areMinesOpen ? nextMine : .old
        a.messageText = "Rebirth for \(shards) Core Shards?"
        a.informativeText = """
            The crew opens a new shaft and starts again from \(engine.rebirthStartDepth) m. \
            Depth, pixels, gems, upgrades and contracts reset. \
            You keep the shards (+\(Int(Rebirth.passivePerShard * 100) * shards)% pixels and gems for good), \
            the shard tree, the gem collection and the records. A backup is saved first.
            """ + (mine == .old ? "" : "\n\nThe new shaft opens at \(mine.name). \(mine.rule).") + (oath.map { "\n\nOath of the new shaft, \($0.name): \($0.rule) until \($0.goal(seals: engine.seals($0))) m." } ?? "")
        a.addButton(withTitle: "Rebirth")
        a.addButton(withTitle: "Cancel")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        do {
            try store.backup(engine.state, reason: "before-rebirth")
        } catch {
            alert("Backup failed", "Rebirth canceled: \(error.localizedDescription)")
            return
        }
        engine.rebirth(oath: oath, mine: mine)
        nextOath = nil
        card = nil
        scene?.snapCamera()
        save()
        onBarChange?()
        // The new shaft is worth a look.
        onRequestOpenPopover?()
    }

    // MARK: Choices and moments

    func choose(_ t: Tunnel) { if engine.choose(t) { settled() } }
    func choose(_ p: ToolPath) { if engine.choose(p) { settled() } }
    func choose(_ g: Gift) { if engine.choose(g) { settled() } }

    func give(_ o: CrewOrder) {
        engine.give(o)
        card = nil
        save()
        onBarChange?()
    }

    func choose(_ t: Trade) { if engine.choose(t) { settled() } }
    func answer(_ option: Int) { if engine.answerLetter(option) { settled() } }
    func choose(_ m: Mastery) { if engine.choose(m) { settled() } }

    /// Opens a building of the Village, on the part asked for.
    func visit(_ page: VillageView.Page) {
        (card, tab, villagePage) = (nil, .stats, page)
    }

    func start(_ t: Trial) {
        if engine.start(t) { card = engine.giftOffer != nil ? .gift : nil; save(); onBarChange?() }
    }

    func endTrial() {
        if engine.endTrial() != nil { save(); onBarChange?() }
    }

    /// One choice made: the next one opens if it was waiting behind it.
    private func settled() {
        card = engine.giftOffer != nil ? .gift : engine.pathToChoose.map(SceneCard.road)
        save()
        onBarChange?()
    }

    func acceptVisit() {
        engine.acceptVisit()
        card = nil
        save()
        onBarChange?()
    }

    func nextMoment() { if !moments.isEmpty { moments.removeFirst() } }
    /// Snapshots only.
    func rehearse(_ m: Moment) { moments = [m] }

    func train(_ d: Dwarf) {
        if engine.train(d) { onBarChange?() }
    }

    func hire(_ h: Hire) {
        if engine.hire(h) { save(); onBarChange?() }
    }

    func inlay(_ gem: GemType, socket: Int) {
        if engine.inlay(gem, socket: socket) { save(); onBarChange?() }
    }

    func emptySocket(_ socket: Int) {
        if engine.emptySocket(socket) { save(); onBarChange?() }
    }

    func startExpedition(_ x: Expedition) {
        if engine.startExpedition(x) { save() }
    }

    func claimExpedition() {
        if engine.claimExpedition() != nil { save(); onBarChange?() }
    }

    func startShift(_ s: WorkShift) {
        if engine.startShift(s) { save(); onBarChange?() }
    }

    func endShift() {
        engine.endShift()
        save()
        onBarChange?()
    }

    /// "Sapphire ×3, Diamond" for toasts.
    static func describe(_ loot: ExpeditionLoot) -> String {
        GemType.allCases.reversed().compactMap { g in loot.found[g].map { $0 > 1 ? "\(g.name) ×\($0)" : g.name } }.joined(separator: ", ")
    }

    func drinkAle() {
        if engine.drinkAle() { onBarChange?() }
    }

    func followMap() {
        if engine.followMap() { save() }
    }

    func swapFinds(for f: Find) {
        if engine.swapFinds(for: f) { save() }
    }

    func buyMastery(_ node: MasteryNode) {
        if engine.buy(node) { save(); onBarChange?() }
    }

    func buyShard(_ node: ShardNode) {
        if engine.buy(node) { save(); onBarChange?() }
    }

    func revealBackups() {
        try? FileManager.default.createDirectory(at: store.backupDirectory, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([store.backupDirectory])
    }

    private func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    // MARK: Notifications (silent)

    private var canNotify: Bool { Bundle.main.bundleIdentifier != nil }

    private func requestNotifications() {
        guard canNotify else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }

    /// Maggra is back: worth a notification when the popover is closed (same setting as rare gems).
    private func notifyExpedition() {
        guard notifyRareGems, canNotify, !isPopoverOpen, !autoSpend else { return }
        let c = UNMutableNotificationContent()
        c.title = "Maggra is back!"
        c.body = "Her pack of rare gems is waiting in the Village."
        c.sound = nil
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    /// The end of a shift is what the player is waiting for: sent also with "Auto Spend best" on.
    private func notifyShift(_ s: WorkShift) {
        guard notifyRareGems, canNotify, !isPopoverOpen else { return }
        let c = UNMutableNotificationContent()
        c.title = "Shift over!"
        c.body = "\(s.minutes) minutes done. The crew has \(engine.finds(of: s)) rare gems for you."
        c.sound = nil
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }

    private func notifyRare(_ g: GemType, value: Big) {
        guard notifyRareGems, canNotify, !isPopoverOpen, Date().timeIntervalSince(lastNotification) > 600 else { return }
        lastNotification = Date()
        let c = UNMutableNotificationContent()
        c.title = "\(g.name) found!"
        c.body = "+\(NumberFormat.short(value)) gems at \(engine.state.depth) m. The crew celebrates."
        c.sound = nil
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}

extension Toast.Kind {
    var isGem: Bool { if case .gem = self { true } else { false } }
}
