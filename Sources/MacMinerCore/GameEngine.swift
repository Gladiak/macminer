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
    case guardianFelled(Guardian, depth: Int, relic: Relic?, loot: ExpeditionLoot)
}

public struct OfflineReport: Sendable, Equatable {
    public let elapsed: Double
    public let credited: Double
    public let capped: Bool
    public let pixels: Big
    public let gems: Big
    public let layers: Int
}

/// The game engine: pure simulation, no UI dependencies.
@MainActor
@Observable
public final class GameEngine {
    public private(set) var state: GameState
    public var isPaused = false

    @ObservationIgnored private var listeners: [UUID: @MainActor (GameEvent) -> Void] = [:]

    public init(state: GameState) {
        self.state = state
        refillContracts()
    }

    // MARK: Events

    @discardableResult
    public func addListener(_ handler: @escaping @MainActor (GameEvent) -> Void) -> UUID {
        let id = UUID()
        listeners[id] = handler
        return id
    }

    public func removeListener(_ id: UUID) { listeners[id] = nil }

    private func emit(_ e: GameEvent) {
        for l in listeners.values { l(e) }
    }

    // MARK: Derived values

    public func level(_ id: UpgradeID) -> Int { state.level(id) }

    public func shardLevel(_ node: ShardNode) -> Int { state.shardLevel(node) }

    /// Rebirth passive bonus to pixels and gems: +5% per shard ever earned.
    public var shardBonus: Big { Big(1 + Rebirth.passivePerShard * Double(state.lifetimeShards)) }
    /// Ancestral Pick: +25% damage per level.
    public var shardDamageMultiplier: Big { Big(1 + 0.25 * Double(shardLevel(.ancestralPick))) }
    /// Guild Discount: −5% upgrade costs per level.
    public var costFactor: Double { 1 - 0.05 * Double(shardLevel(.guildDiscount)) }
    /// Lantern chance plus Lucky Lamps, before the gem vein.
    public var baseGemChance: Double {
        Balance.gemChance(lanternLevel: level(.lantern)) + 0.01 * Double(shardLevel(.luckyLamps))
            + (isHired(.lamplighter) ? Tavern.lamplighterGemChance : 0) + forgeGemChance
    }
    /// Pixels a broken layer at `depth` gives.
    func pixelsPerLayer(depth: Int) -> Big { layerHP(depth) * pixelMultiplier }
    /// Pixels per point of damage: Minecart, shards, Round of ale.
    var pixelMultiplier: Big { Effects.cartMultiplier(level(.cart)) * shardBonus * aleMultiplier }

    public var damagePerSwing: Big {
        Effects.damagePerSwing(pickaxe: level(.pickaxe)) * Effects.drillMultiplier(level(.drill)) * shardDamageMultiplier
            * tavernDamageMultiplier * forgeDamageMultiplier
    }
    public var swingsPerSecond: Big { Effects.swingsPerSecond(squad: level(.squad)) * tavernSwingMultiplier * forgeSwingMultiplier }
    /// DPS without dynamite.
    public var baseDPS: Big { damagePerSwing * swingsPerSecond }
    /// Average DPS, dynamite included.
    public var dps: Big { baseDPS * Effects.dynamiteMultiplier(level(.dynamite)) }
    /// Pixels per second: (DPS / HP) layers/s × (HP × minecart) pixels per layer.
    public var pixelsPerSecond: Big { dps * pixelMultiplier }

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

    public var biome: Biome { Biome.at(depth: state.depth) }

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
        Effects.geologistMultiplier(level(.geologist)) * shardBonus * tavernGemValueMultiplier * forgeGemValueMultiplier
    }

    public func gemValue(_ type: GemType, depth: Int) -> Big {
        let v = Big(type.value * Balance.gemDepthFactor(depth)) * gemValueMultiplier
        return Big.max(.one, (v - Big(0.5)).ceiled)
    }

    // MARK: Simulation

    public func tick(_ dt: Double) {
        guard !isPaused, dt > 0 else { return }
        state.playTime += dt
        tickEvents(dt)
        applyDamage(baseDPS * dt)

        if level(.dynamite) > 0 {
            state.dynamiteTimer += dt
            if state.dynamiteTimer >= Balance.dynamiteInterval {
                state.dynamiteTimer = 0
                // On average the explosion is worth (multiplier − 1) × base DPS over the whole interval.
                let extra = Effects.dynamiteMultiplier(level(.dynamite)) - .one
                emit(.explosion)
                if has(.fuse) { state.manualHits += 1 }
                applyDamage(baseDPS * extra * Balance.dynamiteInterval, guardianFactor: has(.fang) ? Relic.fangFactor : 1)
                checkContracts()
            }
        }
    }

    private func tickEvents(_ dt: Double) {
        advanceExpedition(by: dt)
        advanceShift(by: dt)
        if state.aleCooldown > 0 { state.aleCooldown = max(0, state.aleCooldown - dt) }
        if state.aleRemaining > 0 {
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
            state.nextVeinIn -= dt
            if state.nextVeinIn <= 0 {
                state.veinRemaining = Balance.veinDuration * (isHired(.lamplighter) ? Tavern.lamplighterVeinFactor : 1) * (has(.echo) ? 2 : 1)
                emit(.veinStarted)
            }
        }
    }

    /// Damage of a click, before the bonus against guardians.
    public var manualHitDamage: Big {
        Big.max(damagePerSwing, dps * Balance.manualHitDPSFraction) * (has(.knuckle) ? 2 : 1)
    }

    /// Manual hit (click on the scene).
    public func manualHit() {
        guard !isPaused else { return }
        let damage = manualHitDamage
        state.manualHits += 1
        emit(.manualHit(damage: damage))
        applyDamage(damage, guardianFactor: Guardian.clickFactor)
        checkContracts()
    }

    /// `guardianFactor` multiplies the damage only while a guardian stands: what is left over is normal damage.
    func applyDamage(_ damage: Big, guardianFactor: Double = 1) {
        var damage = damage
        if guardianFactor > 1, guardian != nil {
            let left = currentHP - state.layerDamage
            damage = damage * guardianFactor <= left ? damage * guardianFactor : left + (damage - left / guardianFactor)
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
        let pixels = pixelsPerLayer(depth: d)
        var finds: [GemFind] = []
        for c in 0..<Balance.blocksPerLayer {
            if let g = gem(atDepth: d, column: c) {
                let v = gemValue(g, depth: d)
                finds.append(GemFind(column: c, type: g, value: v))
                state.gems += v
                state.totalGems += v
                state.gemsFound[g, default: 0] += 1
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
        emit(.guardianFelled(g, depth: depth, relic: deepest <= depth ? Relic.at(depth) : nil, loot: loot))
    }

    /// Breaks in bulk the layers covered by `damage` (which includes the damage on the current layer).
    @discardableResult
    private func breakInBulk(damage: Big) -> (layers: Int, pixels: Big, gems: Big) {
        let d = state.depth
        let (n, hpSum, guardians) = breakable(damage)
        guard n > 0 else { return (0, .zero, .zero) }
        let pixels = hpSum * pixelMultiplier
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
            state.gemsFound[g, default: 0] += Int((finds * w / total).rounded())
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
        let oldMax = state.maxDepth
        state.depth += n
        state.maxDepth = max(state.maxDepth, state.depth)
        if oldMax < Rebirth.minDepth, state.maxDepth >= Rebirth.minDepth { emit(.rebirthAvailable) }
        for spec in UpgradeSpec.all where spec.unlockDepth > old && spec.unlockDepth <= state.depth {
            emit(.unlocked(spec.id))
        }
        let b = Biome.at(depth: state.depth)
        if b.startDepth > old { emit(.biomeEntered(b)) }
    }

    // MARK: Shop

    public func isUnlocked(_ id: UpgradeID) -> Bool {
        state.maxDepth >= UpgradeSpec.spec(id).unlockDepth
    }

    public func cost(_ id: UpgradeID, count: Int = 1) -> Big {
        let base = UpgradeSpec.spec(id).cost(level: level(id), count: count)
        return costFactor < 1 ? (base * Big(costFactor)).ceiled : base
    }

    public func canAfford(_ id: UpgradeID, count: Int = 1) -> Bool {
        isUnlocked(id) && state.balance(UpgradeSpec.spec(id).currency) >= cost(id, count: count)
    }

    public func maxAffordable(_ id: UpgradeID) -> Int {
        let spec = UpgradeSpec.spec(id)
        var n = spec.maxAffordable(level: level(id), budget: state.balance(spec.currency) / Big(costFactor))
        while n > 0, cost(id, count: n) > state.balance(spec.currency) { n -= 1 }
        return n
    }

    @discardableResult
    public func buy(_ id: UpgradeID, count: Int = 1) -> Bool {
        guard count > 0, isUnlocked(id) else { return false }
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
        let cap = offlineCap
        let credited = min(elapsed, cap)
        let gemsBefore = state.gems
        let pixelsBefore = state.totalPixels
        // The Round of ale only counts while you watch; Bofrik's old habits make the time away pay more.
        let ale = state.aleRemaining
        state.aleRemaining = 0
        let damage = dps * credited * offlineYield
        let r = breakInBulk(damage: state.layerDamage + damage)
        if r.layers == 0 { state.layerDamage += damage }
        state.aleRemaining = max(0, ale - elapsed)
        state.aleCooldown = max(0, state.aleCooldown - elapsed)
        advanceExpedition(by: elapsed)  // real time, no offline cap
        advanceShift(by: elapsed)
        state.nextVeinIn = max(0, state.nextVeinIn - credited)
        return OfflineReport(elapsed: elapsed, credited: credited, capped: elapsed > cap,
                             pixels: state.totalPixels - pixelsBefore, gems: state.gems - gemsBefore, layers: r.layers)
    }

    /// Offline cap: Elevator plus Long Shifts.
    public var offlineCap: Double {
        Balance.offlineCap(elevatorLevel: level(.elevator)) + 2 * 3600 * Double(shardLevel(.longShifts))
            + Tavern.bofrikHoursPerLevel * 3600 * Double(dwarfLevel(3))
    }

    /// Offline yield: Bofrik adds 5% per level.
    public var offlineYield: Double { 1 + Tavern.bofrikYieldPerLevel * Double(dwarfLevel(3)) }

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
        let gems = Big(Double(gemReward(c)))
        state.pixels += pixels
        state.totalPixels += pixels
        state.gems += gems
        state.totalGems += gems
        state.contractsDone += 1
        emit(.contractClaimed(c, pixels: pixels, gems: gems))
        refillContracts()
        checkContracts()
        return true
    }

    /// Pixel reward the contract would give right now.
    public func pixelReward(_ c: Contract) -> Big { (pixelsPerSecond * c.rewardPixelSeconds * Big(contractRewardFactor)).ceiled }

    /// Gem reward the contract gives (Contract Ledger included).
    public func gemReward(_ c: Contract) -> Int { Int((Double(c.rewardGems) * contractRewardFactor).rounded()) }

    /// Contract Ledger: +25% rewards per level.
    public var contractRewardFactor: Double { 1 + 0.25 * Double(shardLevel(.contractLedger)) }

    /// Active contracts: 3, or 4 with the Fourth Contract node.
    public var activeContracts: Int { Balance.activeContracts + shardLevel(.fourthContract) }

    // MARK: Rebirth

    /// Shards a Rebirth would give right now.
    public var shardsOnOffer: Int { Rebirth.shards(forDepth: state.maxDepth) }

    public var canRebirth: Bool { state.maxDepth >= Rebirth.minDepth }

    /// Meters still needed for one more shard (or to unlock the Rebirth).
    public var metersToNextShard: Int {
        Rebirth.depth(forShards: max(1, shardsOnOffer + 1)) - state.maxDepth
    }

    /// Depth a new run starts at (Deep Lift, at most half the deepest point ever reached).
    public var rebirthStartDepth: Int {
        min(25 * shardLevel(.deepLift), state.deepestEver / 2)
    }

    /// Ends the run: shards are credited, the run resets, permanent progress stays. Returns the shards earned.
    @discardableResult
    public func rebirth() -> Int {
        guard canRebirth else { return 0 }
        let earned = shardsOnOffer
        var s = state
        s.shards += earned
        s.lifetimeShards += earned
        s.rebirths += 1
        s.bestDepth = s.deepestEver
        s.depth = rebirthStartDepth
        s.maxDepth = s.depth
        s.layerDamage = .zero
        s.pixels = .zero
        s.gems = has(.heart) ? (s.gems * 0.5).floored : .zero
        s.bestPickaxeLevel = max(s.bestPickaxeLevel, s.level(.pickaxe))
        let head = 5 * s.shardLevel(.headStart)
        s.levels = head > 0 ? [.pickaxe: head, .squad: head, .cart: head] : [:]
        s.contracts = []
        s.dwarfLevels = has(.banner) ? s.dwarfLevels.mapValues { $0 / 2 }.filter { $0.value > 0 } : [:]
        if has(.horn) { s.aleRemaining = Tavern.aleDuration }
        s.dynamiteTimer = 0
        s.veinRemaining = 0
        s.nextVeinIn = 600
        state = s
        refillContracts()
        emit(.reborn(shards: earned))
        return earned
    }

    // MARK: Expeditions (lengths and loot in Expeditions.swift)

    private func advanceExpedition(by dt: Double) {
        guard state.expeditionRemaining > 0 else { return }
        state.expeditionRemaining -= dt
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
        state.expeditionLength = 0
        state.expeditionRemaining = 0
        emit(.expeditionClaimed(loot))
        return loot
    }

    /// The gems join the purse and the collection.
    private func collect(_ loot: ExpeditionLoot) {
        state.gems += loot.gems
        state.totalGems += loot.gems
        for (g, n) in loot.found { state.gemsFound[g, default: 0] += n }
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
        if isShiftOver { state.shiftsDone += 1 }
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
        state.aleRemaining = Tavern.aleDuration
        state.aleCooldown = Tavern.aleCooldown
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
