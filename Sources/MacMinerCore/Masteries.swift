import Foundation

/// A branch of the shard tree: one of three, and the others stay closed. It opens once the crew has earned enough
/// shards, and can be changed at the top of a shaft, with every shard back. Design: workbook §5f.
public enum Mastery: String, CaseIterable, Codable, Sendable, Identifiable {
    case blaster, jeweler, delver

    /// Shards ever earned to choose one.
    public static let shards = 150
    /// Levels in the branch before its last node opens.
    public static let capstoneLevels = 8
    /// Meters from the start of a shaft in which the branch can still be changed.
    public static let window = 100

    public var id: String { rawValue }
    public var nodes: [MasteryNode] { MasteryNode.allCases.filter { $0.mastery == self } }

    public var name: String {
        switch self {
        case .blaster: "Blaster"
        case .jeweler: "Jeweler"
        case .delver: "Delver"
        }
    }

    public var pitch: String {
        switch self {
        case .blaster: "Everything is louder: explosions sooner, stronger, and full of surprises."
        case .jeweler: "Gems worth more, and veins that hardly ever stop."
        case .delver: "The deeper, the stronger. Guardians in the way get out of it."
        }
    }
}

public enum MasteryNode: String, CaseIterable, Codable, Sendable, Identifiable, CodingKeyRepresentable {
    case bigCharge, shortFuse, chainReaction
    case keenEyes, restlessVeins, motherVein
    case gravity, guardianLore, headlong

    static let headlongDepth = 150, chainOdds = 12.0, veinPixels = 3.0

    public var id: String { rawValue }

    public var mastery: Mastery {
        switch self {
        case .bigCharge, .shortFuse, .chainReaction: .blaster
        case .keenEyes, .restlessVeins, .motherVein: .jeweler
        case .gravity, .guardianLore, .headlong: .delver
        }
    }

    public var name: String {
        switch self {
        case .bigCharge: "Big Charge"
        case .shortFuse: "Short Fuse"
        case .chainReaction: "Chain Reaction"
        case .keenEyes: "Keen Eyes"
        case .restlessVeins: "Restless Veins"
        case .motherVein: "Mother Vein"
        case .gravity: "Gravity"
        case .guardianLore: "Guardian Lore"
        case .headlong: "Headlong"
        }
    }

    public var isCapstone: Bool { maxLevel == 1 }

    public var maxLevel: Int {
        switch self {
        case .bigCharge, .keenEyes, .gravity: 10
        case .shortFuse, .restlessVeins, .guardianLore: 5
        case .chainReaction, .motherVein, .headlong: 1
        }
    }

    public func cost(level: Int) -> Int { isCapstone ? 80 : maxLevel == 10 ? 8 * (level + 1) : 12 * (level + 1) }

    public func effect(level l: Int) -> String {
        switch self {
        case .bigCharge: "explosions +\(15 * l)%"
        case .shortFuse: l == 0 ? "an explosion every 30 s" : "explosions \(2 * l) s sooner"
        case .chainReaction: "one explosion in \(Int(Self.chainOdds)) opens a gem vein"
        case .keenEyes: "gem value +\(12 * l)%"
        case .restlessVeins: "veins \(20 * l)% more often"
        case .motherVein: "pixels ×\(Int(Self.veinPixels)) during gem veins"
        case .gravity: "+\(l)% damage every 100 m"
        case .guardianLore: "guardians −\(10 * l)% tough"
        case .headlong: "new shafts start \(Self.headlongDepth) m deeper"
        }
    }

    public func change(from l: Int) -> String {
        switch self {
        case .bigCharge: "explosions +\(15 * l)% → +\(15 * (l + 1))%"
        case .shortFuse: "explosions \(2 * l) → \(2 * (l + 1)) s sooner"
        case .keenEyes: "gem value +\(12 * l)% → +\(12 * (l + 1))%"
        case .restlessVeins: "veins +\(20 * l)% → +\(20 * (l + 1))% often"
        case .gravity: "+\(l)% → +\(l + 1)% damage every 100 m"
        case .guardianLore: "guardians −\(10 * l)% → −\(10 * (l + 1))% tough"
        case .chainReaction, .motherVein, .headlong: effect(level: 1)
        }
    }
}

extension GameEngine {
    public var isMasteryOpen: Bool { state.late.mastery != nil || state.lifetimeShards >= Mastery.shards }
    public func level(_ n: MasteryNode) -> Int { state.late.masteryTree[n, default: 0] }
    /// The level that counts: only the chosen branch, and not under The Old Way.
    func masteryEffect(_ n: MasteryNode) -> Double { shardsWork && n.mastery == state.late.mastery ? Double(level(n)) : 0 }
    public var masteryLevels: Int { state.late.masteryTree.values.reduce(0, +) }

    public func isOpen(_ n: MasteryNode) -> Bool { n.mastery == state.late.mastery && (!n.isCapstone || masteryLevels >= Mastery.capstoneLevels) }
    public func canBuy(_ n: MasteryNode) -> Bool { isOpen(n) && level(n) < n.maxLevel && state.shards >= n.cost(level: level(n)) }

    @discardableResult
    public func buy(_ n: MasteryNode) -> Bool {
        guard canBuy(n) else { return false }
        state.shards -= n.cost(level: level(n))
        state.late.masteryTree[n] = level(n) + 1
        return true
    }

    /// Another branch, only at the top of a shaft.
    public var canChangeMastery: Bool { isMasteryOpen && (state.late.mastery == nil || state.maxDepth <= rebirthStartDepth + Mastery.window) }
    /// Shards spent in the branch.
    public var masterySpent: Int { state.late.masteryTree.reduce(0) { sum, n in sum + (0..<n.value).reduce(0) { $0 + n.key.cost(level: $1) } } }

    /// Takes a branch; the shards spent in the old one come back.
    @discardableResult
    public func choose(_ m: Mastery) -> Bool {
        guard canChangeMastery, state.late.mastery != m else { return false }
        state.shards += masterySpent
        state.late.masteryTree = [:]
        state.late.mastery = m
        emit(.masteryChosen(m))
        return true
    }

    /// Seconds between two explosions.
    public var dynamiteInterval: Double { Balance.dynamiteInterval - 2 * masteryEffect(.shortFuse) - (has(.magma) ? FindSet.fuse : 0) }
    var gravity: Double { 1 + 0.01 * masteryEffect(.gravity) * Double(state.depth) / 100 }
}
