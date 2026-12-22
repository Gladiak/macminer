import Foundation

/// Tutto ciò che si salva. I numeri grandi sono `Big`.
public struct GameState: Codable, Sendable, Equatable {
    /// Seme del mondo: decide dove sono le gemme.
    public var seed: UInt64
    public var depth: Int = 0
    public var maxDepth: Int = 0
    /// Danno già inflitto allo strato corrente.
    public var layerDamage: Big = .zero
    public var totalPixels: Big = .zero
    public var gems: Big = .zero
    public var totalGems: Big = .zero
    public var levels: [UpgradeID: Int] = [:]
    /// Acquisti totali (guidano l'inflazione dei costi).
    public var purchases: Int = 0
    public var layersBroken: Int = 0
    public var manualHits: Int = 0
    public var playTime: Double = 0
    public var gemsFound: [GemType: Int] = [:]
    public var dynamiteTimer: Double = 0
    public var veinRemaining: Double = 0
    public var nextVeinIn: Double = 600
    public var createdAt: Date
    public var lastSaved: Date

    public init(seed: UInt64 = UInt64.random(in: 1...UInt64.max), now: Date = Date()) {
        self.seed = seed
        createdAt = now
        lastSaved = now
    }

    public func level(_ id: UpgradeID) -> Int { levels[id, default: 0] }

    // I dizionari con chiavi enum si codificano come oggetti JSON leggibili.
    enum CodingKeys: String, CodingKey {
        case seed, depth, maxDepth, layerDamage, totalPixels, gems, totalGems, levels, purchases
        case layersBroken, manualHits, playTime, gemsFound, dynamiteTimer, veinRemaining, nextVeinIn
        case createdAt, lastSaved
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        seed = try c.decode(UInt64.self, forKey: .seed)
        depth = try c.decode(Int.self, forKey: .depth)
        maxDepth = try c.decode(Int.self, forKey: .maxDepth)
        layerDamage = try c.decode(Big.self, forKey: .layerDamage)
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
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        lastSaved = try c.decode(Date.self, forKey: .lastSaved)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(seed, forKey: .seed)
        try c.encode(depth, forKey: .depth)
        try c.encode(maxDepth, forKey: .maxDepth)
        try c.encode(layerDamage, forKey: .layerDamage)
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
        try c.encode(createdAt, forKey: .createdAt)
        try c.encode(lastSaved, forKey: .lastSaved)
    }
}
