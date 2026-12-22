import Foundation

// MARK: - Hash deterministico

/// Hash deterministico (SplitMix64) → [0, 1). Serve a decidere in anticipo, e sempre allo stesso modo,
/// dove sono le gemme: la scena le mostra nei blocchi prima che vengano rotti.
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

// MARK: - Gemme

public enum GemType: Int, CaseIterable, Codable, Sendable, Identifiable {
    case quartz, ruby, sapphire, emerald, amethyst, diamond

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .quartz: "Quarzo"
        case .ruby: "Rubino"
        case .sapphire: "Zaffiro"
        case .emerald: "Smeraldo"
        case .amethyst: "Ametista"
        case .diamond: "Diamante"
        }
    }

    /// Valore relativo di un ritrovamento.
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

    /// Profondità da cui la gemma può comparire.
    public var minDepth: Int {
        switch self {
        case .quartz, .ruby: 0
        case .sapphire: 50
        case .emerald, .amethyst: 200
        case .diamond: 500
        }
    }

    /// Gemme che meritano una notifica.
    public var isRare: Bool { rawValue >= GemType.emerald.rawValue }

    /// Pesi alla profondità data; il Geologo sposta la distribuzione verso le gemme rare.
    static func weights(depth: Int, geologist: Int) -> [Double] {
        allCases.map { g in
            guard depth >= g.minDepth else { return 0 }
            return g.weight * (1 + 0.05 * Double(geologist) * Double(g.rawValue))
        }
    }

    /// Valore medio di un ritrovamento (per le stime offline).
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

/// Una gemma trovata rompendo uno strato.
public struct GemFind: Sendable, Equatable {
    public let column: Int
    public let type: GemType
    public let value: Big
}

// MARK: - Biomi (infiniti: dopo il Nucleo i biomi si ripetono in cicli più profondi)

public struct Biome: Sendable, Equatable {
    /// Aspetto base: 0 terriccio, 1 roccia, 2 cristalli, 3 magma, 4 nucleo.
    public let style: Int
    /// 0 per il primo giro, poi 1, 2… (la scena ruota la tinta).
    public let cycle: Int
    public let startDepth: Int
    public let endDepth: Int?

    private static let baseNames = ["Terriccio", "Roccia", "Caverne di cristallo", "Falde di magma", "Nucleo antico"]
    private static let starts = [0, 50, 200, 500, 1000]
    /// Dopo i 2000 m: cicli di 1000 m su roccia → cristalli → magma → nucleo (250 m ciascuno).
    static let cycleLength = 1000
    static let cycleStart = 2000

    public var name: String {
        let base = Self.baseNames[style]
        return cycle == 0 ? base : "\(base) \(Self.roman(cycle + 1))"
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

// MARK: - La squadra di nani

public struct Dwarf: Sendable, Identifiable {
    public let id: Int
    public let name: String
    public let role: String
    /// Livello di "Squadra di nani" a cui si unisce (0 = c'è da subito).
    public let joinsAtSquadLevel: Int
    public let lines: [String]

    public static let crew: [Dwarf] = [
        Dwarf(id: 0, name: "Brunilda Barbaferro", role: "Capo scavo", joinsAtSquadLevel: 0,
              lines: ["Per la barba di mia nonna!", "Questa la teniamo!", "Scaviamo, ragazzi!", "Più giù c'è di meglio."]),
        Dwarf(id: 1, name: "Durgo Martelloscuro", role: "Spaccaroccia", joinsAtSquadLevel: 1,
              lines: ["Luccica!", "Hah! Facile.", "Più birra, più gemme.", "Un altro colpo e via."]),
        Dwarf(id: 2, name: "Ilsa Occhiodoro", role: "Cercagemme", joinsAtSquadLevel: 4,
              lines: ["L'avevo vista io!", "Che taglio perfetto…", "Al carrello!", "Sento odore di zaffiri."]),
        Dwarf(id: 3, name: "Bofrik Pietrabianca", role: "Veterano", joinsAtSquadLevel: 10,
              lines: ["Ai miei tempi erano più grandi.", "Mmh, niente male.", "Ancora un colpo!", "Piano, piano…"]),
    ]

    public static func members(squadLevel: Int) -> [Dwarf] {
        crew.filter { squadLevel >= $0.joinsAtSquadLevel }
    }
}
