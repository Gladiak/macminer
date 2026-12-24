import Foundation

/// Every 100 m a guardian blocks the shaft: a layer much harder than the others. Design: workbook §5c.
public enum Guardian: Int, CaseIterable, Sendable {
    case troll, golem, wyrm, warden

    /// Meters between two guardians.
    public static let spacing = 100
    /// HP and pixels of a guardian, in layers of its depth.
    public static let toughness = 15.0
    /// Clicks count this much more against a guardian.
    public static let clickFactor = 2.0
    /// Rare gems every guardian leaves, in every run.
    public static let finds = 2

    public static func isAt(_ depth: Int) -> Bool { depth > 0 && depth % spacing == 0 }

    /// The first guardian at `depth` or below.
    public static func next(from depth: Int) -> Int {
        max(1, (max(0, depth) + spacing - 1) / spacing) * spacing
    }

    /// Who waits at `depth`: it depends on the biome.
    public static func at(_ depth: Int) -> Guardian? {
        guard isAt(depth) else { return nil }
        switch Biome.at(depth: depth).style {
        case 0, 1: return .troll
        case 2: return .golem
        case 3: return .wyrm
        default: return .warden
        }
    }

    public var name: String {
        switch self {
        case .troll: "Stone Troll"
        case .golem: "Crystal Golem"
        case .wyrm: "Lava Wyrm"
        case .warden: "Core Warden"
        }
    }

    /// The cousins in the other mountains.
    public func name(in mine: Mine) -> String {
        switch mine {
        case .old: name
        case .frozen: ["Snow Troll", "Ice Golem", "Frost Wyrm", "Winter Warden"][rawValue]
        case .sunken: ["Mud Troll", "Coral Golem", "Tide Wyrm", "Drowned Warden"][rawValue]
        }
    }
}

/// What some guardians leave the first time they fall: the first ten, then one every 200 m down to 2,000 m. Relics change a rule instead of multiplying the
/// income (which would compound) and stay through the Rebirth.
/// There is nothing to save: a relic is owned when the deepest point ever reached is past its guardian.
public enum Relic: Int, CaseIterable, Sendable, Identifiable {
    case knuckle, echo, horn, fuse, fang, compass, hourglass, tongs, banner, heart
    case tankard, lens, key, strongbox, crown

    /// Explosions against guardians with the Wyrm's Fang.
    static let fangFactor = 3.0
    /// Meters the Crown Below adds to the start of a shaft.
    static let crownDepth = 200

    public var id: Int { rawValue }
    /// The guardian that holds it.
    public var depth: Int { (rawValue < 10 ? rawValue + 1 : 2 * rawValue - 8) * Guardian.spacing }

    public static func at(_ depth: Int) -> Relic? {
        allCases.first { $0.depth == depth }
    }

    public var name: String {
        switch self {
        case .knuckle: "Troll's Knuckle"
        case .echo: "Echo Crystal"
        case .horn: "Miner's Horn"
        case .fuse: "Long Fuse"
        case .fang: "Wyrm's Fang"
        case .compass: "Brass Compass"
        case .hourglass: "Hourglass"
        case .tongs: "Ember Tongs"
        case .banner: "Crew Banner"
        case .heart: "Heart of the Core"
        case .tankard: "Endless Tankard"
        case .lens: "Jeweler's Lens"
        case .key: "Fourfold Key"
        case .strongbox: "Strongbox"
        case .crown: "Crown Below"
        }
    }

    public var effect: String {
        switch self {
        case .knuckle: "Your clicks hit twice as hard"
        case .echo: "Gem veins last twice as long"
        case .horn: "Every new shaft starts with a round of ale"
        case .fuse: "Explosions count as hits for contracts"
        case .fang: "Explosions hit guardians three times as hard"
        case .compass: "One more gem from every expedition"
        case .hourglass: "One more gem from every full shift"
        case .tongs: "Emptying a socket gives all its gems back"
        case .banner: "The dwarves keep half their training in a Rebirth"
        case .heart: "Half of your gems survive a Rebirth"
        case .tankard: "The ale is ready again in half the time"
        case .lens: "Every third weak spot in a row frees a gem"
        case .key: "Guardians offer four gifts, not three"
        case .strongbox: "Your latest gift survives a Rebirth"
        case .crown: "New shafts start 200 m deeper"
        }
    }
}

extension GameEngine {
    public func has(_ r: Relic) -> Bool { state.deepestEver > r.depth }
    public var relicsFound: Int { Relic.allCases.filter { has($0) }.count }

    /// The guardian the crew is fighting right now.
    public var guardian: Guardian? { Guardian.at(state.depth) }

    /// HP of a layer, guardian included.
    public func layerHP(_ depth: Int) -> Big {
        Balance.hp(depth: depth) * (Guardian.isAt(depth) ? (Ancient.isAt(depth) ? Ancient.toughness : Guardian.toughness) * (trial == .stair ? Trial.stairToughness : 1) : 1)
    }

    /// HP of the layers `start ..< end`, guardians included.
    func layersHP(from start: Int, to end: Int) -> Big {
        guard end > start + 1 else { return layerHP(start) }
        var hp = Big.zero, d = start
        while d < end {
            if Guardian.isAt(d) { hp += layerHP(d); d += 1; continue }
            let stop = min(end, Guardian.next(from: d))
            hp += Balance.hpSum(from: d, count: stop - d)
            d = stop
        }
        return hp
    }

    /// Seconds to break what is left of the current layer.
    public var layerSecondsLeft: Double {
        dps.isZero ? .infinity : max(0, ((currentHP - state.layerDamage) / dps).doubleValue) / (guardian == nil ? 1 : guardianDamageFactor)
    }

    /// The rare gems of the guardian at `depth`, different in every run.
    func guardianLoot(_ depth: Int) -> ExpeditionLoot {
        rareLoot(count: Guardian.finds + tunnel.guardianFinds + (has(.spoils) ? Gift.extraFinds : 0) + (has(TradePair.spoilsOfWar) ? 1 : 0)
            + (Ancient.isAt(depth) ? Ancient.finds : 0), serial: depth &+ state.rebirths &* 100_003, salt: 57)
    }

    /// Whole layers `damage` breaks from an intact layer at the current depth, stopping at guardians on the way.
    func breakable(_ damage: Big) -> (layers: Int, hp: Big, guardians: [Int]) {
        var left = damage, depth = state.depth, hp = Big.zero, felled: [Int] = []
        while true {
            if Guardian.isAt(depth) {
                let own = layerHP(depth)
                guard left >= own else { break }
                left -= own
                hp += own
                felled.append(depth)
                depth += 1
            }
            let room = Guardian.next(from: depth) - depth
            let n = min(room, Balance.layersBreakable(damage: left, from: depth))
            if n > 0 {
                let sum = Balance.hpSum(from: depth, count: n)
                left -= sum
                hp += sum
                depth += n
            }
            if n < room { break }
        }
        return (depth - state.depth, hp, felled)
    }

    /// Rare gems an expedition brings back.
    public func finds(of x: Expedition) -> Int { x.finds + (has(.compass) ? 1 : 0) + (has(TradePair.tallTales) ? 1 : 0) }
    /// Rare gems of a full shift.
    public func finds(of s: WorkShift) -> Int { (s.finds + (has(.hourglass) ? 1 : 0)) * (has(.doubleShift) ? 2 : 1) }
    /// Share of the gems that comes back when a socket is emptied.
    public var refundShare: Double { has(.tongs) ? 1 : 0.5 }
}
