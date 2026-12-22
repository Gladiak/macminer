import Foundation

public enum UpgradeID: String, CaseIterable, Codable, Sendable, Identifiable {
    case pickaxe, squad, cart, lantern, drill, dynamite, geologist, elevator
    public var id: String { rawValue }
}

/// Le due monete: i pixel (scavo, continui) e le gemme (rare, per i potenziamenti speciali).
public enum Currency: String, Codable, Sendable {
    case pixels, gems
}

public struct UpgradeSpec: Sendable {
    public let id: UpgradeID
    public let name: String
    public let currency: Currency
    public let baseCost: Double
    /// Crescita del costo per livello nei primi `Balance.steepLevels` livelli…
    public let growth: Double
    /// …e oltre (più dolce: evita il muro nel lungo periodo).
    public let lateGrowth: Double
    public let unlockDepth: Int

    public static let all: [UpgradeSpec] = [
        UpgradeSpec(id: .pickaxe, name: "Piccone", currency: .pixels, baseCost: 50, growth: 1.75, lateGrowth: 1.25, unlockDepth: 0),
        UpgradeSpec(id: .squad, name: "Squadra di nani", currency: .pixels, baseCost: 140, growth: 1.77, lateGrowth: 1.26, unlockDepth: 0),
        UpgradeSpec(id: .cart, name: "Carrello", currency: .pixels, baseCost: 350, growth: 1.79, lateGrowth: 1.27, unlockDepth: 0),
        UpgradeSpec(id: .lantern, name: "Lanterna", currency: .gems, baseCost: 3, growth: 1.6, lateGrowth: 1.35, unlockDepth: 0),
        UpgradeSpec(id: .drill, name: "Trivella", currency: .pixels, baseCost: 15_000, growth: 1.81, lateGrowth: 1.28, unlockDepth: 100),
        UpgradeSpec(id: .dynamite, name: "Dinamite", currency: .gems, baseCost: 8, growth: 1.6, lateGrowth: 1.35, unlockDepth: 200),
        UpgradeSpec(id: .geologist, name: "Geologo", currency: .gems, baseCost: 15, growth: 1.7, lateGrowth: 1.4, unlockDepth: 350),
        UpgradeSpec(id: .elevator, name: "Ascensore", currency: .gems, baseCost: 20, growth: 2.0, lateGrowth: 2.0, unlockDepth: 500),
    ]

    public static func spec(_ id: UpgradeID) -> UpgradeSpec {
        all.first { $0.id == id }!
    }

    /// Costo del livello successivo, dato il livello attuale. Sempre intero (arrotondato per eccesso):
    /// il prezzo mostrato è esattamente quello da pagare.
    public func cost(level: Int) -> Big {
        let steep = min(level, Balance.steepLevels)
        let late = max(0, level - Balance.steepLevels)
        return (Big(baseCost) * Big.pow(growth, Double(steep)) * Big.pow(lateGrowth, Double(late))).ceiled
    }

    /// Costo totale di `count` livelli comprati di fila.
    public func cost(level: Int, count: Int) -> Big {
        var total = Big.zero
        for i in 0..<max(0, count) { total += cost(level: level + i) }
        return total
    }

    /// Quanti livelli si possono comprare con `budget` (massimo `limit`).
    public func maxAffordable(level: Int, budget: Big, limit: Int = 1000) -> Int {
        var total = Big.zero
        var n = 0
        while n < limit {
            let next = total + cost(level: level + n)
            if next > budget { break }
            total = next
            n += 1
        }
        return n
    }
}

/// Effetti dei livelli: ogni livello aggiunge una quota fissa, e ai traguardi
/// (`Balance.milestones`) l'effetto raddoppia. Così i primi acquisti si sentono subito
/// e i traguardi sono salti visibili.
public enum Effects {
    /// Quanti traguardi ha superato il livello `level`.
    public static func milestonesReached(_ level: Int) -> Int {
        Balance.milestones.prefix { $0 <= level }.count
    }

    /// Il prossimo traguardo oltre il livello attuale.
    public static func nextMilestone(after level: Int) -> Int {
        Balance.milestones.first { $0 > level } ?? (level + 50)
    }

    /// (1 + passo × livello) × 2^traguardi.
    static func stepped(_ level: Int, step: Double) -> Big {
        Big(1 + step * Double(level)) * Big.pow(2, Double(milestonesReached(level)))
    }

    /// Danno di un colpo di piccone.
    public static func damagePerSwing(pickaxe l: Int) -> Big { Big(Balance.baseDamage) * stepped(l, step: 0.75) }
    /// Colpi al secondo della squadra.
    public static func swingsPerSecond(squad l: Int) -> Big { stepped(l, step: 0.3) }
    /// Moltiplicatore dei pixel raccolti.
    public static func cartMultiplier(_ l: Int) -> Big { stepped(l, step: 0.5) }
    /// Moltiplicatore del danno della trivella.
    public static func drillMultiplier(_ l: Int) -> Big { l == 0 ? .one : stepped(l, step: 0.1) }
    /// Secondi di scavo che vale ogni esplosione (una ogni `Balance.dynamiteInterval`).
    public static func dynamiteSeconds(_ l: Int) -> Big {
        l == 0 ? .zero : Big(Balance.dynamiteInterval * 0.2) * stepped(l - 1, step: 1)
    }
    /// Moltiplicatore medio del DPS dovuto alla dinamite.
    public static func dynamiteMultiplier(_ l: Int) -> Big { .one + dynamiteSeconds(l) / Balance.dynamiteInterval }
    /// Moltiplicatore del valore delle gemme.
    public static func geologistMultiplier(_ l: Int) -> Big { stepped(l, step: 0.25) }
}

/// Materiale del piccone: cambia a ogni traguardo (insieme al raddoppio del danno).
public enum PickaxeTier: Int, CaseIterable, Sendable {
    case wood, stone, iron, gold, diamond, obsidian

    public static func at(level: Int) -> PickaxeTier {
        PickaxeTier(rawValue: min(Effects.milestonesReached(level), PickaxeTier.allCases.count - 1)) ?? .wood
    }

    public var name: String {
        switch self {
        case .wood: "Legno"
        case .stone: "Pietra"
        case .iron: "Ferro"
        case .gold: "Oro"
        case .diamond: "Diamante"
        case .obsidian: "Ossidiana"
        }
    }
}
