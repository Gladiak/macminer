import Foundation

/// "Spend best": runs the whole mine, at a click or by itself while the popover is closed. Design and numbers: workbook §5b.
public enum AutoSpend {
    /// Seconds between two rounds.
    public static let interval = 10.0
    /// The Elevator and Bofrik only help while the app is closed: bought when they cost at most this much income.
    static let offlineBuySeconds = 300.0
}

extension GameEngine {
    /// Seconds the best pixel purchase takes to earn its price back.
    var bestPixelPayback: Double {
        let upgrade = bestBuy(in: .pixels).flatMap { buyScore($0) } ?? .zero
        let best = Dwarf.crew.compactMap { trainingScore($0) }.reduce(upgrade, Big.max)
        guard !best.isZero else { return .infinity }
        return (.one / (best * pixelsPerSecond)).doubleValue
    }

    /// The Round of ale is ready and pays back sooner than any purchase: save for it before buying anything else.
    /// Early in a run purchases pay back in minutes, and stopping them for the ale would slow the crew down.
    var isSavingForAle: Bool {
        state.oath != .dryTavern && !isAleActive && state.aleCooldown <= 0 && !aleCost.isZero && bestPixelPayback >= Tavern.aleDuration
    }

    /// One round of "Spend best", the button and the automatic player alike: contracts and Maggra's pack, Core Shards, specialists and ale, the best
    /// purchases in each currency, the offline upgrades when they are small change, and a new expedition.
    /// The Rebirth is never automatic: it resets the run.
    /// `byHand` (the button) works with the game paused and also collects the pack of a finished work shift, which
    /// the automatic player leaves there with the lamp on: it is a signal for the player.
    @discardableResult
    public func autoSpend(byHand: Bool = false) -> SpendReport {
        guard byHand || !isPaused else { return SpendReport() }
        var r = SpendReport()
        // Cheapest node first, as in the Rebirth simulation.
        while true {
            let node = ShardNode.allCases.filter { canBuy($0) }.min { $0.cost(level: shardLevel($0)) < $1.cost(level: shardLevel($1)) }
            let branch = MasteryNode.allCases.filter { canBuy($0) }.min { $0.cost(level: level($0)) < $1.cost(level: level($1)) }
            if let branch, node.map({ branch.cost(level: level(branch)) <= $0.cost(level: shardLevel($0)) }) ?? true {
                buy(branch)
                r.add(branch.name)
            } else if let node {
                buy(node)
                r.add(node.name)
            } else { break }
        }

        if isSavingForAle, drinkAle() { r.rounds += 1 }
        r.merge(spendBest(pixels: !isSavingForAle, shift: byHand))
        if isSavingForAle { r.savingFor = ("a round of ale", aleCost - state.pixels, false) }

        if cost(.elevator) <= expectedGemsPerSecond * AutoSpend.offlineBuySeconds, buy(.elevator) {
            r.add(UpgradeSpec.spec(.elevator).name)
        }
        for d in Dwarf.crew where DwarfAbility.of(dwarf: d.id) == .offline {
            if trainingCost(d) <= pixelsPerSecond * AutoSpend.offlineBuySeconds, train(d) { r.add(d.name) }
        }
        // Three finds an hour: the short scout is the best one when the next departure is never late.
        // A map first: what is at the end of it is worth the trip.
        if followMap() || startExpedition(.short) { r.expeditionsSent += 1 }
        return r
    }
}
