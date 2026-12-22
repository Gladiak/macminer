import Foundation

public enum UpgradeID: String, CaseIterable, Codable, Sendable, Identifiable {
    case pickaxe, squad, cart, lantern, drill, dynamite, geologist, elevator
    public var id: String { rawValue }
}

/// The two currencies: pixels (digging, steady) and gems (rare, for the special upgrades).
public enum Currency: String, Codable, Sendable {
    case pixels, gems
}

public struct UpgradeSpec: Sendable {
    public let id: UpgradeID
    public let name: String
    public let currency: Currency
    public let baseCost: Double
    /// Cost growth per level for the first `Balance.steepLevels` levels…
    public let growth: Double
    /// …and beyond (gentler: avoids a wall in the long run).
    public let lateGrowth: Double
    public let unlockDepth: Int

    public static let all: [UpgradeSpec] = [
        UpgradeSpec(id: .pickaxe, name: "Pickaxe", currency: .pixels, baseCost: 50, growth: 1.75, lateGrowth: 1.25, unlockDepth: 0),
        UpgradeSpec(id: .squad, name: "Dwarf Crew", currency: .pixels, baseCost: 140, growth: 1.77, lateGrowth: 1.26, unlockDepth: 0),
        UpgradeSpec(id: .cart, name: "Minecart", currency: .pixels, baseCost: 350, growth: 1.79, lateGrowth: 1.27, unlockDepth: 0),
        UpgradeSpec(id: .lantern, name: "Lantern", currency: .gems, baseCost: 3, growth: 1.6, lateGrowth: 1.35, unlockDepth: 0),
        UpgradeSpec(id: .drill, name: "Drill", currency: .pixels, baseCost: 15_000, growth: 1.81, lateGrowth: 1.28, unlockDepth: 100),
        UpgradeSpec(id: .dynamite, name: "Dynamite", currency: .gems, baseCost: 8, growth: 1.6, lateGrowth: 1.35, unlockDepth: 200),
        UpgradeSpec(id: .geologist, name: "Geologist", currency: .gems, baseCost: 15, growth: 1.7, lateGrowth: 1.4, unlockDepth: 350),
        UpgradeSpec(id: .elevator, name: "Elevator", currency: .gems, baseCost: 20, growth: 2.0, lateGrowth: 2.0, unlockDepth: 500),
    ]

    public static func spec(_ id: UpgradeID) -> UpgradeSpec {
        all.first { $0.id == id }!
    }

    /// Cost of the next level, given the current level. Always a whole number (rounded up):
    /// the price shown is exactly the price paid.
    public func cost(level: Int) -> Big {
        let steep = min(level, Balance.steepLevels)
        let late = max(0, level - Balance.steepLevels)
        return (Big(baseCost) * Big.pow(growth, Double(steep)) * Big.pow(lateGrowth, Double(late))).ceiled
    }

    /// Total cost of `count` levels bought in a row.
    public func cost(level: Int, count: Int) -> Big {
        var total = Big.zero
        for i in 0..<max(0, count) { total += cost(level: level + i) }
        return total
    }

    /// How many levels `budget` can buy (at most `limit`).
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

/// Level effects: each level adds a fixed amount, and at milestones
/// (`Balance.milestones`) the effect doubles. Early purchases are felt right away
/// and milestones are visible jumps.
public enum Effects {
    /// How many milestones level `level` has passed.
    public static func milestonesReached(_ level: Int) -> Int {
        Balance.milestones.prefix { $0 <= level }.count
    }

    /// The next milestone after the current level.
    public static func nextMilestone(after level: Int) -> Int {
        Balance.milestones.first { $0 > level } ?? (level + 50)
    }

    /// (1 + step × level) × 2^milestones.
    static func stepped(_ level: Int, step: Double) -> Big {
        Big(1 + step * Double(level)) * Big.pow(2, Double(milestonesReached(level)))
    }

    /// Damage of one pickaxe hit.
    public static func damagePerSwing(pickaxe l: Int) -> Big { Big(Balance.baseDamage) * stepped(l, step: 0.75) }
    /// The crew's swings per second.
    public static func swingsPerSecond(squad l: Int) -> Big { stepped(l, step: 0.3) }
    /// Multiplier for collected pixels.
    public static func cartMultiplier(_ l: Int) -> Big { stepped(l, step: 0.5) }
    /// Drill damage multiplier.
    public static func drillMultiplier(_ l: Int) -> Big { l == 0 ? .one : stepped(l, step: 0.1) }
    /// Seconds of digging each explosion is worth (one every `Balance.dynamiteInterval`).
    public static func dynamiteSeconds(_ l: Int) -> Big {
        l == 0 ? .zero : Big(Balance.dynamiteInterval * 0.2) * stepped(l - 1, step: 1)
    }
    /// Average DPS multiplier from dynamite.
    public static func dynamiteMultiplier(_ l: Int) -> Big { .one + dynamiteSeconds(l) / Balance.dynamiteInterval }
    /// Gem value multiplier.
    public static func geologistMultiplier(_ l: Int) -> Big { stepped(l, step: 0.25) }
}

/// Pickaxe material: changes at every milestone (along with the damage doubling).
public enum PickaxeTier: Int, CaseIterable, Sendable {
    case wood, stone, iron, gold, diamond, obsidian

    public static func at(level: Int) -> PickaxeTier {
        PickaxeTier(rawValue: min(Effects.milestonesReached(level), PickaxeTier.allCases.count - 1)) ?? .wood
    }

    public var name: String {
        switch self {
        case .wood: "Wood"
        case .stone: "Stone"
        case .iron: "Iron"
        case .gold: "Gold"
        case .diamond: "Diamond"
        case .obsidian: "Obsidian"
        }
    }
}
