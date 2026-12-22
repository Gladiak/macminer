import Foundation

/// Everything that gets saved. Large numbers are `Big`.
public struct GameState: Codable, Sendable, Equatable {
    /// World seed: decides where the gems are.
    public var seed: UInt64
    public var depth: Int = 0
    public var maxDepth: Int = 0
    /// Damage already dealt to the current layer.
    public var layerDamage: Big = .zero
    /// Spendable pixels.
    public var pixels: Big = .zero
    public var totalPixels: Big = .zero
    public var gems: Big = .zero
    public var totalGems: Big = .zero
    public var levels: [UpgradeID: Int] = [:]
    /// Total levels bought (stats and Contracts).
    public var purchases: Int = 0
    public var layersBroken: Int = 0
    public var manualHits: Int = 0
    public var playTime: Double = 0
    public var gemsFound: [GemType: Int] = [:]
    public var dynamiteTimer: Double = 0
    public var veinRemaining: Double = 0
    public var nextVeinIn: Double = 600
    /// Active Guild Contracts, counter for generating new ones, claimed contracts.
    public var contracts: [Contract] = []
    public var contractSerial: Int = 0
    public var contractsDone: Int = 0
    /// Rebirth (v4): shards to spend, shards ever earned, shard tree levels, rebirths done,
    /// best max depth of the previous runs.
    public var shards: Int = 0
    public var lifetimeShards: Int = 0
    public var shardTree: [ShardNode: Int] = [:]
    public var rebirths: Int = 0
    public var bestDepth: Int = 0
    /// Tavern (v5): training level by dwarf id (reset by the Rebirth), hired specialists (kept),
    /// Round of ale seconds left and seconds until the next one.
    public var dwarfLevels: [Int: Int] = [:]
    public var hires: Set<Hire> = []
    public var aleRemaining: Double = 0
    public var aleCooldown: Double = 0
    /// Forge (v6): inlays by socket index and the highest pickaxe level ever bought (sockets come from its tier).
    /// Both survive the Rebirth.
    public var sockets: [Int: Inlay] = [:]
    public var bestPickaxeLevel: Int = 0
    /// Expeditions (v7): length of the one under way or back (0 = none), seconds left, expeditions sent.
    public var expeditionLength: Double = 0
    public var expeditionRemaining: Double = 0
    public var expeditionSerial: Int = 0
    /// Work shifts (v8): length of the one under way or over (0 = none), seconds left, shifts started,
    /// full shifts done and seconds worked overall.
    public var shiftLength: Double = 0
    public var shiftRemaining: Double = 0
    public var shiftSerial: Int = 0
    public var shiftsDone: Int = 0
    public var shiftSeconds: Double = 0
    public var createdAt: Date
    public var lastSaved: Date

    public init(seed: UInt64 = UInt64.random(in: 1...UInt64.max), now: Date = Date()) {
        self.seed = seed
        createdAt = now
        lastSaved = now
    }

    public func level(_ id: UpgradeID) -> Int { levels[id, default: 0] }

    public func shardLevel(_ node: ShardNode) -> Int { shardTree[node, default: 0] }

    /// Deepest point ever reached, across runs.
    public var deepestEver: Int { max(bestDepth, maxDepth) }

    /// Balance in the given currency.
    public func balance(_ c: Currency) -> Big { c == .pixels ? pixels : gems }

    /// Total gems found (number of finds).
    public var gemFinds: Int { gemsFound.values.reduce(0, +) }

    // Dictionaries with enum keys are encoded as readable JSON objects.
    enum CodingKeys: String, CodingKey {
        case seed, depth, maxDepth, layerDamage, pixels, totalPixels, gems, totalGems, levels, purchases
        case layersBroken, manualHits, playTime, gemsFound, dynamiteTimer, veinRemaining, nextVeinIn
        case contracts, contractSerial, contractsDone
        case shards, lifetimeShards, shardTree, rebirths, bestDepth
        case dwarfLevels, hires, aleRemaining, aleCooldown
        case sockets, bestPickaxeLevel
        case expeditionLength, expeditionRemaining, expeditionSerial
        case shiftLength, shiftRemaining, shiftSerial, shiftsDone, shiftSeconds
        case createdAt, lastSaved
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seed = try c.decode(UInt64.self, forKey: .seed)
        depth = try c.decode(Int.self, forKey: .depth)
        maxDepth = try c.decode(Int.self, forKey: .maxDepth)
        layerDamage = try c.decode(Big.self, forKey: .layerDamage)
        pixels = try c.decodeIfPresent(Big.self, forKey: .pixels) ?? .zero
        totalPixels = try c.decode(Big.self, forKey: .totalPixels)
        gems = try c.decode(Big.self, forKey: .gems)
        totalGems = try c.decodeIfPresent(Big.self, forKey: .totalGems) ?? gems
        let rawLevels = try c.decode([String: Int].self, forKey: .levels)
        levels = Dictionary(uniqueKeysWithValues: rawLevels.compactMap { k, v in UpgradeID(rawValue: k).map { ($0, v) } })
        purchases = try c.decode(Int.self, forKey: .purchases)
        layersBroken = try c.decode(Int.self, forKey: .layersBroken)
        manualHits = try c.decode(Int.self, forKey: .manualHits)
        playTime = try c.decode(Double.self, forKey: .playTime)
        let rawGems = try c.decode([String: Int].self, forKey: .gemsFound)
        gemsFound = Dictionary(uniqueKeysWithValues: rawGems.compactMap { k, v in
            Int(k).flatMap(GemType.init(rawValue:)).map { ($0, v) }
        })
        dynamiteTimer = try c.decode(Double.self, forKey: .dynamiteTimer)
        veinRemaining = try c.decode(Double.self, forKey: .veinRemaining)
        nextVeinIn = try c.decode(Double.self, forKey: .nextVeinIn)
        contracts = try c.decodeIfPresent([Contract].self, forKey: .contracts) ?? []
        contractSerial = try c.decodeIfPresent(Int.self, forKey: .contractSerial) ?? 0
        contractsDone = try c.decodeIfPresent(Int.self, forKey: .contractsDone) ?? 0
        shards = try c.decodeIfPresent(Int.self, forKey: .shards) ?? 0
        lifetimeShards = try c.decodeIfPresent(Int.self, forKey: .lifetimeShards) ?? 0
        let rawTree = try c.decodeIfPresent([String: Int].self, forKey: .shardTree) ?? [:]
        shardTree = Dictionary(uniqueKeysWithValues: rawTree.compactMap { k, v in ShardNode(rawValue: k).map { ($0, v) } })
        rebirths = try c.decodeIfPresent(Int.self, forKey: .rebirths) ?? 0
        bestDepth = try c.decodeIfPresent(Int.self, forKey: .bestDepth) ?? 0
        let rawDwarves = try c.decodeIfPresent([String: Int].self, forKey: .dwarfLevels) ?? [:]
        dwarfLevels = Dictionary(uniqueKeysWithValues: rawDwarves.compactMap { k, v in Int(k).map { ($0, v) } })
        hires = Set((try c.decodeIfPresent([String].self, forKey: .hires) ?? []).compactMap(Hire.init(rawValue:)))
        aleRemaining = try c.decodeIfPresent(Double.self, forKey: .aleRemaining) ?? 0
        aleCooldown = try c.decodeIfPresent(Double.self, forKey: .aleCooldown) ?? 0
        let rawSockets = try c.decodeIfPresent([String: Inlay].self, forKey: .sockets) ?? [:]
        sockets = Dictionary(uniqueKeysWithValues: rawSockets.compactMap { k, v in Int(k).map { ($0, v) } })
        bestPickaxeLevel = try c.decodeIfPresent(Int.self, forKey: .bestPickaxeLevel) ?? 0
        expeditionLength = try c.decodeIfPresent(Double.self, forKey: .expeditionLength) ?? 0
        expeditionRemaining = try c.decodeIfPresent(Double.self, forKey: .expeditionRemaining) ?? 0
        expeditionSerial = try c.decodeIfPresent(Int.self, forKey: .expeditionSerial) ?? 0
        shiftLength = try c.decodeIfPresent(Double.self, forKey: .shiftLength) ?? 0
        shiftRemaining = try c.decodeIfPresent(Double.self, forKey: .shiftRemaining) ?? 0
        shiftSerial = try c.decodeIfPresent(Int.self, forKey: .shiftSerial) ?? 0
        shiftsDone = try c.decodeIfPresent(Int.self, forKey: .shiftsDone) ?? 0
        shiftSeconds = try c.decodeIfPresent(Double.self, forKey: .shiftSeconds) ?? 0
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        lastSaved = try c.decode(Date.self, forKey: .lastSaved)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(seed, forKey: .seed)
        try c.encode(depth, forKey: .depth)
        try c.encode(maxDepth, forKey: .maxDepth)
        try c.encode(layerDamage, forKey: .layerDamage)
        // Fields added in v3 are written only when they differ from their initial value, so the state
        // of an older save re-encodes identically and its checksum stays valid.
        if !pixels.isZero { try c.encode(pixels, forKey: .pixels) }
        try c.encode(totalPixels, forKey: .totalPixels)
        try c.encode(gems, forKey: .gems)
        try c.encode(totalGems, forKey: .totalGems)
        try c.encode(Dictionary(uniqueKeysWithValues: levels.map { ($0.key.rawValue, $0.value) }), forKey: .levels)
        try c.encode(purchases, forKey: .purchases)
        try c.encode(layersBroken, forKey: .layersBroken)
        try c.encode(manualHits, forKey: .manualHits)
        try c.encode(playTime, forKey: .playTime)
        try c.encode(Dictionary(uniqueKeysWithValues: gemsFound.map { (String($0.key.rawValue), $0.value) }), forKey: .gemsFound)
        try c.encode(dynamiteTimer, forKey: .dynamiteTimer)
        try c.encode(veinRemaining, forKey: .veinRemaining)
        try c.encode(nextVeinIn, forKey: .nextVeinIn)
        if !contracts.isEmpty { try c.encode(contracts, forKey: .contracts) }
        if contractSerial != 0 { try c.encode(contractSerial, forKey: .contractSerial) }
        if contractsDone != 0 { try c.encode(contractsDone, forKey: .contractsDone) }
        if shards != 0 { try c.encode(shards, forKey: .shards) }
        if lifetimeShards != 0 { try c.encode(lifetimeShards, forKey: .lifetimeShards) }
        if !shardTree.isEmpty {
            try c.encode(Dictionary(uniqueKeysWithValues: shardTree.map { ($0.key.rawValue, $0.value) }), forKey: .shardTree)
        }
        if rebirths != 0 { try c.encode(rebirths, forKey: .rebirths) }
        if bestDepth != 0 { try c.encode(bestDepth, forKey: .bestDepth) }
        if !dwarfLevels.isEmpty {
            try c.encode(Dictionary(uniqueKeysWithValues: dwarfLevels.map { (String($0.key), $0.value) }), forKey: .dwarfLevels)
        }
        if !hires.isEmpty { try c.encode(hires.map(\.rawValue).sorted(), forKey: .hires) }
        if aleRemaining != 0 { try c.encode(aleRemaining, forKey: .aleRemaining) }
        if aleCooldown != 0 { try c.encode(aleCooldown, forKey: .aleCooldown) }
        if !sockets.isEmpty {
            try c.encode(Dictionary(uniqueKeysWithValues: sockets.map { (String($0.key), $0.value) }), forKey: .sockets)
        }
        if bestPickaxeLevel != 0 { try c.encode(bestPickaxeLevel, forKey: .bestPickaxeLevel) }
        if expeditionLength != 0 { try c.encode(expeditionLength, forKey: .expeditionLength) }
        if expeditionRemaining != 0 { try c.encode(expeditionRemaining, forKey: .expeditionRemaining) }
        if expeditionSerial != 0 { try c.encode(expeditionSerial, forKey: .expeditionSerial) }
        if shiftLength != 0 { try c.encode(shiftLength, forKey: .shiftLength) }
        if shiftRemaining != 0 { try c.encode(shiftRemaining, forKey: .shiftRemaining) }
        if shiftSerial != 0 { try c.encode(shiftSerial, forKey: .shiftSerial) }
        if shiftsDone != 0 { try c.encode(shiftsDone, forKey: .shiftsDone) }
        if shiftSeconds != 0 { try c.encode(shiftSeconds, forKey: .shiftSeconds) }
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(lastSaved, forKey: .lastSaved)
    }
}
