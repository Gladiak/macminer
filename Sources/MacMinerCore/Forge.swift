import Foundation

/// A gem set in a pickaxe socket, at a grade (1, 2, 3…).
public struct Inlay: Codable, Sendable, Equatable {
    public var gem: GemType
    public var grade: Int

    public init(gem: GemType, grade: Int) {
        self.gem = gem
        self.grade = grade
    }
}

/// The Forge: Grenna Ashforge inlays gems in the pickaxe and every gem type gives its own bonus.
/// Sockets and inlays survive the Rebirth. Design and numbers: workbook §5b.
public enum Forge {
    /// One socket, plus one per pickaxe tier ever reached (Stone … Obsidian): at most 6.
    public static let maxSockets = PickaxeTier.allCases.count
    /// A critical hit deals this many times the damage (Sapphire).
    public static let critMultiplier = 5.0
    /// Crit chance never goes past this.
    public static let maxCritChance = 0.5

    /// Gem price of raising an inlay of `gem` to `grade`: 10 × 3^(grade − 1) × the gem's value.
    public static func cost(_ gem: GemType, grade: Int) -> Big {
        (Big(10 * gem.value) * Big.pow(3, Double(grade - 1))).ceiled
    }

    /// Gems of a type found overall (ever) needed to hold `grades` grades of it on the whole pickaxe:
    /// 5, 15, 45, 135… (5 × 3^(grades − 1)). Finds are not consumed: the collection becomes progress.
    public static func required(grades grade: Int) -> Int {
        5 * Int(Foundation.pow(3, Double(grade - 1)))
    }

    /// Gems spent on an inlay so far; half come back when the socket is emptied.
    public static func spent(_ inlay: Inlay) -> Big {
        (1...max(1, inlay.grade)).reduce(Big.zero) { $0 + cost(inlay.gem, grade: $1) }
    }

    /// Bonus of one grade, as a fraction.
    public static func bonusPerGrade(_ gem: GemType) -> Double {
        switch gem {
        case .quartz: 0.04
        case .ruby: 0.05
        case .sapphire: 0.01
        case .emerald: 0.004
        case .amethyst: 0.08
        case .diamond: 0.04
        }
    }

    /// What one grade does, in a few words.
    public static func bonusText(_ gem: GemType) -> String {
        "+\(NumberFormat.percent(bonusPerGrade(gem))) \(bonusStat(gem))"
    }

    /// What the gem improves.
    public static func bonusStat(_ gem: GemType) -> String {
        switch gem {
        case .quartz: "swings"
        case .ruby: "damage"
        case .sapphire: "crit chance (×\(Int(critMultiplier)))"
        case .emerald: "gem chance"
        case .amethyst: "gem value"
        case .diamond: "damage, gem value"
        }
    }
}

/// Before → after of an action at the Forge.
public struct InlayPreview: Sendable, Equatable {
    public let before: String
    public let after: String
    public let gain: Double?
    public let gainUnit: String
}

extension GameEngine {
    public var isForgeOpen: Bool { isHired(.smith) }

    /// Open sockets: 1 + the best pickaxe tier ever reached.
    public var socketCount: Int {
        1 + PickaxeTier.at(level: max(state.bestPickaxeLevel, level(.pickaxe))).rawValue
    }

    public func inlay(at socket: Int) -> Inlay? { socket < socketCount ? state.sockets[socket] : nil }

    /// Grades of `gem` set in the open sockets.
    public func inlaidGrades(_ gem: GemType) -> Int {
        (0..<socketCount).reduce(0) { $0 + (state.sockets[$1]?.gem == gem ? state.sockets[$1]!.grade : 0) }
    }

    func forgeBonus(_ gem: GemType) -> Double { Forge.bonusPerGrade(gem) * Double(inlaidGrades(gem)) }

    /// Quartz.
    public var forgeSwingMultiplier: Big { Big(1 + forgeBonus(.quartz)) }
    /// Sapphire: chance that a hit is critical.
    public var critChance: Double { min(Forge.maxCritChance, forgeBonus(.sapphire)) }
    /// Ruby, the average gain of Sapphire crits, Diamond.
    public var forgeDamageMultiplier: Big {
        Big((1 + forgeBonus(.ruby)) * (1 + critChance * (Forge.critMultiplier - 1)) * (1 + forgeBonus(.diamond)))
    }
    /// Emerald.
    public var forgeGemChance: Double { forgeBonus(.emerald) }
    /// Amethyst and Diamond.
    public var forgeGemValueMultiplier: Big { Big((1 + forgeBonus(.amethyst)) * (1 + forgeBonus(.diamond))) }

    /// The grade `gem` would have in `socket` after inlaying it there (1 if the socket is empty or holds another gem).
    public func nextGrade(_ gem: GemType, socket: Int) -> Int {
        guard let current = inlay(at: socket), current.gem == gem else { return 1 }
        return current.grade + 1
    }

    public func inlayCost(_ gem: GemType, socket: Int) -> Big { Forge.cost(gem, grade: nextGrade(gem, socket: socket)) }

    /// Total grades of `gem` on the pickaxe after inlaying it in `socket`.
    public func gradesAfter(_ gem: GemType, socket: Int) -> Int {
        let replaced = inlay(at: socket).map { $0.gem == gem ? $0.grade : 0 } ?? 0
        return inlaidGrades(gem) - replaced + nextGrade(gem, socket: socket)
    }

    /// Finds needed for `grades` grades: a third fewer with the crystal collection.
    func required(grades: Int) -> Int { has(FindSet.crystals) ? (Forge.required(grades: grades) * 2 + 2) / 3 : Forge.required(grades: grades) }

    /// Grades of `gem` the collection supports in total.
    public func supportedGrades(_ gem: GemType) -> Int {
        let found = state.gemsFound[gem, default: 0]
        var g = 0
        while required(grades: g + 1) <= found { g += 1 }
        return g
    }

    /// Finds of `gem` still missing to inlay it in `socket` (0 when the collection allows it).
    public func findsMissing(_ gem: GemType, socket: Int) -> Int {
        max(0, required(grades: gradesAfter(gem, socket: socket)) - state.gemsFound[gem, default: 0])
    }

    public func canInlay(_ gem: GemType, socket: Int) -> Bool {
        guard isForgeOpen, socket < socketCount, findsMissing(gem, socket: socket) == 0 else { return false }
        let refund = inlay(at: socket).map { $0.gem == gem ? Big.zero : (Forge.spent($0) * refundShare).floored } ?? .zero
        return state.gems + refund >= inlayCost(gem, socket: socket)
    }

    /// Gain per gem of the best inlay that fills an empty socket or raises a grade (swaps are left to the player;
    /// empty sockets are all alike, so only the first one is looked at).
    /// Used by the simulations and by the Forge's "Best" tag.
    public func bestInlay() -> (gem: GemType, socket: Int, score: Double)? {
        guard isForgeOpen else { return nil }
        var best: (GemType, Int, Double)?
        let firstEmpty = (0..<socketCount).first { inlay(at: $0) == nil }
        for socket in 0..<socketCount where inlay(at: socket) != nil || socket == firstEmpty {
            for gem in GemType.allCases {
                if let held = inlay(at: socket), held.gem != gem { continue }
                guard findsMissing(gem, socket: socket) == 0, let g = inlayPreview(gem, socket: socket).gain, g > 0 else { continue }
                let score = Foundation.log(1 + g) / inlayCost(gem, socket: socket).doubleValue
                if best == nil || score > best!.2 { best = (gem, socket, score) }
            }
        }
        return best.map { (gem: $0.0, socket: $0.1, score: $0.2) }
    }

    /// Before → after of inlaying `gem` in `socket`, on the stat that gem improves.
    public func inlayPreview(_ gem: GemType, socket: Int) -> InlayPreview {
        let now = inlaidGrades(gem)
        let then = gradesAfter(gem, socket: socket)
        let b = Forge.bonusPerGrade(gem)
        func pct(_ g: Int) -> String { g == 0 ? "+0%" : "+" + NumberFormat.percent(b * Double(g)) }
        let unit: String = switch gem {
        case .quartz, .ruby, .sapphire: "pixels/s"
        case .emerald, .amethyst: "gems/s"
        case .diamond: "pixels and gems"
        }
        var gain: Double = switch gem {
        case .sapphire:
            (1 + min(Forge.maxCritChance, b * Double(then)) * (Forge.critMultiplier - 1))
                / (1 + min(Forge.maxCritChance, b * Double(now)) * (Forge.critMultiplier - 1)) - 1
        case .emerald: (baseGemChance + b * Double(then - now)) / baseGemChance - 1
        default: (1 + b * Double(then)) / (1 + b * Double(now)) - 1
        }
        if let old = inlay(at: socket), old.gem != gem {
            // A swap also loses the old gem's bonus: the gain shown is only for the new gem's stat.
            gain = max(gain, 0)
        }
        return InlayPreview(before: pct(now), after: pct(then), gain: gain, gainUnit: unit)
    }
}
