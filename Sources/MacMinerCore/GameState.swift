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
    /// Logarithm of what the lode of this run multiplies the pixels by (`Lode`).
    public var lode = 0.0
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
    /// Choices (v9): the tunnel taken and the border it starts at, each tool's road, the oath of this run and the
    /// seals earned with each one.
    public var tunnel: Tunnel?
    public var tunnelDepth: Int = 0
    public var paths: [UpgradeID: ToolPath] = [:]
    public var oath: Oath?
    public var seals: [Oath: Int] = [:]
    /// Gifts of this run's guardians, in the order they were taken, and the order given to the crew (v9).
    public var gifts: [Gift] = []
    /// The first of them came from the shaft before (Strongbox).
    public var keptGift = false
    public var order: CrewOrder = .steady
    /// Pip (v9): name, friendship, plumage, last day it was greeted (days since 1970, local) and caresses that day.
    public var pipName: String = Pip.defaultName
    public var pipBond: Int = 0
    public var plumage: Plumage = .canary
    public var pipDay: Int = 0
    public var pipCaresses: Int = 0
    /// Journal (v9): the crew's entries, oldest first, and how many pages of the Ninth Company were read.
    public var journal: [JournalEntry] = []
    public var pagesRead: Int = 0
    /// Visits (v9): who came last, seconds it stays, seconds to the next one, how many so far.
    public var visit: Visit?
    public var visitRemaining: Double = 0
    public var nextVisitIn: Double = Visit.first
    public var visitSerial: Int = 0
    /// Everything the long game adds (v10).
    public var late = LateGame()
    public var createdAt: Date
    public var lastSaved: Date

    public init(seed: UInt64 = UInt64.random(in: 1...UInt64.max), now: Date = Date()) {
        self.seed = seed
        createdAt = now
        lastSaved = now
    }

    public func level(_ id: UpgradeID) -> Int { levels[id, default: 0] }

    public func shardLevel(_ node: ShardNode) -> Int { shardTree[node, default: 0] }

    /// Deepest point ever reached, across runs. Special shafts have records of their own.
    public var deepestEver: Int { late.trial == nil ? max(bestDepth, maxDepth) : bestDepth }

    /// Balance in the given currency.
    public func balance(_ c: Currency) -> Big { c == .pixels ? pixels : gems }

    /// Total gems found (number of finds).
    public var gemFinds: Int { gemsFound.values.reduce(0, +) }

    // Dictionaries with enum keys are encoded as readable JSON objects.
    enum CodingKeys: String, CodingKey {
        case seed, depth, maxDepth, layerDamage, pixels, totalPixels, gems, totalGems, levels, purchases
        case layersBroken, manualHits, playTime, gemsFound, dynamiteTimer, veinRemaining, nextVeinIn
        case contracts, contractSerial, contractsDone
        case shards, lifetimeShards, shardTree, rebirths, bestDepth, lode
        case dwarfLevels, hires, aleRemaining, aleCooldown
        case sockets, bestPickaxeLevel
        case expeditionLength, expeditionRemaining, expeditionSerial
        case shiftLength, shiftRemaining, shiftSerial, shiftsDone, shiftSeconds
        case tunnel, tunnelDepth, paths, oath, seals, gifts, keptGift, order
        case pipName, pipBond, plumage, pipDay, pipCaresses
        case journal, pagesRead, visit, visitRemaining, nextVisitIn, visitSerial, late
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
        lode = try c.decodeIfPresent(Double.self, forKey: .lode) ?? 0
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
        tunnel = try c.decodeIfPresent(Tunnel.self, forKey: .tunnel)
        tunnelDepth = try c.decodeIfPresent(Int.self, forKey: .tunnelDepth) ?? 0
        let rawPaths = try c.decodeIfPresent([ToolPath].self, forKey: .paths) ?? []
        paths = Dictionary(rawPaths.map { ($0.tool, $0) }, uniquingKeysWith: { a, _ in a })
        oath = try c.decodeIfPresent(Oath.self, forKey: .oath)
        let rawSeals = try c.decodeIfPresent([String: Int].self, forKey: .seals) ?? [:]
        seals = Dictionary(uniqueKeysWithValues: rawSeals.compactMap { k, v in Oath(rawValue: k).map { ($0, v) } })
        gifts = try c.decodeIfPresent([Gift].self, forKey: .gifts) ?? []
        keptGift = try c.decodeIfPresent(Bool.self, forKey: .keptGift) ?? false
        order = try c.decodeIfPresent(CrewOrder.self, forKey: .order) ?? .steady
        pipName = try c.decodeIfPresent(String.self, forKey: .pipName) ?? Pip.defaultName
        pipBond = try c.decodeIfPresent(Int.self, forKey: .pipBond) ?? 0
        plumage = try c.decodeIfPresent(Plumage.self, forKey: .plumage) ?? .canary
        pipDay = try c.decodeIfPresent(Int.self, forKey: .pipDay) ?? 0
        pipCaresses = try c.decodeIfPresent(Int.self, forKey: .pipCaresses) ?? 0
        journal = try c.decodeIfPresent([JournalEntry].self, forKey: .journal) ?? []
        pagesRead = try c.decodeIfPresent(Int.self, forKey: .pagesRead) ?? 0
        visit = try c.decodeIfPresent(Visit.self, forKey: .visit)
        visitRemaining = try c.decodeIfPresent(Double.self, forKey: .visitRemaining) ?? 0
        nextVisitIn = try c.decodeIfPresent(Double.self, forKey: .nextVisitIn) ?? Visit.first
        visitSerial = try c.decodeIfPresent(Int.self, forKey: .visitSerial) ?? 0
        late = try c.decodeIfPresent(LateGame.self, forKey: .late) ?? LateGame()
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
        if lode != 0 { try c.encode(lode, forKey: .lode) }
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
        try c.encodeIfPresent(tunnel, forKey: .tunnel)
        if tunnelDepth != 0 { try c.encode(tunnelDepth, forKey: .tunnelDepth) }
        if !paths.isEmpty { try c.encode(paths.values.sorted { $0.rawValue < $1.rawValue }, forKey: .paths) }
        try c.encodeIfPresent(oath, forKey: .oath)
        if !seals.isEmpty { try c.encode(Dictionary(uniqueKeysWithValues: seals.map { ($0.key.rawValue, $0.value) }), forKey: .seals) }
        if !gifts.isEmpty { try c.encode(gifts, forKey: .gifts) }
        if keptGift { try c.encode(keptGift, forKey: .keptGift) }
        if order != .steady { try c.encode(order, forKey: .order) }
        if pipName != Pip.defaultName { try c.encode(pipName, forKey: .pipName) }
        if pipBond != 0 { try c.encode(pipBond, forKey: .pipBond) }
        if plumage != .canary { try c.encode(plumage, forKey: .plumage) }
        if pipDay != 0 { try c.encode(pipDay, forKey: .pipDay) }
        if pipCaresses != 0 { try c.encode(pipCaresses, forKey: .pipCaresses) }
        if !journal.isEmpty { try c.encode(journal, forKey: .journal) }
        if pagesRead != 0 { try c.encode(pagesRead, forKey: .pagesRead) }
        try c.encodeIfPresent(visit, forKey: .visit)
        if visitRemaining != 0 { try c.encode(visitRemaining, forKey: .visitRemaining) }
        if nextVisitIn != Visit.first { try c.encode(nextVisitIn, forKey: .nextVisitIn) }
        if visitSerial != 0 { try c.encode(visitSerial, forKey: .visitSerial) }
        if late != LateGame() { try c.encode(late, forKey: .late) }
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(lastSaved, forKey: .lastSaved)
    }
}
