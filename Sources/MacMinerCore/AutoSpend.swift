import Foundation

/// "Auto Spend best": runs the whole mine while the popover is closed. Design and numbers: workbook §5b.
public enum AutoSpend {
    /// Seconds between two rounds.
    public static let interval = 10.0
    /// The Elevator and Bofrik only help while the app is closed: bought when they cost at most this much income.
    static let offlineBuySeconds = 300.0
}

extension GameEngine {
    /// Seconds the best pixel purchase takes to earn its price back.
    var bestPixelPayback: Double {
        let upgrade = bestBuy(in: .pixels).flatMap { buyScore($0) } ?? 0
        let best = Dwarf.crew.compactMap { trainingScore($0) }.reduce(upgrade, max)
        guard best > 0 else { return .infinity }
        return 1 / (best * pixelsPerSecond.doubleValue)
    }

    /// The Round of ale is ready and pays back sooner than any purchase: save for it before buying anything else.
    /// Early in a run purchases pay back in minutes, and stopping them for the ale would slow the crew down.
    var isSavingForAle: Bool {
        !isAleActive && state.aleCooldown <= 0 && !aleCost.isZero && bestPixelPayback >= Tavern.aleDuration
    }

    /// One round of the automatic player: contracts and Maggra's pack, Core Shards, specialists and ale, the best
    /// purchases in each currency, the offline upgrades when they are small change, and a new expedition.
    /// The Rebirth is never automatic: it resets the run.
    @discardableResult
    public func autoSpend() -> SpendReport {
        guard !isPaused else { return SpendReport() }
        var r = SpendReport()
        // Cheapest node first, as in the Rebirth simulation.
        while let node = ShardNode.allCases.filter({ canBuy($0) }).min(by: {
            $0.cost(level: shardLevel($0)) < $1.cost(level: shardLevel($1))
        }), buy(node) { r.add(node.name) }

        if isSavingForAle, drinkAle() { r.rounds += 1 }
        r.merge(spendBest(pixels: !isSavingForAle))

        if cost(.elevator) <= expectedGemsPerSecond * AutoSpend.offlineBuySeconds, buy(.elevator) {
            r.add(UpgradeSpec.spec(.elevator).name)
        }
        for d in Dwarf.crew where DwarfAbility.of(dwarf: d.id) == .offline {
            if trainingCost(d) <= pixelsPerSecond * AutoSpend.offlineBuySeconds, train(d) { r.add(d.name) }
        }
        // Three finds an hour: the short scout is the best one when the next departure is never late.
        if startExpedition(.short) { r.expeditionsSent += 1 }
        return r
    }
}
