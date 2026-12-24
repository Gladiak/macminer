import Foundation

/// What a long game adds (v10): discoveries, a mastery, trades, ancient guardians, letters and maps, the Museum, Guild
/// ranks, special shafts, the foreman, other mines. Kept together so that a young game writes nothing of it.
public struct LateGame: Codable, Sendable, Equatable {
    /// Pairs of gifts that turned out to do something together.
    public var combos: [GiftCombo] = []
    /// The branch of the shard tree and its levels.
    public var mastery: Mastery?
    public var masteryTree: [MasteryNode: Int] = [:]
    /// Trade by dwarf id.
    public var trades: [Int: Trade] = [:]
    /// Ancient guardians felled.
    public var ancients = 0
    /// Answer to the letter of the expedition under way: 0 none yet, 1 or 2.
    public var answer = 0
    /// Maps brought back, and the one Maggra is following.
    public var maps: [Place] = []
    public var followed: Place?
    /// Museum: copies of each find.
    public var finds: [Find: Int] = [:]
    /// Highest Guild rank announced, and the pickaxe look chosen.
    public var rankSeen = 0
    public var look: PickaxeLook = .plain
    /// What the player picks: "offered" and "taken" counters by choice. The order to go back to after a guardian.
    public var habits: [String: Int] = [:]
    public var usualOrder: CrewOrder?
    /// Special shaft under way: seconds left on its clock, the real shaft waiting, best depth in each.
    public var trial: Trial?
    public var trialLeft = 0.0
    public var parked: Run?
    public var trialBest: [Trial: Int] = [:]
    /// The mountain of this run, the deepest point in the others, their pages read.
    public var mine: Mine = .old
    public var mineBest: [Mine: Int] = [:]
    public var minePages: [Mine: Int] = [:]
    /// Company (v11): parts heard of each story and the day of the last one; a sheet for each day, and the last one seen.
    public var tales: [Tale: Int] = [:]
    public var taleDay = 0
    public var days: [DayPage] = []
    public var daySeen = 0

    public init() {}

    enum CodingKeys: String, CodingKey {
        case combos, mastery, masteryTree, trades, ancients, answer, maps, followed, finds, rankSeen, look, habits, usualOrder
        case trial, trialLeft, parked, trialBest, mine, mineBest, minePages
        case tales, taleDay, days, daySeen
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ initial: T) throws -> T { try c.decodeIfPresent(T.self, forKey: k) ?? initial }
        combos = try get(.combos, [])
        mastery = try c.decodeIfPresent(Mastery.self, forKey: .mastery)
        masteryTree = try get(.masteryTree, [:])
        trades = try get(.trades, [:])
        ancients = try get(.ancients, 0)
        answer = try get(.answer, 0)
        maps = try get(.maps, [])
        followed = try c.decodeIfPresent(Place.self, forKey: .followed)
        finds = try get(.finds, [:])
        rankSeen = try get(.rankSeen, 0)
        look = try get(.look, .plain)
        habits = try get(.habits, [:])
        usualOrder = try c.decodeIfPresent(CrewOrder.self, forKey: .usualOrder)
        trial = try c.decodeIfPresent(Trial.self, forKey: .trial)
        trialLeft = try get(.trialLeft, 0)
        parked = try c.decodeIfPresent(Run.self, forKey: .parked)
        trialBest = try get(.trialBest, [:])
        mine = try get(.mine, .old)
        mineBest = try get(.mineBest, [:])
        minePages = try get(.minePages, [:])
        tales = try get(.tales, [:])
        taleDay = try get(.taleDay, 0)
        days = try get(.days, [])
        daySeen = try get(.daySeen, 0)
    }

    /// Only what differs from a new game, like the rest of the save: checksums of older files stay valid.
    public func encode(to encoder: Encoder) throws {
        let new = LateGame()
        var c = encoder.container(keyedBy: CodingKeys.self)
        func put<T: Encodable & Equatable>(_ k: CodingKeys, _ path: KeyPath<LateGame, T>) throws {
            if self[keyPath: path] != new[keyPath: path] { try c.encode(self[keyPath: path], forKey: k) }
        }
        try put(.combos, \.combos)
        try put(.mastery, \.mastery)
        try put(.masteryTree, \.masteryTree)
        try put(.trades, \.trades)
        try put(.ancients, \.ancients)
        try put(.answer, \.answer)
        try put(.maps, \.maps)
        try put(.followed, \.followed)
        try put(.finds, \.finds)
        try put(.rankSeen, \.rankSeen)
        try put(.look, \.look)
        try put(.habits, \.habits)
        try put(.usualOrder, \.usualOrder)
        try put(.trial, \.trial)
        try put(.trialLeft, \.trialLeft)
        try put(.parked, \.parked)
        try put(.trialBest, \.trialBest)
        try put(.mine, \.mine)
        try put(.mineBest, \.mineBest)
        try put(.minePages, \.minePages)
        try put(.tales, \.tales)
        try put(.taleDay, \.taleDay)
        try put(.days, \.days)
        try put(.daySeen, \.daySeen)
    }
}

/// Everything a run is made of: put aside while a special shaft is being dug.
/// A field added here must be optional, or saves with a shaft waiting would no longer open.
public struct Run: Codable, Sendable, Equatable {
    var depth: Int, maxDepth: Int
    var layerDamage: Big, pixels: Big, gems: Big
    var levels: [UpgradeID: Int]
    var dwarfLevels: [Int: Int]
    var contracts: [Contract]
    var dynamiteTimer: Double, veinRemaining: Double, nextVeinIn: Double, aleRemaining: Double, aleCooldown: Double
    var tunnel: Tunnel?
    var tunnelDepth: Int
    var paths: [UpgradeID: ToolPath]
    var oath: Oath?
    var gifts: [Gift]
    var keptGift: Bool
    var order: CrewOrder
    var mine: Mine
    var lode: Double?
}

extension UpgradeID: CodingKeyRepresentable {}

extension GameState {
    /// The run alone, without what stays forever.
    var run: Run {
        get {
            Run(depth: depth, maxDepth: maxDepth, layerDamage: layerDamage, pixels: pixels, gems: gems, levels: levels,
                dwarfLevels: dwarfLevels, contracts: contracts, dynamiteTimer: dynamiteTimer, veinRemaining: veinRemaining,
                nextVeinIn: nextVeinIn, aleRemaining: aleRemaining, aleCooldown: aleCooldown, tunnel: tunnel, tunnelDepth: tunnelDepth,
                paths: paths, oath: oath, gifts: gifts, keptGift: keptGift, order: order, mine: late.mine, lode: lode == 0 ? nil : lode)
        }
        set {
            (depth, maxDepth, layerDamage, pixels, gems) = (newValue.depth, newValue.maxDepth, newValue.layerDamage, newValue.pixels, newValue.gems)
            (levels, dwarfLevels, contracts) = (newValue.levels, newValue.dwarfLevels, newValue.contracts)
            (dynamiteTimer, veinRemaining, nextVeinIn) = (newValue.dynamiteTimer, newValue.veinRemaining, newValue.nextVeinIn)
            (aleRemaining, aleCooldown) = (newValue.aleRemaining, newValue.aleCooldown)
            (tunnel, tunnelDepth, paths, oath) = (newValue.tunnel, newValue.tunnelDepth, newValue.paths, newValue.oath)
            (gifts, keptGift, order, late.mine) = (newValue.gifts, newValue.keptGift, newValue.order, newValue.mine)
            lode = newValue.lode ?? 0
        }
    }
}
