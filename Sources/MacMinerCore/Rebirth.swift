import Foundation

/// The Rebirth: the run ends by choice and the crew starts again from the surface, stronger.
/// Design and numbers: workbook §5b.
public enum Rebirth {
    /// Max depth of the run needed to rebirth.
    public static let minDepth = 500
    /// Passive bonus to pixels and gems for every shard ever earned.
    public static let passivePerShard = 0.05
    /// Damage of the Ancestral Pick.
    static func pickMultiplier(level: Int) -> Big { Big.pow(1.25, Double(level)) }

    /// Core Shards a run reaching `depth` gives: floor(((depth − 150) / 50)^1.6), none below `minDepth`.
    public static func shards(forDepth depth: Int) -> Int {
        guard depth >= minDepth else { return 0 }
        return Int(pow(Double(depth - 150) / 50, 1.6) + 1e-9)
    }

    /// The smallest depth that gives at least `n` shards.
    public static func depth(forShards n: Int) -> Int {
        var d = max(minDepth, 150 + Int((50 * pow(Double(max(0, n)), 1 / 1.6)).rounded(.down)))
        while shards(forDepth: d) < n { d += 1 }
        while d > minDepth, shards(forDepth: d - 1) >= n { d -= 1 }
        return d
    }
}

/// A node of the shard tree: permanent bonuses bought with Core Shards.
public enum ShardNode: String, CaseIterable, Codable, Sendable, Identifiable {
    case ancestralPick, guildDiscount, headStart, deepLift, longShifts, luckyLamps, contractLedger, fourthContract

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .ancestralPick: "Ancestral Pick"
        case .guildDiscount: "Guild Discount"
        case .headStart: "Head Start"
        case .deepLift: "Deep Lift"
        case .longShifts: "Long Shifts"
        case .luckyLamps: "Lucky Lamps"
        case .contractLedger: "Contract Ledger"
        case .fourthContract: "Fourth Contract"
        }
    }

    /// Highest level, nil when unlimited.
    public var maxLevel: Int? {
        switch self {
        case .ancestralPick: nil
        case .guildDiscount: 10
        case .headStart: 5
        case .deepLift: 8
        case .longShifts: 6
        case .luckyLamps: 5
        case .contractLedger: 8
        case .fourthContract: 1
        }
    }

    /// Shards needed to go from `level` to `level + 1`.
    public func cost(level: Int) -> Int {
        switch self {
        case .ancestralPick: level + 1
        case .guildDiscount, .longShifts, .contractLedger: 2 * (level + 1)
        case .headStart, .luckyLamps: 3 * (level + 1)
        case .deepLift: 4 * (level + 1)
        case .fourthContract: 15
        }
    }

    public func isMaxed(level: Int) -> Bool { maxLevel.map { level >= $0 } ?? false }

    /// What the node gives at `level`, in a few words.
    public func effect(level: Int) -> String {
        switch self {
        case .ancestralPick: "\(NumberFormat.multiplier(Rebirth.pickMultiplier(level: level))) damage"
        case .guildDiscount: "−\(5 * level)% upgrade costs"
        case .headStart: level == 0 ? "start from level 0" : "start with Pickaxe, Crew, Minecart at Lv \(5 * level)"
        case .deepLift: level == 0 ? "start at 0 m" : "start at \(25 * level) m"
        case .longShifts: "+\(2 * level) h offline"
        case .luckyLamps: "+\(level)% gem chance"
        case .contractLedger: "+\(25 * level)% contract rewards"
        case .fourthContract: level == 0 ? "3 active contracts" : "4 active contracts"
        }
    }

    /// Before → after of the next level, naming what changes only once.
    public func change(from level: Int) -> String {
        let next = level + 1
        return switch self {
        case .ancestralPick: "\(NumberFormat.multiplier(Rebirth.pickMultiplier(level: level))) → \(NumberFormat.multiplier(Rebirth.pickMultiplier(level: next))) damage"
        case .guildDiscount: "−\(5 * level)% → −\(5 * next)% upgrade costs"
        case .headStart: "Pickaxe, Crew, Minecart start at Lv \(5 * level) → \(5 * next)"
        case .deepLift: "start at \(25 * level) m → \(25 * next) m"
        case .longShifts: "+\(2 * level) h → +\(2 * next) h offline"
        case .luckyLamps: "+\(level)% → +\(next)% gem chance"
        case .contractLedger: "+\(25 * level)% → +\(25 * next)% contract rewards"
        case .fourthContract: "3 → 4 active contracts"
        }
    }
}
