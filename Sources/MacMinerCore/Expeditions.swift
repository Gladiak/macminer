import Foundation

/// An expedition led by Maggra Deepdelve: real time away, a pack of rare gems back. Design: workbook §5b.
public enum Expedition: Int, CaseIterable, Codable, Sendable, Identifiable {
    case short, deep, night
    /// Where a map leads.
    case map

    /// The ones always on offer.
    public static let usual: [Expedition] = [.short, .deep, .night]

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .short: "Short scout"
        case .deep: "Deep survey"
        case .night: "Night march"
        case .map: "Treasure hunt"
        }
    }

    /// Seconds away.
    public var length: Double {
        switch self {
        case .short: 3600
        case .deep: 4 * 3600
        case .night: 8 * 3600
        case .map: 2 * 3600
        }
    }

    /// Rare gems brought back.
    public var finds: Int {
        switch self {
        case .short: 3
        case .deep: 10
        case .night: 18
        case .map: 4
        }
    }

    /// Only rare gems come back, with these weights before the rarity shift.
    static let lootWeights: [GemType: Double] = [.sapphire: 50, .emerald: 30, .amethyst: 15, .diamond: 5]
}

/// What an expedition brought back, or a work shift earned.
public struct ExpeditionLoot: Sendable, Equatable {
    public let found: [GemType: Int]
    public let gems: Big
}

extension GameEngine {
    public var isExpeditionOpen: Bool { isHired(.scout) }

    /// The expedition under way or back, if any.
    public var currentExpedition: Expedition? {
        state.expeditionLength > 0 ? Expedition.allCases.first { $0.length == state.expeditionLength } : nil
    }

    public var isExpeditionAway: Bool { currentExpedition != nil && state.expeditionRemaining > 0 }
    public var isExpeditionBack: Bool { currentExpedition != nil && state.expeditionRemaining <= 0 }

    public var canStartExpedition: Bool { isExpeditionOpen && currentExpedition == nil }

    /// Rare gem weights for the pack: the same rarity shift as in the mine (Geologist and Ilsa).
    func expeditionWeights() -> [(GemType, Double)] {
        GemType.allCases.compactMap { g in
            Expedition.lootWeights[g].map { (g, $0 * (1 + 0.05 * Double(rarityLevel) * Double(g.rawValue))) }
        }
    }

    /// The pack of the expedition under way, decided by the seed and the expedition's number.
    public func expeditionLoot() -> ExpeditionLoot? {
        currentExpedition.map { rareLoot(count: finds(of: $0) + letterGems, serial: state.expeditionSerial, salt: 55) }
    }

    /// `count` rare gems picked by the seed, valued at the deepest point ever reached.
    func rareLoot(count: Int, serial: Int, salt: UInt64) -> ExpeditionLoot {
        let w = expeditionWeights()
        let total = w.reduce(0) { $0 + $1.1 }
        var found: [GemType: Int] = [:]
        var gems = Big.zero
        let depth = state.deepestEver
        for i in 0..<count {
            var u = WorldHash.unit(serial, i, salt, seed: state.seed) * total
            var pick = GemType.sapphire
            for (g, wi) in w {
                u -= wi
                if u < 0 { pick = g; break }
            }
            found[pick, default: 0] += 1
            gems += gemValue(pick, depth: depth)
        }
        return ExpeditionLoot(found: found, gems: gems)
    }
}
