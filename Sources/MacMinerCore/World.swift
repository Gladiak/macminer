import Foundation

// MARK: - Deterministic hash

/// Deterministic hash (SplitMix64) → [0, 1). Decides in advance, and always the same way,
/// where the gems are: the scene shows them in blocks before they are broken.
public enum WorldHash {
    public static func unit(_ a: Int, _ b: Int, _ salt: UInt64, seed: UInt64) -> Double {
        var z = seed &+ salt &* 0x9E37_79B9_7F4A_7C15
        z ^= UInt64(bitPattern: Int64(a)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z ^= UInt64(bitPattern: Int64(b)) &* 0x94D0_49BB_1331_11EB
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
}

// MARK: - Gems

public enum GemType: Int, CaseIterable, Codable, Sendable, Identifiable {
    case quartz, ruby, sapphire, emerald, amethyst, diamond

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .quartz: "Quartz"
        case .ruby: "Ruby"
        case .sapphire: "Sapphire"
        case .emerald: "Emerald"
        case .amethyst: "Amethyst"
        case .diamond: "Diamond"
        }
    }

    /// Relative value of a find.
    public var value: Double {
        switch self {
        case .quartz: 1
        case .ruby: 2
        case .sapphire: 3
        case .emerald: 5
        case .amethyst: 8
        case .diamond: 25
        }
    }

    var weight: Double {
        switch self {
        case .quartz: 50
        case .ruby: 25
        case .sapphire: 13
        case .emerald: 8
        case .amethyst: 3
        case .diamond: 1
        }
    }

    /// Depth from which the gem can appear.
    public var minDepth: Int {
        switch self {
        case .quartz, .ruby: 0
        case .sapphire: 50
        case .emerald, .amethyst: 200
        case .diamond: 500
        }
    }

    /// Gems worth a notification.
    public var isRare: Bool { rawValue >= GemType.emerald.rawValue }

    /// Weights at the given depth; the Geologist shifts the distribution toward rare gems.
    static func weights(depth: Int, geologist: Int) -> [Double] {
        allCases.map { g in
            guard depth >= g.minDepth else { return 0 }
            return g.weight * (1 + 0.05 * Double(geologist) * Double(g.rawValue))
        }
    }

    /// Average value of a find (for offline estimates).
    static func averageValue(depth: Int, geologist: Int) -> Double {
        let w = weights(depth: depth, geologist: geologist)
        let total = w.reduce(0, +)
        return zip(allCases, w).reduce(0) { $0 + $1.0.value * $1.1 } / total
    }

    static func pick(_ u: Double, depth: Int, geologist: Int) -> GemType {
        let w = weights(depth: depth, geologist: geologist)
        var x = u * w.reduce(0, +)
        for (g, wi) in zip(allCases, w) {
            x -= wi
            if x < 0 { return g }
        }
        return .quartz
    }
}

/// A gem found by breaking a layer.
public struct GemFind: Sendable, Equatable {
    public let column: Int
    public let type: GemType
    public let value: Big
}

// MARK: - Biomes (endless: after the Core, biomes repeat in deeper cycles)

public struct Biome: Sendable, Equatable {
    /// Base look: 0 topsoil, 1 bedrock, 2 crystals, 3 magma, 4 core.
    public let style: Int
    /// 0 for the first pass, then 1, 2… (the scene rotates the hue).
    public let cycle: Int
    public let startDepth: Int
    public let endDepth: Int?
    public var mine: Mine = .old

    private static let starts = [0, 50, 200, 500, 1000]
    /// After 2000 m: 1000 m cycles of bedrock → crystals → magma → core (250 m each).
    static let cycleLength = 1000
    static let cycleStart = 2000

    public var name: String {
        let base = Mine.biomes[mine]![style]
        return cycle == 0 ? base : "\(base) \(Self.roman(cycle + 1))"
    }

    /// Every mountain has the same borders, each with names and looks of its own.
    public static func at(depth: Int, mine: Mine) -> Biome {
        var b = at(depth: depth)
        b.mine = mine
        return b
    }

    public static func at(depth: Int) -> Biome {
        if depth < cycleStart {
            var i = 0
            for (k, s) in starts.enumerated() where depth >= s { i = k }
            let end = i + 1 < starts.count ? starts[i + 1] : cycleStart
            return Biome(style: i, cycle: 0, startDepth: starts[i], endDepth: end)
        }
        let offset = depth - cycleStart
        let cycle = offset / cycleLength + 1
        let within = offset % cycleLength
        let part = within / 250
        let start = cycleStart + (cycle - 1) * cycleLength + part * 250
        return Biome(style: part + 1, cycle: cycle, startDepth: start, endDepth: start + 250)
    }

    static func roman(_ n: Int) -> String {
        let table: [(Int, String)] = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                                      (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var n = n
        var out = ""
        for (v, s) in table {
            while n >= v { out += s; n -= v }
        }
        return out
    }
}

// MARK: - The dwarf crew

public struct Dwarf: Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let role: String
    /// "Dwarf Crew" level at which they join (0 = there from the start).
    public let joinsAtSquadLevel: Int
    public let lines: [String]

    public static let crew: [Dwarf] = [
        Dwarf(id: 0, name: "Brunilda Ironbeard", role: "Dig Boss", joinsAtSquadLevel: 0,
              lines: ["By my granny's beard!", "That one's a keeper!", "Dig, lads, dig!", "Better stuff further down."]),
        Dwarf(id: 1, name: "Durgo Darkhammer", role: "Rockbreaker", joinsAtSquadLevel: 1,
              lines: ["Shiny!", "Hah! Easy.", "More ale, more gems.", "One more swing and done."]),
        Dwarf(id: 2, name: "Ilsa Goldeye", role: "Gem Seeker", joinsAtSquadLevel: 4,
              lines: ["I saw it first!", "What a perfect cut...", "Into the cart!", "I smell sapphires."]),
        Dwarf(id: 3, name: "Bofrik Whitestone", role: "Veteran", joinsAtSquadLevel: 10,
              lines: ["In my day they were bigger.", "Hmm, not bad.", "One more swing!", "Easy, easy..."]),
    ]

    public static func members(squadLevel: Int) -> [Dwarf] {
        crew.filter { squadLevel >= $0.joinsAtSquadLevel }
    }
}
