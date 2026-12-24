import Foundation
import Observation

public enum GameEvent: Sendable {
    case layerBroken(depth: Int, finds: [GemFind], pixels: Big)
    /// Many layers broken at once (strong dynamite, very high DPS): gems are estimated.
    case bulkLayers(count: Int, pixels: Big, gems: Big)
    case manualHit(damage: Big)
    case explosion
    case veinStarted
    case veinEnded
    case unlocked(UpgradeID)
    case biomeEntered(Biome)
    case purchased(UpgradeID, count: Int)
    case dwarfJoined(Dwarf)
    case contractCompleted(Contract)
    case contractClaimed(Contract, pixels: Big, gems: Big)
    case reborn(shards: Int)
    /// The run just reached the Rebirth depth.
    case rebirthAvailable
    case shardNodeBought(ShardNode)
    case dwarfTrained(Dwarf)
    case hired(Hire)
    case aleStarted
    case aleEnded
    case inlaid(Inlay)
    case socketOpened(count: Int)
    case expeditionStarted(Expedition)
    case expeditionReturned
    case expeditionClaimed(ExpeditionLoot)
    case shiftStarted(WorkShift)
    case shiftOver(WorkShift)
    case shiftClaimed(ExpeditionLoot)
    /// `relic` only the first time.
    case tunnelChosen(Tunnel)
    case pathChosen(ToolPath)
    case giftTaken(Gift)
    case weakSpotStruck(column: Int, streak: Int, damage: Big, find: GemFind?)
    case oathKept(Oath, seals: Int, shards: Int)
    /// A biome border below 2,000 m, reached for the first time.
    case stakeDriven(depth: Int, shards: Int)
    case pageFound(LostPage)
    case visitArrived(Visit)
    case visitEnded(Visit)
    case visitAccepted(Visit, loot: ExpeditionLoot?)
    /// The friendship reached a new level.
    case pipGrew(level: Int)
    case pipPetted
    case guardianFelled(Guardian, depth: Int, relic: Relic?, loot: ExpeditionLoot)
    case comboFound(GiftCombo)
    case masteryChosen(Mastery)
    case tradeChosen(Trade)
    case findAdded(Find, completed: Bool)
    case promoted(GuildRank)
    case letterArrived
    case mapFound(Place)
    case placeExplored(Place)
    case trialStarted(Trial)
    case trialOver(Trial, depth: Int, record: Bool, medals: Int, shards: Int)
}

public struct OfflineReport: Sendable, Equatable {
    public let elapsed: Double
    public let credited: Double
    public let capped: Bool
    public let pixels: Big
    public let gems: Big
    public let layers: Int

    public init(elapsed: Double, credited: Double, capped: Bool, pixels: Big, gems: Big, layers: Int) {
        (self.elapsed, self.credited, self.capped, self.pixels, self.gems, self.layers) = (elapsed, credited, capped, pixels, gems, layers)
    }

    /// Two absences nobody has looked in between: a sleeping Mac wakes up by itself every quarter of an hour, all night long.
    public func joined(with next: OfflineReport) -> OfflineReport {
        OfflineReport(elapsed: elapsed + next.elapsed, credited: credited + next.credited, capped: capped || next.capped,
                      pixels: pixels + next.pixels, gems: gems + next.gems, layers: layers + next.layers)
    }

    /// A short absence in which no layer broke is no news.
    public var isWorthTelling: Bool { elapsed > (layers > 0 ? 1 : 10) * Balance.offlineReportThreshold }
}

/// The game engine: pure simulation, no UI dependencies.
@MainActor
@Observable
public final class GameEngine {
    /// The game. It changes at every tick, far more often than a screen needs: whoever observes it hears of the ticks
    /// only at `refresh()`, and at once of everything else (purchases, choices, clicks).
    @ObservationIgnored public internal(set) var state: GameState {
        _read {
            _ = revision
            yield game
        }
        _modify {
            yield &game
            if !isTicking { revision &+= 1 }
        }
    }
    @ObservationIgnored private var game: GameState
    @ObservationIgnored private var isTicking = false
    @ObservationIgnored private var nextRankCheck = 0.0
    private var revision = 0
    /// Goes up at every tick while the player is looking: for the few things that move all the time.
    public private(set) var beat = 0
    public var isPaused = false

    /// Tells the observers what the last ticks changed.
    public func refresh() { revision &+= 1 }

    @ObservationIgnored private var listeners: [UUID: @MainActor (GameEvent) -> Void] = [:]

    public init(state: GameState) {
        game = state
        refillContracts()
    }

    // MARK: Events

    /// The player is looking: weak spots turn up. None of this is saved.
    public var isWatched = false
    public internal(set) var weakSpot: WeakSpot?
    /// Weak spots hit in a row.
    public internal(set) var streak = 0
    var nextSpotIn = 5.0
    var spotSerial = 0

    @discardableResult
    public func addListener(_ handler: @escaping @MainActor (GameEvent) -> Void) -> UUID {
        let id = UUID()
        listeners[id] = handler
        return id
    }

    public func removeListener(_ id: UUID) { listeners[id] = nil }

    /// The clock of the journal and of Pip's days; tests set their own.
    @ObservationIgnored public var now: () -> Date = { Date() }

    func emit(_ e: GameEvent) {
        write(e)
        for l in listeners.values { l(e) }
    }

    // MARK: Derived values

    public func level(_ id: UpgradeID) -> Int { state.level(id) }

    public func shardLevel(_ node: ShardNode) -> Int { state.shardLevel(node) }
    /// The level that counts in this run: The Old Way switches the tree off.
    func shardEffect(_ node: ShardNode) -> Int { shardsWork ? state.shardLevel(node) : 0 }

    /// Rebirth passive bonus to pixels and gems: +5% per shard ever earned.
    public var shardBonus: Big { shardsWork ? Big(1 + Rebirth.passivePerShard * Double(state.lifetimeShards)) : .one }
    /// Ancestral Pick: ×1.25 damage per level, compounding: it keeps the shafts getting deeper (workbook §5d).
    public var shardDamageMultiplier: Big { Rebirth.pickMultiplier(level: shardEffect(.ancestralPick)) }
    /// Guild Discount: −5% upgrade costs per level.
    public var costFactor: Double { (1 - 0.05 * Double(shardEffect(.guildDiscount))) * (has(.haggler) ? 0.9 : 1)
        * (has(.bulkDiscount) ? 1 - 0.01 * Double(state.gifts.count) : 1) * (has(.quartermaster) ? 0.94 : 1) * trialPrices }
    /// Lantern chance plus Lucky Lamps, before the gem vein.
    public var baseGemChance: Double {
        (Balance.gemChance(lanternLevel: level(.lantern)) + extraGemChance) * choiceGemChance
    }
    /// What adds to the Lantern's chance.
    var extraGemChance: Double {
        0.01 * Double(shardEffect(.luckyLamps)) + (isHired(.lamplighter) ? Tavern.lamplighterGemChance : 0) + forgeGemChance
    }
    /// Pixels per point of damage, before the lode: Minecart, shards, Round of ale.
    var pixelMultiplier: Big { Effects.cartMultiplier(level(.cart)) * shardBonus * aleMultiplier * choicePixels }

    public var damagePerSwing: Big {
        Effects.damagePerSwing(pickaxe: level(.pickaxe)) * Effects.drillMultiplier(level(.drill)) * shardDamageMultiplier
            * tavernDamageMultiplier * forgeDamageMultiplier * choiceDamage
    }
    public var swingsPerSecond: Big { Effects.swingsPerSecond(squad: level(.squad)) * tavernSwingMultiplier * forgeSwingMultiplier * choiceSwings }
    /// DPS without dynamite.
    public var baseDPS: Big { damagePerSwing * swingsPerSecond }
    /// Average DPS, dynamite included.
    public var dps: Big { baseDPS * explosionMultiplier(level: level(.dynamite)) }
    /// Pixels per second: (DPS / HP) layers/s × (HP × minecart) pixels per layer.
    public var pixelsPerSecond: Big { dps * pixelMultiplier * lodeMultiplier }

    /// Layers broken per second at the current depth.
    public var layersPerSecond: Double { (dps / currentHP).doubleValue }

    public var isVeinActive: Bool { state.veinRemaining > 0 }

    public var gemChance: Double {
        min(0.9, baseGemChance * (isVeinActive ? Balance.veinChanceMultiplier : 1))
    }

    /// Expected gem finds per second.
    public var expectedFindsPerSecond: Double {
        // At the pace of normal layers: a guardian is a pause, not a new speed.
        (dps / Balance.hp(depth: state.depth)).doubleValue * Double(Balance.blocksPerLayer) * gemChance
    }

    /// Expected gems per second (stat).
    public var expectedGemsPerSecond: Big {
        Big(expectedFindsPerSecond) * averageGemValue(depth: state.depth)
    }

    func averageGemValue(depth: Int) -> Big {
        Big(GemType.averageValue(depth: depth, geologist: rarityLevel) * Balance.gemDepthFactor(depth)) * gemValueMultiplier
    }

    public var currentHP: Big { layerHP(state.depth) }

    public var layerProgress: Double {
        min(1, max(0, (state.layerDamage / currentHP).doubleValue))
    }

    public var biome: Biome { Biome.at(depth: state.depth, mine: mine) }

    public var crew: [Dwarf] { Dwarf.members(squadLevel: level(.squad)) }

    // MARK: Gems in the world

    /// The gem (if any) in block `column` (0…2) of layer `depth`. Deterministic.
    public func gem(atDepth depth: Int, column: Int) -> GemType? {
        guard (0..<Balance.blocksPerLayer).contains(column) else { return nil }
        let u = WorldHash.unit(depth, column, 99, seed: state.seed)
        guard u < gemChance else { return nil }
        return GemType.pick(WorldHash.unit(depth, column, 77, seed: state.seed), depth: depth, geologist: rarityLevel)
    }

    /// Value of a find: always a whole number of gems (at least 1).
    /// Gem value: Geologist, shards, Ilsa.
    var gemValueMultiplier: Big {
        Effects.geologistMultiplier(level(.geologist)) * shardBonus * tavernGemValueMultiplier * forgeGemValueMultiplier * choiceGemValue
    }

    public func gemValue(_ type: GemType, depth: Int) -> Big {
        let v = Big(type.value * Balance.gemDepthFactor(depth)) * gemValueMultiplier
        return Big.max(.one, (v - Big(0.5)).ceiled)
    }

    // MARK: Simulation

    public func tick(_ dt: Double) {
        guard !isPaused, dt > 0 else { return }
        isTicking = true
        defer {
            isTicking = false
            if isWatched { beat &+= 1 }
        }
        state.playTime += dt
        tickEvents(dt)
        applyDamage(baseDPS * dt)

        if level(.dynamite) > 0 {
            state.dynamiteTimer += dt
            if state.dynamiteTimer >= dynamiteInterval {
                state.dynamiteTimer = 0
                // On average the explosion is worth (multiplier − 1) × base DPS over the whole interval.
                let extra = explosionMultiplier(level: level(.dynamite)) - .one
                emit(.explosion)
                if has(.fuse) { state.manualHits += 1 }
                applyDamage(baseDPS * extra * dynamiteInterval, guardianFactor: has(.fang) ? Relic.fangFactor : 1, feeling: .powder)
                afterExplosion()
                checkContracts()
            }
        }
    }

    /// What an explosion can shake loose.
    private func afterExplosion() {
        func chance(_ i: Int, oneIn n: Double) -> Bool { WorldHash.unit(Int(state.playTime), i, 77, seed: state.seed) < 1 / n }
        if has(.goldenBlast), chance(0, oneIn: GiftCombo.blastOdds) { collect(rareLoot(count: 1, serial: Int(state.playTime), salt: 78)) }
        if !isVeinActive, masteryEffect(.chainReaction) > 0 && chance(1, oneIn: MasteryNode.chainOdds) || has(TradePair.luckyBlast) && chance(2, oneIn: 25) {
            state.nextVeinIn = 0
        }
    }

    private func tickEvents(_ dt: Double) {
        advanceTrial(by: dt)
        nextRankCheck -= dt
        if nextRankCheck <= 0 {
            nextRankCheck = 5
            checkRank()
        }
        advanceExpedition(by: dt)
        advanceShift(by: dt)
        advanceVisit(by: dt)
        advanceWeakSpot(by: dt)
        if state.aleCooldown > 0 { state.aleCooldown = max(0, state.aleCooldown - dt) }
        if state.aleRemaining > 0, !(isOnShift && has(.oneForTheRoad)) {
            state.aleRemaining -= dt
            if state.aleRemaining <= 0 { state.aleRemaining = 0; emit(.aleEnded) }
        }
        if state.veinRemaining > 0 {
            state.veinRemaining -= dt
            if state.veinRemaining <= 0 {
                state.veinRemaining = 0
                // Deterministic like everything in the engine: the seed and the layers dug pick the next interval.
                let r = Balance.veinIntervalRange
                state.nextVeinIn = r.lowerBound + (r.upperBound - r.lowerBound) * WorldHash.unit(state.layersBroken, 0, 31, seed: state.seed)
                emit(.veinEnded)
            }
        } else {
            state.nextVeinIn -= dt * veinRate
            if state.nextVeinIn <= 0 {
                state.veinRemaining = Balance.veinDuration * (isHired(.lamplighter) ? Tavern.lamplighterVeinFactor : 1) * (has(.echo) ? 2 : 1) * (has(.deepVeins) ? 3 : 1)
                emit(.veinStarted)
            }
        }
    }

    /// Damage of a click, before the bonus against guardians.
    public var manualHitDamage: Big {
        Big.max(damagePerSwing, dps * Balance.manualHitDPSFraction) * (has(.knuckle) ? 2 : 1) * (has(.heavyHands) ? 3 : 1)
    }

    /// Manual hit (click on the scene).
    public func manualHit() {
        guard !isPaused else { return }
        let damage = manualHitDamage
        state.manualHits += 1
        emit(.manualHit(damage: damage))
        applyDamage(damage, guardianFactor: Guardian.clickFactor, feeling: .hits)
        checkContracts()
    }

    /// A click on the weak spot. Returns the gem it freed, if it was the fifth in a row.
    @discardableResult
    public func strikeWeakSpot() -> GemFind? {
        guard !isPaused, let spot = weakSpot else { return nil }
        let damage = weakSpotDamage
        weakSpot = nil
        streak += 1
        state.manualHits += 1
        var find: GemFind?
        if streak % (has(.lens) ? 3 : WeakSpot.gemEvery) == 0 {
            let type = GemType.pick(WorldHash.unit(spotSerial, 2, 66, seed: state.seed), depth: state.depth, geologist: rarityLevel)
            let value = gemValue(type, depth: state.depth)
            collect(ExpeditionLoot(found: [type: 1], gems: value))
            find = GemFind(column: spot.column, type: type, value: value)
        }
        emit(.weakSpotStruck(column: spot.column, streak: streak, damage: damage, find: find))
        applyDamage(damage, guardianFactor: Guardian.clickFactor, feeling: .hits)
        checkContracts()
        return find
    }

    /// `guardianFactor` multiplies the damage only while a guardian stands: what is left over is normal damage.
    /// An ancient one is fought a phase at a time: `feeling` is where the damage comes from.
    func applyDamage(_ damage: Big, guardianFactor: Double = 1, feeling: Weakness? = nil) {
        var damage = damage
        if guardian != nil {
            let guardianFactor = guardianFactor * guardianDamageFactor
            let hp = currentHP, phases = isAncient ? Ancient.phases : 1
            let weak = isAncient ? weaknesses(at: state.depth) : []
            for phase in (isAncient ? ancientPhase : 0)..<phases {
                let f = guardianFactor * (isAncient ? standingFactor(weak[phase]) * (weak[phase] == feeling ? weak[phase].factor : 1) : 1)
                let end = phase == phases - 1 ? hp : hp * (Double(phase + 1) / Double(phases))
                guard end > state.layerDamage else { continue }
                let left = end - state.layerDamage
                if damage * f < left {
                    state.layerDamage += damage * f
                    damage = .zero
                    break
                }
                state.layerDamage = end
                damage = damage - left / f
            }
        }
        state.layerDamage += damage
        var broken = 0
        while state.layerDamage >= currentHP {
            if broken >= Balance.maxDiscreteLayersPerTick {
                let r = breakInBulk(damage: state.layerDamage)
                emit(.bulkLayers(count: r.layers, pixels: r.pixels, gems: r.gems))
                break
            }
            state.layerDamage -= currentHP
            breakLayer()
            broken += 1
        }
    }

    private func breakLayer() {
        let d = state.depth
        let pixels = dig(layers: 1)
        var finds: [GemFind] = []
        for c in 0..<Balance.blocksPerLayer {
            if let g = gem(atDepth: d, column: c) {
                let v = gemValue(g, depth: d)
                finds.append(GemFind(column: c, type: g, value: v))
                state.gems += v
                state.totalGems += v
                add(g, 1)
            }
        }
        state.pixels += pixels
        state.totalPixels += pixels
        state.layersBroken += 1
        let deepest = state.deepestEver
        advanceDepth(by: 1)
        checkContracts()
        emit(.layerBroken(depth: d, finds: finds, pixels: pixels))
        fell(d, deepest: deepest)
    }

    /// The guardian at `depth`, if there was one, leaves its gems and maybe a relic. `deepest`: the record before it fell.
    private func fell(_ depth: Int, deepest: Int) {
        guard let g = Guardian.at(depth) else { return }
        let loot = guardianLoot(depth)
        collect(loot)
        emit(.guardianFelled(g, depth: depth, relic: trial == nil && deepest <= depth ? Relic.at(depth) : nil, loot: loot))
        if Ancient.isAt(depth), trial == nil {
            state.late.ancients += 1
            let set = FindSet.of(Biome.at(depth: depth, mine: mine))
            add(set.finds[Int(WorldHash.unit(depth, state.rebirths, 80, seed: state.seed) * 4)])
        }
    }

    /// Breaks in bulk the layers covered by `damage` (which includes the damage on the current layer).
    @discardableResult
    func breakInBulk(damage: Big) -> (layers: Int, pixels: Big, gems: Big) {
        let d = state.depth
        let (n, hpSum, guardians) = breakable(damage)
        guard n > 0 else { return (0, .zero, .zero) }
        let pixels = dig(layers: n)
        let finds = Double(n * Balance.blocksPerLayer) * baseGemChance
        let gems = (Big(finds) * averageGemValue(depth: d + n / 2)).ceiled
        state.layerDamage = damage - hpSum
        state.pixels += pixels
        state.totalPixels += pixels
        state.gems += gems
        state.totalGems += gems
        // The collection grows by type too, in proportion to the odds at the middle depth.
        let weights = GemType.weights(depth: d + n / 2, geologist: rarityLevel)
        let total = weights.reduce(0, +)
        for (g, w) in zip(GemType.allCases, weights) where w > 0 {
            let n = Int((finds * w / total).rounded())
            if n > 0, state.gemsFound[g, default: 0] == 0 { note(.firstGem, g.name) }
            state.gemsFound[g, default: 0] += n
        }
        state.layersBroken += n
        let deepest = state.deepestEver
        advanceDepth(by: n)
        checkContracts()
        for g in guardians { fell(g, deepest: deepest) }
        return (n, pixels, gems)
    }

    private func advanceDepth(by n: Int) {
        let old = state.depth
        let oldMax = state.maxDepth, oldDeepest = state.deepestEver
        state.depth += n
        state.maxDepth = max(state.maxDepth, state.depth)
        if trial == nil, oldMax < Rebirth.minDepth, state.maxDepth >= Rebirth.minDepth { emit(.rebirthAvailable) }
        for spec in UpgradeSpec.all where spec.unlockDepth > old && spec.unlockDepth <= state.depth {
            emit(.unlocked(spec.id))
        }
        let b = biome
        if b.startDepth > old { emit(.biomeEntered(b)) }
        for page in LostPage.all where page.depth > oldDeepest && page.depth <= state.deepestEver { emit(.pageFound(page)) }
        if trial == nil, mine != .old, state.maxDepth > deepest(in: mine) {
            let before = deepest(in: mine)
            state.late.mineBest[mine] = state.maxDepth
            for page in pages(in: mine) where page.depth > before && page.depth <= state.maxDepth { emit(.pageFound(page)) }
        }
        driveStakes(from: oldDeepest, to: state.deepestEver)
        unearth(from: old, to: state.depth)
        if let o = state.oath, state.maxDepth >= o.goal(seals: seals(o)) {
            let shards = o.prize(seals: seals(o))
            state.seals[o, default: 0] += 1
            state.oath = nil
            state.shards += shards
            state.lifetimeShards += shards
            emit(.oathKept(o, seals: seals(o), shards: shards))
        }
    }

    // MARK: Shop

    public func isUnlocked(_ id: UpgradeID) -> Bool {
        state.maxDepth >= UpgradeSpec.spec(id).unlockDepth
    }

    public func cost(_ id: UpgradeID, count: Int = 1) -> Big {
        let base = UpgradeSpec.spec(id).cost(level: level(id), count: count)
        return costFactor < 1 ? (base * Big(costFactor)).ceiled : base
    }

    /// Within what the oath allows.
    private func fits(_ id: UpgradeID, _ count: Int) -> Bool { levelCap(id).map { level(id) + count <= $0 } ?? true }

    public func canAfford(_ id: UpgradeID, count: Int = 1) -> Bool {
        isUnlocked(id) && fits(id, count) && state.balance(UpgradeSpec.spec(id).currency) >= cost(id, count: count)
    }

    public func maxAffordable(_ id: UpgradeID) -> Int {
        let spec = UpgradeSpec.spec(id)
        var n = spec.maxAffordable(level: level(id), budget: state.balance(spec.currency) / Big(costFactor))
        if let cap = levelCap(id) { n = min(n, max(0, cap - level(id))) }
        while n > 0, cost(id, count: n) > state.balance(spec.currency) { n -= 1 }
        return n
    }

    @discardableResult
    public func buy(_ id: UpgradeID, count: Int = 1) -> Bool {
        guard count > 0, isUnlocked(id), fits(id, count) else { return false }
        let spec = UpgradeSpec.spec(id)
        let price = cost(id, count: count)
        guard state.balance(spec.currency) >= price else { return false }
        let before = level(id)
        switch spec.currency {
        case .pixels: state.pixels -= price
        case .gems: state.gems -= price
        }
        let sockets = socketCount
        state.levels[id] = before + count
        state.purchases += count
        if id == .pickaxe {
            state.bestPickaxeLevel = max(state.bestPickaxeLevel, before + count)
            if isForgeOpen, socketCount > sockets { emit(.socketOpened(count: socketCount)) }
        }
        emit(.purchased(id, count: count))
        checkContracts()
        if id == .squad {
            for d in Dwarf.crew where d.joinsAtSquadLevel > before && d.joinsAtSquadLevel <= before + count {
                emit(.dwarfJoined(d))
            }
        }
        return true
    }

    // MARK: Offline, saves

    /// Credits the time elapsed since the last save (up to the Elevator cap).
    @discardableResult
    public func applyOffline(now: Date = Date()) -> OfflineReport? {
        let elapsed = now.timeIntervalSince(state.lastSaved)
        state.lastSaved = now
        guard elapsed > 1 else { return nil }
        let gemsBefore = state.totalGems
        let pixelsBefore = state.totalPixels
        // A special shaft only takes the time left on its clock; the rest belongs to the real one.
        var layers = 0, inTrial = 0.0
        if trial != nil {
            inTrial = min(elapsed, state.late.trialLeft)
            let damage = dps * inTrial * awayFactor, r = breakInBulk(damage: state.layerDamage + damage)
            if r.layers == 0 { state.layerDamage += damage }
            layers = r.layers
            advanceTrial(by: inTrial)
        }
        let cap = offlineCap
        let credited = min(elapsed - inTrial, cap)
        // The Round of ale only counts while you watch; Bofrik's old habits make the time away pay more.
        let ale = state.aleRemaining
        state.aleRemaining = 0
        let damage = dps * credited * awayFactor
        let r = breakInBulk(damage: state.layerDamage + damage)
        if r.layers == 0 { state.layerDamage += damage }
        state.aleRemaining = max(0, ale - elapsed)
        state.aleCooldown = max(0, state.aleCooldown - elapsed)
        advanceExpedition(by: elapsed)  // real time, no offline cap
        advanceShift(by: elapsed)
        advanceVisit(by: elapsed)
        if r.layers > 0, elapsed >= 3600 { note(.away, count: r.layers) }
        state.nextVeinIn = max(0, state.nextVeinIn - credited)
        return OfflineReport(elapsed: elapsed, credited: credited + inTrial, capped: elapsed - inTrial > cap,
                             pixels: state.totalPixels - pixelsBefore, gems: state.totalGems - gemsBefore, layers: layers + r.layers)
    }

    /// Offline cap: Elevator plus Long Shifts.
    public var offlineCap: Double {
        Balance.offlineCap(elevatorLevel: level(.elevator)) + 2 * 3600 * Double(shardEffect(.longShifts))
            + Tavern.bofrikHoursPerLevel * 3600 * Double(dwarfLevel(3))
    }

    /// Offline yield: Bofrik adds 5% per level.
    public var offlineYield: Double { 1 + Tavern.bofrikYieldPerLevel * Double(dwarfLevel(3)) }
    /// …and so do the tunnel and the Night Crew.
    var awayFactor: Double { offlineYield * choiceOffline }

    public func markSaved(_ now: Date = Date()) { state.lastSaved = now }

    /// Replaces the game (import or reset).
    public func replaceState(_ new: GameState) {
        state = new
        refillContracts()
    }

    // MARK: Guild Contracts

    /// Tops up the list of active contracts.
    func refillContracts() {
        while state.contracts.count < activeContracts {
            state.contractSerial += 1
            let c = Contract.make(serial: state.contractSerial, excluding: Set(state.contracts.map(\.kind)),
                                  state: state, dps: dps, gemChance: baseGemChance)
            state.contracts.append(c)
        }
    }

    private func checkContracts() {
        for i in state.contracts.indices where !state.contracts[i].announced && state.contracts[i].isComplete(state) {
            state.contracts[i].announced = true
            emit(.contractCompleted(state.contracts[i]))
        }
    }

    /// Claims a completed contract and offers a new one.
    @discardableResult
    public func claimContract(_ id: Int) -> Bool {
        guard let i = state.contracts.firstIndex(where: { $0.id == id }), state.contracts[i].isComplete(state) else { return false }
        let c = state.contracts.remove(at: i)
        let pixels = pixelReward(c)
        let gems = gemReward(c)
        state.pixels += pixels
        state.totalPixels += pixels
        state.gems += gems
        state.totalGems += gems
        state.contractsDone += 1
        if has(FindSet.topsoil) { collect(rareLoot(count: 1, serial: c.id, salt: 79)) }
        emit(.contractClaimed(c, pixels: pixels, gems: gems))
        refillContracts()
        checkContracts()
        return true
    }

    /// Pixel reward the contract would give right now.
    public func pixelReward(_ c: Contract) -> Big { (pixelsPerSecond * c.rewardPixelSeconds * Big(contractRewardFactor)).ceiled }

    /// Gem reward the contract gives (Contract Ledger included): never less than an average find at this depth, or a crew that owns
    /// millions would be paid twenty.
    public func gemReward(_ c: Contract) -> Big {
        let fee = Big(Double(c.rewardGems))
        return (Big.max(fee, averageGemValue(depth: state.depth)) * contractRewardFactor - Big(0.5)).ceiled
    }

    /// Contract Ledger: +25% rewards per level.
    public var contractRewardFactor: Double {
        (1 + 0.25 * Double(shardEffect(.contractLedger))) * (1 + GuildRank.contractBonus * Double(state.late.rankSeen)) * (has(TradePair.goodBusiness) ? 1.3 : 1)
    }

    /// Active contracts: 3, or 4 with the Fourth Contract node.
    public var activeContracts: Int { Balance.activeContracts + shardEffect(.fourthContract) }

    // MARK: Rebirth

    /// Shards a Rebirth would give right now.
    public var shardsOnOffer: Int { shards(atDepth: state.maxDepth) }

    public var canRebirth: Bool { trial == nil && state.maxDepth >= Rebirth.minDepth }

    /// Meters still needed for one more shard (or to unlock the Rebirth).
    public var metersToNextShard: Int {
        var d = max(Rebirth.minDepth, state.maxDepth + 1)
        while shards(atDepth: d) <= shardsOnOffer { d += 1 }
        return d - state.maxDepth
    }

    /// Depth a new run starts at (Deep Lift, at most half the deepest point ever reached).
    public var rebirthStartDepth: Int {
        startDepth(for: nil)
    }

    private func startDepth(for oath: Oath?) -> Int {
        oath == .oldWay ? 0 : min(25 * state.shardLevel(.deepLift) + (has(.crown) ? Relic.crownDepth : 0)
            + (state.late.mastery == .delver && level(.headlong) > 0 ? MasteryNode.headlongDepth : 0), state.deepestEver / 2)
    }

    /// Ends the run: shards are credited, the run resets, permanent progress stays. Returns the shards earned.
    @discardableResult
    public func rebirth(oath: Oath? = nil, mine: Mine = .old) -> Int {
        guard canRebirth else { return 0 }
        let earned = shardsOnOffer
        var s = state
        s.shards += earned
        s.lifetimeShards += earned
        s.rebirths += 1
        s.bestDepth = s.deepestEver
        s.oath = oath.flatMap { areOathsOpen && openOaths.contains($0) ? $0 : nil }
        s.tunnel = nil
        s.tunnelDepth = 0
        s.paths = [:]
        s.gifts = has(.strongbox) ? s.gifts.suffix(1) : []
        s.keptGift = !s.gifts.isEmpty
        if let usual = s.late.usualOrder { (s.order, s.late.usualOrder) = (usual, nil) }
        s.late.mine = areMinesOpen ? mine : .old
        s.lode = 0
        s.depth = startDepth(for: s.oath)
        s.maxDepth = s.depth
        s.layerDamage = .zero
        s.pixels = .zero
        s.gems = has(.heart) ? (s.gems * 0.5).floored : .zero
        s.bestPickaxeLevel = max(s.bestPickaxeLevel, s.level(.pickaxe))
        let head = s.oath == .oldWay ? 0 : 5 * s.shardLevel(.headStart)
        s.levels = head > 0 ? [.pickaxe: head, .squad: head, .cart: head] : [:]
        s.contracts = []
        s.dwarfLevels = has(.banner) ? s.dwarfLevels.mapValues { $0 / 2 }.filter { $0.value > 0 } : [:]
        if has(.horn), s.oath != .dryTavern { s.aleRemaining = aleDuration }
        s.dynamiteTimer = 0
        s.veinRemaining = 0
        s.nextVeinIn = 600
        state = s
        refillContracts()
        emit(.reborn(shards: earned))
        return earned
    }

    // MARK: Choices (tunnels and roads in Tunnels.swift, oaths in Oaths.swift)

    /// Takes one of the tunnels on offer, or the main shaft.
    @discardableResult
    public func choose(_ t: Tunnel, byForeman: Bool = false) -> Bool {
        guard let offer = forkOffer, t == .mainShaft || offer.contains(t) else { return false }
        if !byForeman { learn(t.rawValue, among: offer.map(\.rawValue) + [Tunnel.mainShaft.rawValue]) }
        state.tunnel = t
        state.tunnelDepth = biome.startDepth
        emit(.tunnelChosen(t))
        return true
    }

    @discardableResult
    public func choose(_ p: ToolPath, byForeman: Bool = false) -> Bool {
        guard state.paths[p.tool] == nil, level(p.tool) >= ToolPath.level else { return false }
        if !byForeman { learn(p.rawValue, among: ToolPath.roads(of: p.tool).map(\.rawValue)) }
        state.paths[p.tool] = p
        emit(.pathChosen(p))
        return true
    }

    /// Takes one of the gifts on offer.
    @discardableResult
    public func choose(_ g: Gift, byForeman: Bool = false) -> Bool {
        guard let offer = giftOffer, offer.contains(g) else { return false }
        if !byForeman { learn(g.rawValue, among: offer.map(\.rawValue)) }
        state.gifts.append(g)
        emit(.giftTaken(g))
        discoverCombos()
        return true
    }

    public func give(_ o: CrewOrder) {
        guard areOrdersOpen else { return }
        state.order = o
        state.late.usualOrder = nil
    }

    /// Goes on without the oath: nothing is lost but its prize.
    public func breakOath() { state.oath = nil; refillContracts() }

    // MARK: Journal (words in Journal.swift)

    func note(_ kind: JournalKind, _ what: String? = nil, count: Int = 1, depth: Int? = nil) {
        Journal.add(JournalEntry(at: Int(now().timeIntervalSince1970), kind: kind, depth: depth ?? state.depth, what: what, count: count),
                    to: &state.journal)
    }

    private func write(_ e: GameEvent) {
        switch e {
        case let .biomeEntered(b): note(.biome, b.name)
        case let .guardianFelled(g, depth, relic, _):
            if Ancient.isAt(depth) { note(.ancient, "Ancient " + g.name(in: mine)) } else { note(.guardian, g.name(in: mine)) }
            if let relic { note(.relic, relic.name) }
        case let .tunnelChosen(t): note(.tunnel, t.name)
        case let .pathChosen(p): note(.road, p.name)
        case let .giftTaken(g): note(.gift, g.name)
        case .reborn:
            note(.rebirth, count: state.rebirths + 1)
            if mine != .old { note(.mine, mine.name) }
        case let .comboFound(c): note(.combo, c.name)
        case let .tradeChosen(t): note(.trade, t.name)
        case let .findAdded(f, _): note(.find, f.name)
        case let .promoted(r): note(.rank, r.title)
        case let .trialOver(t, depth, _, _, _): note(.trial, t.name, depth: depth)
        case .mapFound: note(.map)
        case let .oathKept(o, _, _): note(.oath, o.name)
        case let .hired(h): note(.hire, h.name)
        case let .dwarfJoined(d): note(.dwarf, d.name)
        case .expeditionClaimed: note(.expedition)
        case .pipGrew: note(.pip)
        case .pageFound: note(.page)
        case let .visitAccepted(v, _):
            switch v {
            case .mole: note(.mole, moleGoods)
            case .grotto: note(.grotto)
            case .stranger: note(.stranger)
            }
        default: break
        }
    }

    private var moleGoods: String {
        let o = moleOffer
        return o.count > 1 ? "\(o.count) \(o.gem.name.lowercased())s" : "a \(o.gem.name.lowercased())"
    }

    /// The pages found so far have been seen.
    public func readPages(upTo n: Int = .max) { state.pagesRead = max(state.pagesRead, min(n, pagesFound)) }

    // MARK: Pip (friendship in Pip.swift)

    var today: Int { Self.day(of: now()) }

    private func befriend(_ points: Int) {
        let before = pipLevel
        state.pipBond += points
        if pipLevel > before { emit(.pipGrew(level: pipLevel)) }
    }

    /// The player looks into the mine: the first time in a day Pip is glad.
    public func greetPip() {
        guard state.pipDay != today else { return }
        state.pipDay = today
        state.pipCaresses = 0
        befriend(Pip.greeting)
    }

    /// A caress always pleases it; only the first three of the day count.
    public func petPip() {
        greetPip()
        if state.pipCaresses < Pip.caressesPerDay {
            state.pipCaresses += 1
            befriend(Pip.caress)
        }
        emit(.pipPetted)
    }

    public func renamePip(_ name: String) {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Pip.maxNameLength))
        state.pipName = n.isEmpty ? Pip.defaultName : n
    }

    public func wear(_ p: Plumage) { if canWear(p) { state.plumage = p } }

    // MARK: Visits (who and when in Visits.swift)

    private func advanceVisit(by dt: Double) {
        if state.visitRemaining > 0 {
            state.visitRemaining = max(0, state.visitRemaining - dt)
            if state.visitRemaining <= 0 { endVisit() }
            return
        }
        state.nextVisitIn = max(0, state.nextVisitIn - dt)
        guard state.nextVisitIn <= 0 else { return }
        state.visitSerial += 1
        let v = nextVisitor(serial: state.visitSerial)
        state.visit = v
        state.visitRemaining = v.length
        emit(.visitArrived(v))
    }

    private func endVisit() {
        guard let v = state.visit else { return }
        let r = Visit.interval
        state.visitRemaining = 0
        state.nextVisitIn = r.lowerBound + (r.upperBound - r.lowerBound) * WorldHash.unit(state.visitSerial, 0, 64, seed: state.seed)
        state.visit = nil
        emit(.visitEnded(v))
    }

    public var canAcceptVisit: Bool { visit == .mole ? state.gems >= moleOffer.price : visit != nil }

    /// Buys from the mole, picks up the gems of the grotto, waves at the light.
    @discardableResult
    public func acceptVisit() -> ExpeditionLoot? {
        guard let v = visit, canAcceptVisit else { return nil }
        var loot: ExpeditionLoot?
        switch v {
        case .mole:
            let o = moleOffer
            state.gems -= o.price
            loot = ExpeditionLoot(found: [o.gem: o.count], gems: .zero)
        case .grotto: loot = grottoLoot()
        case .stranger: break
        }
        if let loot { collect(loot) }
        emit(.visitAccepted(v, loot: loot))
        if v == .stranger { befriend(Pip.caress) }
        endVisit()
        return loot
    }

    /// Lets the visitor go.
    public func dismissVisit() { if visit != nil { endVisit() } }

    // MARK: Expeditions (lengths and loot in Expeditions.swift)

    private func advanceExpedition(by dt: Double) {
        guard state.expeditionRemaining > 0 else { return }
        let asked = letterToAnswer != nil
        state.expeditionRemaining -= dt
        if !asked, letterToAnswer != nil { emit(.letterArrived) }
        if state.expeditionRemaining <= 0 {
            state.expeditionRemaining = 0
            emit(.expeditionReturned)
        }
    }

    @discardableResult
    public func startExpedition(_ x: Expedition) -> Bool {
        guard canStartExpedition else { return false }
        state.expeditionSerial += 1
        state.expeditionLength = x.length
        state.expeditionRemaining = x.length
        emit(.expeditionStarted(x))
        return true
    }

    /// Opens Maggra's pack: the gems join the purse and the collection.
    @discardableResult
    public func claimExpedition() -> ExpeditionLoot? {
        guard isExpeditionBack, let loot = expeditionLoot() else { return nil }
        collect(loot)
        let map = letterMap, place = state.late.followed
        state.expeditionLength = 0
        state.expeditionRemaining = 0
        state.late.answer = 0
        state.late.followed = nil
        emit(.expeditionClaimed(loot))
        if let map {
            state.late.maps.append(map)
            emit(.mapFound(map))
        }
        if let place { explore(place) }
        return loot
    }

    /// The gems join the purse and the collection.
    func collect(_ loot: ExpeditionLoot) {
        state.gems += loot.gems
        state.totalGems += loot.gems
        for g in GemType.allCases { if let n = loot.found[g] { add(g, n) } }
    }

    /// `n` finds join the collection; the first of a kind and every diamond are news.
    private func add(_ g: GemType, _ n: Int) {
        if state.gemsFound[g, default: 0] == 0 { note(.firstGem, g.name) } else if g == .diamond { note(.diamond, count: n) }
        state.gemsFound[g, default: 0] += n
    }

    // MARK: Work shifts (lengths and pay in Shifts.swift)

    private func advanceShift(by dt: Double) {
        guard state.shiftRemaining > 0 else { return }
        state.shiftRemaining = max(0, state.shiftRemaining - dt)
        if state.shiftRemaining <= 0, let s = currentShift { emit(.shiftOver(s)) }
    }

    @discardableResult
    public func startShift(_ s: WorkShift) -> Bool {
        guard currentShift == nil else { return false }
        state.shiftSerial += 1
        state.shiftLength = s.length
        state.shiftRemaining = s.length
        emit(.shiftStarted(s))
        return true
    }

    /// Ends the shift, over or not, and collects what it earned so far (nil: not even one gem yet).
    @discardableResult
    public func endShift() -> ExpeditionLoot? {
        guard currentShift != nil else { return nil }
        let loot = shiftLoot()
        if isShiftOver {
            state.shiftsDone += 1
            note(.shift)
            befriend(Pip.shift)
        }
        state.shiftSeconds += state.shiftLength - state.shiftRemaining
        state.shiftLength = 0
        state.shiftRemaining = 0
        if let loot {
            collect(loot)
            emit(.shiftClaimed(loot))
        }
        return loot
    }

    // MARK: Forge (bonuses and prices in Forge.swift)

    /// Inlays `gem` in `socket`: raises its grade if the socket already holds that gem, otherwise
    /// empties the socket (half the gems back, or all of them with the Ember Tongs) and sets the gem at grade 1.
    @discardableResult
    public func inlay(_ gem: GemType, socket: Int) -> Bool {
        guard canInlay(gem, socket: socket) else { return false }
        if let old = inlay(at: socket), old.gem != gem { emptySocket(socket) }
        let grade = nextGrade(gem, socket: socket)
        state.gems -= Forge.cost(gem, grade: grade)
        let set = Inlay(gem: gem, grade: grade)
        state.sockets[socket] = set
        emit(.inlaid(set))
        return true
    }

    /// Takes the gem out of `socket`: a share of the gems spent on it comes back.
    @discardableResult
    public func emptySocket(_ socket: Int) -> Bool {
        guard let old = inlay(at: socket) else { return false }
        state.gems += (Forge.spent(old) * refundShare).floored
        state.sockets[socket] = nil
        return true
    }

    // MARK: Tavern (abilities and prices in Tavern.swift)

    /// Trains a dwarf by one level.
    @discardableResult
    public func train(_ d: Dwarf) -> Bool {
        guard canTrain(d) else { return false }
        state.pixels -= trainingCost(d)
        state.dwarfLevels[d.id] = dwarfLevel(d.id) + 1
        emit(.dwarfTrained(d))
        checkContracts()
        return true
    }

    @discardableResult
    public func hire(_ h: Hire) -> Bool {
        guard canHire(h) else { return false }
        state.pixels -= h.cost
        state.hires.insert(h)
        emit(.hired(h))
        return true
    }

    /// Round of ale: pays a few minutes of income, doubles pixel income for a while.
    @discardableResult
    public func drinkAle() -> Bool {
        guard canDrinkAle else { return false }
        state.pixels -= aleCost
        state.aleRemaining = aleDuration
        state.aleCooldown = Tavern.aleCooldown * tunnel.aleCooldown * (has(.tankard) ? 0.5 : 1)
        emit(.aleStarted)
        return true
    }

    public func canBuy(_ node: ShardNode) -> Bool {
        let l = shardLevel(node)
        return !node.isMaxed(level: l) && state.shards >= node.cost(level: l)
    }

    /// Buys one level of a shard tree node.
    @discardableResult
    public func buy(_ node: ShardNode) -> Bool {
        guard canBuy(node) else { return false }
        let l = shardLevel(node)
        state.shards -= node.cost(level: l)
        state.shardTree[node] = l + 1
        if node == .fourthContract { refillContracts() }
        emit(.shardNodeBought(node))
        return true
    }
}
