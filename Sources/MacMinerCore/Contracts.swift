import Foundation

/// Contratti della gilda: obiettivi brevi (pochi minuti) con premio in gemme e pixel.
/// Ce ne sono sempre `Balance.activeContracts` attivi; i bersagli si adattano alla velocità attuale.
public enum ContractKind: String, Codable, Sendable, CaseIterable {
    case breakLayers, reachDepth, findGems, buyLevels, manualHits
}

public struct Contract: Codable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let kind: ContractKind
    public let target: Int
    /// Valore della statistica quando il contratto è stato preso (per i contatori relativi).
    public let baseline: Int
    public let rewardGems: Int
    /// Premio in pixel, espresso in secondi di produzione al momento della riscossione.
    public let rewardPixelSeconds: Double
    /// Già segnalato come completato (per non ripetere l'avviso).
    public var announced: Bool = false

    public var title: String {
        switch kind {
        case .breakLayers: "Rompi \(target) strati"
        case .reachDepth: "Raggiungi \(target) m"
        case .findGems: "Trova \(target) gemm\(target == 1 ? "a" : "e")"
        case .buyLevels: "Compra \(target) livelli"
        case .manualHits: "Dai \(target) colpi di piccone"
        }
    }

    /// Chi della gilda lo propone (sapore).
    public var giver: String {
        switch kind {
        case .breakLayers: "Brunilda"
        case .reachDepth: "La gilda"
        case .findGems: "Ilsa"
        case .buyLevels: "Bofrik"
        case .manualHits: "Durgo"
        }
    }

    /// Avanzamento attuale (fermo al bersaglio).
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

    /// Nuovo contratto, dimensionato su pochi minuti di gioco alla velocità attuale
    /// (`dps`: danno al secondo; `gemChance`: probabilità per blocco senza eventi).
    static func make(serial: Int, excluding: Set<ContractKind>, state s: GameState,
                     dps: Big, gemChance: Double) -> Contract {
        /// Strati che si rompono in `seconds` secondi da qui (gli strati diventano più duri scendendo).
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
