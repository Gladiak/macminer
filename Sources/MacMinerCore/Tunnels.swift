import Foundation

/// At every biome border the shaft forks. The crew offers two tunnels, each good at something and worse at
/// something else, until the next border. The main shaft has no bonus and no price. Design: workbook §5d.
///
/// "Spend best" never chooses: which one is right depends on what the player is after.
public enum Tunnel: String, CaseIterable, Codable, Sendable, Identifiable {
    /// The choice to change nothing: it only closes the question.
    case mainShaft
    case gemGallery, softRock, oldRuins, echoHalls, river, cellar

    public var id: String { rawValue }
    public static let offered = allCases.filter { $0 != .mainShaft }

    public var name: String {
        switch self {
        case .mainShaft: "Main Shaft"
        case .gemGallery: "Gem Gallery"
        case .softRock: "Soft Rock"
        case .oldRuins: "Old Ruins"
        case .echoHalls: "Echo Halls"
        case .river: "Sunken River"
        case .cellar: "Mushroom Cellar"
        }
    }

    public var good: String {
        switch self {
        case .mainShaft: "No surprises"
        case .gemGallery: "Gem chance ×1.5"
        case .softRock: "Layers break 50% faster"
        case .oldRuins: "Guardians leave 3 more rare gems"
        case .echoHalls: "Gem veins 3 times as often"
        case .river: "+50% digging while the app is closed"
        case .cellar: "Ale is ready twice as often"
        }
    }

    public var bad: String {
        switch self {
        case .mainShaft: "No gifts either"
        case .gemGallery: "Pixels −20%"
        case .softRock: "Pixels per layer −33%, no gem veins"
        case .oldRuins: "Damage −10%"
        case .echoHalls: "Explosions at half strength"
        case .river: "Gem chance −20%"
        case .cellar: "Gem value −20%"
        }
    }

    // The numbers behind the words.
    var damage: Double { self == .softRock ? 1.5 : self == .oldRuins ? 0.9 : 1 }
    /// Soft rock is worth less: the income stays the same, the depth comes sooner.
    var pixels: Double { self == .softRock ? 1 / 1.5 : self == .gemGallery ? 0.8 : 1 }
    var gemChance: Double { self == .gemGallery ? 1.5 : self == .river ? 0.8 : 1 }
    var gemValue: Double { self == .cellar ? 0.8 : 1 }
    var veinRate: Double { self == .echoHalls ? 3 : self == .softRock ? 0 : 1 }
    var explosions: Double { self == .echoHalls ? 0.5 : 1 }
    var offline: Double { self == .river ? 1.5 : 1 }
    var aleCooldown: Double { self == .cellar ? 0.5 : 1 }
    var guardianFinds: Int { self == .oldRuins ? 3 : 0 }
}

/// At level 50 a digging tool takes one of two roads, until the next Rebirth: a steady gain or a special one.
public enum ToolPath: String, CaseIterable, Codable, Sendable, Identifiable {
    case keenEdge, giantSlayer, workSong, nightCrew, bigWheels, sieve, steamDrill, coreBit

    /// Level a tool needs to take its road.
    public static let level = 50

    public var id: String { rawValue }

    public var tool: UpgradeID {
        switch self {
        case .keenEdge, .giantSlayer: .pickaxe
        case .workSong, .nightCrew: .squad
        case .bigWheels, .sieve: .cart
        case .steamDrill, .coreBit: .drill
        }
    }

    public static func roads(of id: UpgradeID) -> [ToolPath] { allCases.filter { $0.tool == id } }

    public var name: String {
        switch self {
        case .keenEdge: "Keen Edge"
        case .giantSlayer: "Giant Slayer"
        case .workSong: "Work Song"
        case .nightCrew: "Night Crew"
        case .bigWheels: "Big Wheels"
        case .sieve: "Fine Sieve"
        case .steamDrill: "Steam Drill"
        case .coreBit: "Core Bit"
        }
    }

    public var effect: String {
        switch self {
        case .keenEdge: "+10% damage"
        case .giantSlayer: "Double damage against guardians"
        case .workSong: "+10% swings per second"
        case .nightCrew: "+30% digging while the app is closed"
        case .bigWheels: "+12% pixels"
        case .sieve: "+20% gem chance"
        case .steamDrill: "+12% damage"
        case .coreBit: "Much rarer gems, like 10 Geologist levels"
        }
    }
}

extension GameEngine {
    // MARK: Fork

    /// Two tunnels for each border and run, picked by the seed.
    static func tunnels(at depth: Int, rebirths: Int, seed: UInt64, count: Int = 2) -> [Tunnel] {
        var left = Tunnel.offered
        return (0..<count).map { i in
            left.remove(at: min(left.count - 1, Int(WorldHash.unit(depth, rebirths * 2 + i, 61, seed: seed) * Double(left.count))))
        }
    }

    /// The tunnel the crew is in: the main shaft until the player chooses, and again from the next border.
    public var tunnel: Tunnel { state.tunnelDepth == biome.startDepth ? state.tunnel ?? .mainShaft : .mainShaft }

    /// The two tunnels to choose from (nil: nothing to choose).
    public var forkOffer: [Tunnel]? {
        guard biome.startDepth > 0, areForksOpen, state.tunnel == nil || state.tunnelDepth != biome.startDepth else { return nil }
        return Self.tunnels(at: biome.startDepth, rebirths: state.rebirths, seed: state.seed, count: has(.bedrock) ? 3 : 2)
    }

    // MARK: Roads

    public func path(of id: UpgradeID) -> ToolPath? { state.paths[id] }
    public func has(_ p: ToolPath) -> Bool { state.paths[p.tool] == p || has(.bothRoads) && level(p.tool) >= ToolPath.level }

    /// The first tool that can take its road and has not.
    public var pathToChoose: UpgradeID? {
        UpgradeID.allCases.first { !ToolPath.roads(of: $0).isEmpty && level($0) >= ToolPath.level && state.paths[$0] == nil && !has(.bothRoads) }
    }

    /// Damage against a guardian, before clicks and relics.
    public var guardianDamageFactor: Double {
        (has(.giantSlayer) ? 2 : 1) * (has(.glassHammer) && !has(.shatter) ? 0.5 : 1) * tradeGuardian / (1 - 0.1 * masteryEffect(.guardianLore))
    }

    // MARK: Together

    /// A tunnel's number, without its drawback when the crew has the Old Maps.
    private func mapped(_ x: Double) -> Double { has(.oldMaps) ? max(1, x) : x }

    var choiceDamage: Double { mapped(tunnel.damage) * state.order.damage * giftDamage * (has(.keenEdge) ? 1.1 : 1) * (has(.steamDrill) ? 1.12 : 1) * mineDamage * gravity }
    var choiceSwings: Double {
        giftSwings * tradeSwings * mineSwings * trialSwings * (has(.workSong) ? 1.1 : 1) * (has(FindSet.frozen) && isAleActive ? 1.25 : 1)
    }
    var choicePixels: Double {
        mapped(tunnel.pixels) * (has(FindSet.core) ? state.order.freePixels : state.order.pixels) * giftPixels * (has(.bigWheels) ? 1.12 : 1)
            * (isVeinActive && masteryEffect(.motherVein) > 0 ? MasteryNode.veinPixels : 1)
    }
    var choiceGemChance: Double {
        mapped(tunnel.gemChance) * (has(FindSet.core) ? state.order.freeGemChance : state.order.gemChance) * giftGemChance * (has(.sieve) ? 1.2 : 1)
            * mineGemChance * (has(TradePair.moonlight) ? 1.1 : 1)
    }
    var choiceGemValue: Double {
        mapped(tunnel.gemValue) * (has(.appraiser) ? 1.15 : 1) * (1 + 0.12 * masteryEffect(.keenEyes)) * (has(.motherLode) && isVeinActive ? 2 : 1)
    }
    var veinRate: Double { mapped(tunnel.veinRate) * (has(.dowser) ? 1.4 : 1) * (1 + 0.2 * masteryEffect(.restlessVeins)) }
    var choiceOffline: Double { tunnel.offline * (has(.nightCrew) ? 1.3 : 1) * tradeAway * (has(FindSet.sunken) ? 1.5 : 1) }

    /// Average DPS multiplier of the dynamite in this tunnel.
    func explosionMultiplier(level l: Int) -> Big {
        .one + Effects.dynamiteSeconds(l) / dynamiteInterval * mapped(tunnel.explosions) * blast
    }
    private var blast: Double {
        (has(.powderKeg) ? 2 : 1) * (has(GiftCombo.fireworks) ? 1.5 : 1) * (has(.powderman) ? 1.35 : 1) * (1 + 0.15 * masteryEffect(.bigCharge)) * trialBlast
    }

    /// A choice of the player is waiting: a gift, a fork, a tool's road, a dwarf's trade, a letter, a mastery.
    public var hasChoice: Bool {
        giftOffer != nil || forkOffer != nil || pathToChoose != nil || tradeToChoose != nil || letterToAnswer != nil || isMasteryOpen && state.late.mastery == nil
    }
}
