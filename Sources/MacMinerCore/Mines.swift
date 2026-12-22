import Foundation

/// Other mountains, for shafts opened after the first 1,000 m. Each has its own look, its own weather, its own pages
/// and its own case in the Museum; the Guild pays more for shards from there. Design: workbook §5f.
public enum Mine: String, CaseIterable, Codable, Sendable, Identifiable, CodingKeyRepresentable {
    case old, frozen, sunken

    /// Depth ever reached to travel.
    public static let depth = 1000
    /// Core Shards of a shaft dug elsewhere.
    public static let elsewhere = 1.25
    /// Frostpeak: the crew's pace when cold and when warm.
    public static let cold = 0.8, warm = 1.5
    /// Sunken Mine: seconds of each tide, and what it does.
    static let tide = 5400.0, lowDamage = 1.3, highDamage = 0.8, highGems = 2.0

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .old: "Old Mountain"
        case .frozen: "Frostpeak"
        case .sunken: "Sunken Mine"
        }
    }

    public var rule: String {
        switch self {
        case .old: "Home. No surprises, apart from all the others"
        case .frozen: "Cold crews dig slower; ale, veins and shifts warm them up"
        case .sunken: "The tide turns every 90 minutes: gems in, rock out"
        }
    }

    static let biomes: [Mine: [String]] = [
        .old: ["Topsoil", "Bedrock", "Crystal Caverns", "Magma Seams", "Ancient Core"],
        .frozen: ["Snowfield", "Blue Ice", "Frozen Grottoes", "Cold Fire", "Heart of Winter"],
        .sunken: ["Wet Sand", "Drowned Galleries", "Coral Halls", "Boiling Springs", "The Abyss"],
    ]
}

extension GameEngine {
    public var mine: Mine { state.late.mine }
    public var areMinesOpen: Bool { state.deepestEver >= Mine.depth || mine != .old }
    public func deepest(in m: Mine) -> Int { m == .old ? state.deepestEver : state.late.mineBest[m, default: 0] }

    /// Frostpeak: something keeps the crew warm.
    public var isWarm: Bool { isAleActive || isVeinActive || isOnShift }
    /// Sunken Mine: the water is in. It follows the time played.
    public var isHighTide: Bool { Int(state.playTime / Mine.tide) % 2 == 1 }
    public var tideTurnsIn: Double { Mine.tide - state.playTime.truncatingRemainder(dividingBy: Mine.tide) }

    var mineSwings: Double { mine == .frozen ? (isWarm ? Mine.warm : Mine.cold) : 1 }
    var mineDamage: Double { mine == .sunken ? (isHighTide ? Mine.highDamage : Mine.lowDamage) : 1 }
    var mineGemChance: Double { mine == .sunken && isHighTide ? Mine.highGems : 1 }

    /// Core Shards this run gives at `depth`.
    func shards(atDepth d: Int) -> Int { Int(Double(Rebirth.shards(forDepth: d)) * (mine == .old ? 1 : Mine.elsewhere) + 1e-9) }

    // MARK: Pages of the other mines

    public func pages(in m: Mine) -> [LostPage] { LostPage.elsewhere[m] ?? LostPage.all }
    public func pagesFound(in m: Mine) -> Int { m == .old ? pagesFound : pages(in: m).prefix { $0.depth <= deepest(in: m) }.count }
    public func pagesRead(in m: Mine) -> Int { m == .old ? state.pagesRead : state.late.minePages[m, default: 0] }
    public func readPages(in m: Mine, upTo n: Int) {
        if m == .old { readPages(upTo: n) } else { state.late.minePages[m] = max(pagesRead(in: m), min(n, pagesFound(in: m))) }
    }
}
