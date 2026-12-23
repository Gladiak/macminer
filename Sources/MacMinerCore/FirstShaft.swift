import Foundation

/// The buildings of the Village. In the first shaft they open one at a time, as there is something to do in them.
public enum Building: String, CaseIterable, Sendable {
    case tavern, forge, expeditions, guildHall, shards, journal, museum
}

/// The first shaft of a new player: one new thing at a time. After a Rebirth, or deeper than this, nothing here applies.
public enum FirstShaft {
    /// Meters at which each thing turns up.
    static let weakSpot = 10, tavern = 30, journal = 60, fork = 80, guildHall = 100, stories = 100, museum = 110
    /// The quantities of a purchase (×10, MAX) come after this many.
    static let quantities = 10
    /// From here on the crew has nothing left to explain.
    static let grownUp = 140
    /// From here on it says that the window can be closed.
    static let goodbye = 40
}

/// The next step, said by the crew. It follows from the game alone: done, it goes away and never comes back.
public enum Nudge: Sendable, Equatable, CaseIterable {
    case click, pickaxe, lantern, weakSpot, contract, train, orders, goodbye

    public var text: String {
        switch self {
        case .click: "Click the rock. Every hit helps."
        case .pickaxe: "Enough pixels for a better Pickaxe."
        case .lantern: "Gems! A Lantern will find you more."
        case .weakSpot: "See the ring? The rock is weak there."
        case .contract: "A contract is done. Collect it in Contracts."
        case .train: "The Tavern is open, in the Village."
        case .orders: "The crew takes orders now, in the Shop."
        case .goodbye: "Close the window when you like. We dig on."
        }
    }
}

extension GameEngine {
    /// Nobody has seen a second shaft yet.
    var isFirstShaft: Bool { state.rebirths == 0 && state.lifetimeShards == 0 }

    private func reached(_ depth: Int) -> Bool { !isFirstShaft || state.deepestEver >= depth }

    public func isOpen(_ b: Building) -> Bool {
        switch b {
        case .tavern: reached(FirstShaft.tavern)
        case .forge: isForgeOpen || reached(Hire.smith.depth)
        case .expeditions: isExpeditionOpen || reached(Hire.scout.depth)
        case .guildHall: reached(FirstShaft.guildHall)
        case .shards: reached(Rebirth.minDepth)
        case .journal: reached(FirstShaft.journal)
        case .museum: reached(FirstShaft.museum)
        }
    }

    /// When a closed building opens.
    public func opening(of b: Building) -> String {
        switch b {
        case .tavern: "Opens at \(FirstShaft.tavern) m"
        case .forge: "Opens at \(Hire.smith.depth) m, with a smith"
        case .expeditions: "Opens at \(Hire.scout.depth) m, with a scout"
        case .guildHall: "Opens at \(FirstShaft.guildHall) m, with the first guardian"
        case .shards: "Opens at \(Rebirth.minDepth) m, with your first Rebirth"
        case .journal: "Opens at \(FirstShaft.journal) m"
        case .museum: "Opens at \(FirstShaft.museum) m"
        }
    }

    var areWeakSpotsOpen: Bool { reached(FirstShaft.weakSpot) }
    var areForksOpen: Bool { reached(FirstShaft.fork) }
    var areStoriesOpen: Bool { reached(FirstShaft.stories) }
    /// ×10 and MAX in the Shop.
    public var areQuantitiesOpen: Bool { !isFirstShaft || state.purchases >= FirstShaft.quantities }
    /// Whether gems mean something already: the Shop recommends nothing that costs them before the first.
    public var knowsGems: Bool { !isFirstShaft || state.gemFinds > 0 || !state.gems.isZero || state.contractsDone > 0 }

    public var nudge: Nudge? {
        guard isFirstShaft, state.late.trial == nil, !isPaused, state.deepestEver < FirstShaft.grownUp else { return nil }
        if state.purchases == 0 {
            if canAfford(.pickaxe) { return .pickaxe }
            return state.manualHits == 0 ? .click : nil
        }
        if level(.lantern) == 0, canAfford(.lantern) { return .lantern }
        if weakSpot != nil, streak == 0, state.deepestEver < FirstShaft.goodbye { return .weakSpot }
        if state.contractsDone == 0, contractsReady > 0 { return .contract }
        if isOpen(.tavern), state.dwarfLevels.values.allSatisfy({ $0 == 0 }), Dwarf.crew.contains(where: canTrain) { return .train }
        if guardian != nil { return nil }
        if areOrdersOpen { return state.order == .steady ? .orders : nil }
        return (FirstShaft.goodbye..<FirstShaft.guildHall).contains(state.deepestEver) ? .goodbye : nil
    }
}
