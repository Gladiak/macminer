import Foundation

/// Every 500 m the guardian is an ancient one: much tougher, in three phases, each with a weakness that can be read
/// in advance. Prepared, it falls like any other; unprepared, it just takes longer. Design: workbook §5f.
public enum Weakness: Int, CaseIterable, Sendable, Identifiable {
    case powder, dig, ale, shift, hits

    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .powder: "Explosions"
        case .dig: "The Dig order"
        case .ale: "A crew full of ale"
        case .shift: "A work shift"
        case .hits: "Your clicks"
        }
    }

    /// For the line above the health bar.
    public var short: String { ["explosions", "the Dig order", "ale", "a work shift", "clicks"][rawValue] }

    /// How much more it feels it.
    public var factor: Double {
        switch self {
        case .powder: 4
        case .dig: 2
        case .ale, .shift: 2.5
        case .hits: 5
        }
    }
}

public enum Ancient {
    public static let spacing = 500, phases = 3
    /// In layers of its depth: about three times a common guardian.
    static let toughness = 40.0
    /// Rare gems it leaves, on top of the common ones.
    static let finds = 6
    /// Meters above it from which the crew can prepare.
    static let warning = 25

    public static func isAt(_ depth: Int) -> Bool { depth > 0 && depth % spacing == 0 }
    public static func next(from depth: Int) -> Int { max(1, (max(0, depth) + spacing - 1) / spacing) * spacing }
}

extension GameEngine {
    public var isAncient: Bool { Ancient.isAt(state.depth) }
    /// Close enough to get ready for it.
    public var isAncientNear: Bool { Ancient.next(from: state.depth) - state.depth <= Ancient.warning }

    /// The name on the plate: "Ancient Stone Troll".
    public func guardianName(at depth: Int) -> String? {
        Guardian.at(depth).map { (Ancient.isAt(depth) ? "Ancient " : "") + $0.name(in: mine) }
    }

    /// One weakness for each phase, different in every run. Never one the oath has locked away.
    public func weaknesses(at depth: Int) -> [Weakness] {
        var pool = Weakness.allCases.filter {
            switch (state.oath, $0) {
            case (.noPowder, .powder), (.dryTavern, .ale): false
            default: true
            }
        }
        return (0..<Ancient.phases).map { i in
            pool.remove(at: min(pool.count - 1, Int(WorldHash.unit(depth + i, state.rebirths, 71, seed: state.seed) * Double(pool.count))))
        }
    }

    /// 0…2.
    public var ancientPhase: Int { min(Ancient.phases - 1, Int(layerProgress * Double(Ancient.phases))) }
    public var weakness: Weakness? { isAncient ? weaknesses(at: state.depth)[ancientPhase] : nil }

    /// Whether what `w` asks for is in place right now.
    public func isReady(_ w: Weakness) -> Bool {
        switch w {
        case .powder: level(.dynamite) > 0
        case .dig: state.order == .dig
        case .ale: isAleActive
        case .shift: isOnShift
        case .hits: true
        }
    }

    /// The part of the weakness that works by itself; explosions and clicks count when they land.
    func standingFactor(_ w: Weakness) -> Double { w != .powder && w != .hits && isReady(w) ? w.factor : 1 }
}
