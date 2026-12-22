import Foundation
import Observation

public enum GameEvent: Sendable {
    case layerBroken(depth: Int, finds: [GemFind], pixels: Big)
    /// Molti strati rotti in un colpo solo (dinamite potente, DPS altissimo): gemme stimate.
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
}

public struct OfflineReport: Sendable, Equatable {
    public let elapsed: Double
    public let credited: Double
    public let capped: Bool
    public let pixels: Big
    public let gems: Big
    public let layers: Int
}

/// Il motore di gioco: simulazione pura, nessuna dipendenza dalla UI.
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

    // MARK: Eventi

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

    // MARK: Valori derivati

    public func level(_ id: UpgradeID) -> Int { state.level(id) }

    public var damagePerSwing: Big { Effects.damagePerSwing(pickaxe: level(.pickaxe)) * Effects.drillMultiplier(level(.drill)) }
    public var swingsPerSecond: Big { Effects.swingsPerSecond(squad: level(.squad)) }
    /// DPS senza dinamite.
    public var baseDPS: Big { damagePerSwing * swingsPerSecond }
    /// DPS medio, dinamite compresa.
    public var dps: Big { baseDPS * Effects.dynamiteMultiplier(level(.dynamite)) }
    /// Pixel al secondo: (DPS / HP) strati/s × (HP × carrello) pixel per strato.
    public var pixelsPerSecond: Big { dps * Effects.cartMultiplier(level(.cart)) }

    /// Strati rotti al secondo alla profondità attuale.
    public var layersPerSecond: Double { (dps / currentHP).doubleValue }

    public var isVeinActive: Bool { state.veinRemaining > 0 }

    public var gemChance: Double {
        min(0.9, Balance.gemChance(lanternLevel: level(.lantern)) * (isVeinActive ? Balance.veinChanceMultiplier : 1))
    }

    /// Ritrovamenti di gemme attesi al secondo.
    public var expectedFindsPerSecond: Double {
        layersPerSecond * Double(Balance.blocksPerLayer) * gemChance
    }

    /// Gemme attese al secondo (statistica).
    public var expectedGemsPerSecond: Big {
        Big(expectedFindsPerSecond) * averageGemValue(depth: state.depth, geologist: level(.geologist))
    }

    func averageGemValue(depth: Int, geologist: Int) -> Big {
        Big(GemType.averageValue(depth: depth, geologist: geologist) * Balance.gemDepthFactor(depth))
            * Effects.geologistMultiplier(geologist)
    }

    public var currentHP: Big { Balance.hp(depth: state.depth) }

    public var layerProgress: Double {
        min(1, max(0, (state.layerDamage / currentHP).doubleValue))
    }

    public var biome: Biome { Biome.at(depth: state.depth) }

    public var crew: [Dwarf] { Dwarf.members(squadLevel: level(.squad)) }

    // MARK: Gemme nel mondo

    /// La gemma (se c'è) nel blocco `column` (0…2) dello strato `depth`. Deterministica.
    public func gem(atDepth depth: Int, column: Int) -> GemType? {
        guard (0..<Balance.blocksPerLayer).contains(column) else { return nil }
        let u = WorldHash.unit(depth, column, 99, seed: state.seed)
        guard u < gemChance else { return nil }
        return GemType.pick(WorldHash.unit(depth, column, 77, seed: state.seed), depth: depth, geologist: level(.geologist))
    }

    /// Valore di un ritrovamento: sempre un numero intero di gemme (almeno 1).
    public func gemValue(_ type: GemType, depth: Int) -> Big {
        let v = Big(type.value * Balance.gemDepthFactor(depth)) * Effects.geologistMultiplier(level(.geologist))
        return Big.max(.one, (v - Big(0.5)).ceiled)
    }

    // MARK: Simulazione

    public func tick(_ dt: Double) {
        guard !isPaused, dt > 0 else { return }
        state.playTime += dt
        tickEvents(dt)
        applyDamage(baseDPS * dt)

        if level(.dynamite) > 0 {
            state.dynamiteTimer += dt
            if state.dynamiteTimer >= Balance.dynamiteInterval {
                state.dynamiteTimer = 0
                // L'esplosione vale in media (moltiplicatore − 1) × base DPS per tutto l'intervallo.
                let extra = Effects.dynamiteMultiplier(level(.dynamite)) - .one
                emit(.explosion)
                applyDamage(baseDPS * extra * Balance.dynamiteInterval)
            }
        }
    }

    private func tickEvents(_ dt: Double) {
        if state.veinRemaining > 0 {
            state.veinRemaining -= dt
            if state.veinRemaining <= 0 {
                state.veinRemaining = 0
                state.nextVeinIn = Double.random(in: Balance.veinIntervalRange)
                emit(.veinEnded)
            }
        } else {
            state.nextVeinIn -= dt
            if state.nextVeinIn <= 0 {
                state.veinRemaining = Balance.veinDuration
                emit(.veinStarted)
            }
        }
    }

    /// Colpo manuale (clic sulla scena).
    public func manualHit() {
        guard !isPaused else { return }
        let damage = Big.max(damagePerSwing, dps * Balance.manualHitDPSFraction)
        state.manualHits += 1
        emit(.manualHit(damage: damage))
        applyDamage(damage)
        checkContracts()
    }

    func applyDamage(_ damage: Big) {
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
        let pixels = Balance.hp(depth: d) * Effects.cartMultiplier(level(.cart))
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
        advanceDepth(by: 1)
        checkContracts()
        emit(.layerBroken(depth: d, finds: finds, pixels: pixels))
    }

    /// Rompe in blocco gli strati coperti da `damage` (che include il danno sullo strato corrente).
    @discardableResult
    private func breakInBulk(damage: Big) -> (layers: Int, pixels: Big, gems: Big) {
        let d = state.depth
        let n = Balance.layersBreakable(damage: damage, from: d)
        guard n > 0 else { return (0, .zero, .zero) }
        let hpSum = Balance.hpSum(from: d, count: n)
        let pixels = hpSum * Effects.cartMultiplier(level(.cart))
        let finds = Double(n * Balance.blocksPerLayer) * Balance.gemChance(lanternLevel: level(.lantern))
        let gems = (Big(finds) * averageGemValue(depth: d + n / 2, geologist: level(.geologist))).ceiled
        state.layerDamage = damage - hpSum
        state.pixels += pixels
        state.totalPixels += pixels
        state.gems += gems
        state.totalGems += gems
        state.gemsFound[.quartz, default: 0] += Int(finds.rounded())
        state.layersBroken += n
        advanceDepth(by: n)
        checkContracts()
        return (n, pixels, gems)
    }

    private func advanceDepth(by n: Int) {
        let old = state.depth
        state.depth += n
        state.maxDepth = max(state.maxDepth, state.depth)
        for spec in UpgradeSpec.all where spec.unlockDepth > old && spec.unlockDepth <= state.depth {
            emit(.unlocked(spec.id))
        }
        let b = Biome.at(depth: state.depth)
        if b.startDepth > old { emit(.biomeEntered(b)) }
    }

    // MARK: Negozio

    public func isUnlocked(_ id: UpgradeID) -> Bool {
        state.maxDepth >= UpgradeSpec.spec(id).unlockDepth
    }

    public func cost(_ id: UpgradeID, count: Int = 1) -> Big {
        UpgradeSpec.spec(id).cost(level: level(id), count: count)
    }

    public func canAfford(_ id: UpgradeID, count: Int = 1) -> Bool {
        isUnlocked(id) && state.balance(UpgradeSpec.spec(id).currency) >= cost(id, count: count)
    }

    public func maxAffordable(_ id: UpgradeID) -> Int {
        let spec = UpgradeSpec.spec(id)
        return spec.maxAffordable(level: level(id), budget: state.balance(spec.currency))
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
        state.levels[id] = before + count
        state.purchases += count
        emit(.purchased(id, count: count))
        checkContracts()
        if id == .squad {
            for d in Dwarf.crew where d.joinsAtSquadLevel > before && d.joinsAtSquadLevel <= before + count {
                emit(.dwarfJoined(d))
            }
        }
        return true
    }

    // MARK: Offline, salvataggi

    /// Accredita il tempo passato dall'ultimo salvataggio (entro il limite dell'Ascensore).
    @discardableResult
    public func applyOffline(now: Date = Date()) -> OfflineReport? {
        let elapsed = now.timeIntervalSince(state.lastSaved)
        state.lastSaved = now
        guard elapsed > 1 else { return nil }
        let cap = Balance.offlineCap(elevatorLevel: level(.elevator))
        let credited = min(elapsed, cap)
        let gemsBefore = state.gems
        let pixelsBefore = state.totalPixels
        let r = breakInBulk(damage: state.layerDamage + dps * credited)
        if r.layers == 0 { state.layerDamage += dps * credited }
        state.nextVeinIn = max(0, state.nextVeinIn - credited)
        return OfflineReport(elapsed: elapsed, credited: credited, capped: elapsed > cap,
                             pixels: state.totalPixels - pixelsBefore, gems: state.gems - gemsBefore, layers: r.layers)
    }

    public func markSaved(_ now: Date = Date()) { state.lastSaved = now }

    /// Sostituisce la partita (import o reset).
    public func replaceState(_ new: GameState) {
        state = new
        refillContracts()
    }

    // MARK: Contratti della gilda

    /// Completa la lista dei contratti attivi.
    func refillContracts() {
        while state.contracts.count < Balance.activeContracts {
            state.contractSerial += 1
            let c = Contract.make(serial: state.contractSerial, excluding: Set(state.contracts.map(\.kind)),
                                  state: state, dps: dps, gemChance: Balance.gemChance(lanternLevel: level(.lantern)))
            state.contracts.append(c)
        }
    }

    private func checkContracts() {
        for i in state.contracts.indices where !state.contracts[i].announced && state.contracts[i].isComplete(state) {
            state.contracts[i].announced = true
            emit(.contractCompleted(state.contracts[i]))
        }
    }

    /// Riscuote un contratto completato e ne propone uno nuovo.
    @discardableResult
    public func claimContract(_ id: Int) -> Bool {
        guard let i = state.contracts.firstIndex(where: { $0.id == id }), state.contracts[i].isComplete(state) else { return false }
        let c = state.contracts.remove(at: i)
        let pixels = (pixelsPerSecond * c.rewardPixelSeconds).ceiled
        let gems = Big(Double(c.rewardGems))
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

    /// Premio in pixel che darebbe ora il contratto.
    public func pixelReward(_ c: Contract) -> Big { (pixelsPerSecond * c.rewardPixelSeconds).ceiled }
}
