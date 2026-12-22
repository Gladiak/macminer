import Foundation

/// Guild Contracts: short goals (a few minutes) with a reward in gems and pixels.
/// There are always `Balance.activeContracts` active; targets adapt to the current speed.
public enum ContractKind: String, Codable, Sendable, CaseIterable {
    case breakLayers, reachDepth, findGems, buyLevels, manualHits
}

public struct Contract: Codable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let kind: ContractKind
    public let target: Int
    /// Value of the stat when the contract was taken (for relative counters).
    public let baseline: Int
    public let rewardGems: Int
    /// Pixel reward, expressed in seconds of production at the time it is claimed.
    public let rewardPixelSeconds: Double
    /// Already announced as complete (so the notice isn't repeated).
    public var announced: Bool = false

    public var title: String {
        switch kind {
        case .breakLayers: "Break \(target) \(target == 1 ? "layer" : "layers")"
        case .reachDepth: "Reach \(target) m"
        case .findGems: "Find \(target) \(target == 1 ? "gem" : "gems")"
        case .buyLevels: "Buy \(target) \(target == 1 ? "level" : "levels")"
        case .manualHits: "Land \(target) pickaxe \(target == 1 ? "hit" : "hits")"
        }
    }

    /// Who in the Guild offers it (flavor).
    public var giver: String {
        switch kind {
        case .breakLayers: "Brunilda"
        case .reachDepth: "The Guild"
        case .findGems: "Ilsa"
        case .buyLevels: "Bofrik"
        case .manualHits: "Durgo"
        }
    }

    /// Current progress (capped at the target).
    public func progress(_ s: GameState) -> Int {
        let v: Int
        switch kind {
        case .breakLayers: v = s.layersBroken - baseline
        case .reachDepth: v = s.maxDepth
        case .findGems: v = s.gemFinds - baseline
        case .buyLevels: v = s.purchases - baseline
        case .manualHits: v = s.manualHits - baseline
        }
        return min(target, max(0, v))
    }

    public func isComplete(_ s: GameState) -> Bool { progress(s) >= target }

    public func fraction(_ s: GameState) -> Double {
        kind == .reachDepth
            ? min(1, max(0, Double(s.maxDepth - baseline) / Double(max(1, target - baseline))))
            : Double(progress(s)) / Double(max(1, target))
    }

    /// New contract, sized to a few minutes of play at the current speed
    /// (`dps`: damage per second; `gemChance`: chance per block without events).
    static func make(serial: Int, excluding: Set<ContractKind>, state s: GameState,
                     dps: Big, gemChance: Double) -> Contract {
        /// Layers broken in `seconds` seconds from here (layers get harder further down).
        func layers(in seconds: Double) -> Int {
            Balance.layersBreakable(damage: dps * seconds, from: s.depth)
        }
        let kinds = ContractKind.allCases.filter { !excluding.contains($0) }
        let u = WorldHash.unit(serial, 1, 4242, seed: s.seed)
        let kind = kinds[min(kinds.count - 1, Int(u * Double(kinds.count)))]
        let tier = s.contractsDone
        func round5(_ x: Double) -> Int { max(5, Int((x / 5).rounded()) * 5) }
        let target: Int
        let baseline: Int
        switch kind {
        case .breakLayers:
            target = round5(min(500, max(10, Double(layers(in: 150)))))
            baseline = s.layersBroken
        case .reachDepth:
            target = max(s.maxDepth, s.depth) + round5(min(250, max(5, Double(layers(in: 200)))))
            baseline = s.maxDepth
        case .findGems:
            target = min(25, max(2, Int((Double(layers(in: 240) * Balance.blocksPerLayer) * gemChance).rounded())))
            baseline = s.gemFinds
        case .buyLevels:
            target = min(10, 3 + tier / 5)
            baseline = s.purchases
        case .manualHits:
            target = min(150, 20 + 5 * tier)
            baseline = s.manualHits
        }
        return Contract(id: serial, kind: kind, target: target, baseline: baseline,
                        rewardGems: 2 + min(tier, 40) / 3,
                        rewardPixelSeconds: 30 + 6 * Double(min(tier, 40)))
    }
}
