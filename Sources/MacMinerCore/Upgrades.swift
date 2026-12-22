import Foundation

public enum UpgradeID: String, CaseIterable, Codable, Sendable, Identifiable {
    case pickaxe, squad, cart, lantern, drill, dynamite, geologist, elevator
    public var id: String { rawValue }
}

public struct UpgradeSpec: Sendable {
    public let id: UpgradeID
    public let name: String
    public let baseCost: Double
    public let unlockDepth: Int
    /// Crescita aggiuntiva del costo per livello (per effetti con un tetto, es. Lanterna).
    public let extraGrowth: Double

    public static let all: [UpgradeSpec] = [
        UpgradeSpec(id: .pickaxe, name: "Piccone", baseCost: 3, unlockDepth: 0, extraGrowth: 1),
        UpgradeSpec(id: .squad, name: "Squadra di nani", baseCost: 5, unlockDepth: 0, extraGrowth: 1),
        UpgradeSpec(id: .cart, name: "Carrello", baseCost: 8, unlockDepth: 0, extraGrowth: 1),
        UpgradeSpec(id: .lantern, name: "Lanterna", baseCost: 15, unlockDepth: 0, extraGrowth: 1.15),
        UpgradeSpec(id: .drill, name: "Trivella", baseCost: 10, unlockDepth: 100, extraGrowth: 1),
        UpgradeSpec(id: .dynamite, name: "Dinamite", baseCost: 15, unlockDepth: 200, extraGrowth: 1),
        UpgradeSpec(id: .geologist, name: "Geologo", baseCost: 20, unlockDepth: 350, extraGrowth: 1),
        UpgradeSpec(id: .elevator, name: "Ascensore", baseCost: 25, unlockDepth: 500, extraGrowth: 1.6),
    ]

    public static func spec(_ id: UpgradeID) -> UpgradeSpec {
        all.first { $0.id == id }!
    }

    /// Costo del livello successivo, dati il livello attuale e gli acquisti totali fatti finora.
    /// Sempre in gemme intere (arrotondato per eccesso): il prezzo mostrato è esattamente quello da pagare.
    public func cost(level: Int, purchases: Int) -> Big {
        (Big(baseCost)
            * Big.pow(Balance.costInflation, Double(purchases))
            * Big(pow(Double(1 + level), Balance.ownCostPower))
            * Big.pow(extraGrowth, Double(level))).ceiled
    }

    /// Costo totale di `count` livelli comprati di fila (ogni acquisto fa salire l'inflazione).
    public func cost(level: Int, purchases: Int, count: Int) -> Big {
        var total = Big.zero
        for i in 0..<max(0, count) {
            total += cost(level: level + i, purchases: purchases + i)
        }
        return total
    }

    /// Quanti livelli si possono comprare con `budget` (massimo `limit`).
    public func maxAffordable(level: Int, purchases: Int, budget: Big, limit: Int = 1000) -> Int {
        var total = Big.zero
        var n = 0
        while n < limit {
            let next = total + cost(level: level + n, purchases: purchases + n)
            if next > budget { break }
            total = next
            n += 1
        }
        return n
    }
}

/// Effetti dei livelli. Ogni effetto "di reddito" vale al massimo ρ per livello (vedi `Balance`).
public enum Effects {
    static func rho(_ level: Int) -> Big { Big.pow(Balance.costInflation, Double(level)) }

    /// Danno di un colpo di piccone.
    public static func damagePerSwing(pickaxe: Int) -> Big { Big(Balance.baseDamage) * rho(pickaxe) }
    /// Colpi al secondo della squadra.
    public static func swingsPerSecond(squad: Int) -> Big { rho(squad) }
    public static func drillMultiplier(_ level: Int) -> Big { rho(level) }
    /// Moltiplicatore medio della dinamite (esplosioni ogni 30 s).
    public static func dynamiteMultiplier(_ level: Int) -> Big { rho(level) }
    /// Moltiplicatore del valore di gemme e pixel.
    public static func cartMultiplier(_ level: Int) -> Big { rho(level) }
    public static func geologistMultiplier(_ level: Int) -> Big { rho(level) }

    /// Descrizione dell'effetto al livello dato, per il negozio.
    public static func describe(_ id: UpgradeID, level l: Int) -> String {
        switch id {
        case .pickaxe:
            return "\(NumberFormat.short(damagePerSwing(pickaxe: l))) danno a colpo · \(PickaxeTier.at(level: l).name)"
        case .squad:
            let n = Dwarf.members(squadLevel: l).count
            let next = Dwarf.crew.first { $0.joinsAtSquadLevel > l }
            var s = "\(NumberFormat.multiplier(swingsPerSecond(squad: l))) colpi/s · \(n) nan\(n == 1 ? "o" : "i")"
            if let next { s += " · \(next.name.split(separator: " ").first ?? "") a Lv \(next.joinsAtSquadLevel)" }
            return s
        case .cart:
            return "Gemme e pixel \(NumberFormat.multiplier(cartMultiplier(l)))"
        case .lantern:
            return "\(NumberFormat.percent(Balance.gemChance(lanternLevel: l))) gemme per blocco · luce più ampia"
        case .drill:
            return "Danno \(NumberFormat.multiplier(drillMultiplier(l))) con la trivella"
        case .dynamite:
            return l == 0 ? "Esplosione ogni 30 s" : "Scavo \(NumberFormat.multiplier(dynamiteMultiplier(l))) · un'esplosione ogni 30 s"
        case .geologist:
            return "Gemme \(NumberFormat.multiplier(geologistMultiplier(l))) · più gemme rare"
        case .elevator:
            return "Progresso offline fino a \(Int(Balance.offlineCap(elevatorLevel: l) / 3600)) h"
        }
    }
}

/// Materiale del piccone: cambia ogni 10 livelli (solo estetica).
public enum PickaxeTier: Int, CaseIterable, Sendable {
    case wood, stone, iron, gold, diamond, obsidian

    public static func at(level: Int) -> PickaxeTier {
        PickaxeTier(rawValue: min(level / 10, PickaxeTier.allCases.count - 1)) ?? .wood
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
