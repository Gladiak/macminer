import Foundation

/// What "Spend best" did: purchases by name, contracts claimed, and what it is saving for.
public struct SpendReport: Sendable, Equatable {
    /// Purchases by name, in the order of their first purchase.
    public var bought: [(name: String, count: Int)] = []
    public var contractsClaimed = 0
    /// Maggra's pack, if "Spend best" opened it.
    public var expedition: ExpeditionLoot?
    /// The best next purchase that could not be afforded, with the amount still missing.
    public var savingFor: (name: String, missing: Big, gems: Bool)?

    /// Only "Auto Spend best" pours a round and sends Maggra away.
    public var rounds = 0
    public var expeditionsSent = 0

    public init() {}

    public var purchases: Int { bought.reduce(0) { $0 + $1.count } }

    mutating func add(_ name: String) {
        if let i = bought.firstIndex(where: { $0.name == name }) { bought[i].count += 1 } else { bought.append((name, 1)) }
    }

    /// Adds what a later round did; what it is saving for is the latest.
    public mutating func merge(_ o: SpendReport) {
        for (name, count) in o.bought {
            if let i = bought.firstIndex(where: { $0.name == name }) { bought[i].count += count } else { bought.append((name, count)) }
        }
        contractsClaimed += o.contractsClaimed
        rounds += o.rounds
        expeditionsSent += o.expeditionsSent
        expedition = o.expedition ?? expedition
        savingFor = o.savingFor
    }

    public static func == (a: SpendReport, b: SpendReport) -> Bool {
        a.bought.map(\.name) == b.bought.map(\.name) && a.bought.map(\.count) == b.bought.map(\.count)
            && a.contractsClaimed == b.contractsClaimed && a.expedition == b.expedition
            && a.rounds == b.rounds && a.expeditionsSent == b.expeditionsSent
    }
}

/// A companion game is opened now and then: these helpers say what is waiting and spend it in one click.
extension GameEngine {
    /// Completed contracts not yet claimed.
    public var contractsReady: Int { state.contracts.filter { $0.isComplete(state) }.count }

    /// Something to collect: the menu bar shows a dot.
    public var needsAttention: Bool { contractsReady > 0 || canRebirth || isExpeditionBack }

    /// Claims the completed contracts and Maggra's pack, then buys the best purchase in each currency for as long as it is
    /// affordable, and stops to save up when it is not (the "Best buy!" rule). Pixels go to upgrades and
    /// dwarf training, gems to upgrades and Forge inlays; specialists are hired as soon as possible.
    /// The Elevator and the Round of ale are left to the player.
    /// `tavern` and `forge` exist for the simulations that compare the game without those features;
    /// `pixels: false` leaves upgrades and training alone while pixels are being saved ("Auto Spend best").
    @discardableResult
    public func spendBest(tavern: Bool = true, forge: Bool = true, claimContracts: Bool = true, pixels: Bool = true) -> SpendReport {
        var r = SpendReport()
        if claimContracts {
            for c in state.contracts where c.isComplete(state) { if claimContract(c.id) { r.contractsClaimed += 1 } }
            r.expedition = claimExpedition()
        }
        if tavern {
            for h in Hire.allCases where canHire(h) && (forge || h != .smith) { hire(h); r.add(h.name) }
        }
        while pixels {
            let up = bestBuy(in: .pixels)
            let upScore = up.flatMap { buyScore($0) } ?? 0
            if tavern, let best = Dwarf.crew.compactMap({ d in trainingScore(d).map { (d, $0) } }).max(by: { $0.1 < $1.1 }),
               best.1 > upScore {
                guard train(best.0) else {
                    r.savingFor = (best.0.name, trainingCost(best.0) - state.pixels, false)
                    break
                }
                r.add(best.0.name)
                continue
            }
            guard let up else { break }
            guard buy(up) else {
                r.savingFor = (UpgradeSpec.spec(up).name, cost(up) - state.pixels, false)
                break
            }
            r.add(UpgradeSpec.spec(up).name)
        }
        while true {
            let up = bestBuy(in: .gems)
            let upScore = up.flatMap { buyScore($0) } ?? 0
            if forge, let best = bestInlay(), best.score > upScore {
                guard inlay(best.gem, socket: best.socket) else {
                    if r.savingFor == nil {
                        r.savingFor = ("\(best.gem.name) inlay", inlayCost(best.gem, socket: best.socket) - state.gems, true)
                    }
                    break
                }
                r.add("\(best.gem.name) inlay")
                continue
            }
            guard let up else { break }
            guard buy(up) else {
                if r.savingFor == nil { r.savingFor = (UpgradeSpec.spec(up).name, cost(up) - state.gems, true) }
                break
            }
            r.add(UpgradeSpec.spec(up).name)
        }
        return r
    }

    /// What "Spend best" would buy right now, without buying it.
    public func spendPreview() -> SpendReport {
        GameEngine(state: state).spendBest()
    }
}
