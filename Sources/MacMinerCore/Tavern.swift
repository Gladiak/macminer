import Foundation

/// The Tavern: dwarves train with pixels and each one has an ability; specialists can be hired;
/// a Round of ale doubles pixel income for a while. Design and numbers: workbook §5b.
public enum Tavern {
    /// Pixel cost of the first training level, by dwarf id (joining order).
    static let trainingBase: [Double] = [500, 2_000, 8_000, 30_000]
    static let trainingGrowth = 1.9
    /// Abilities approach their cap like the Lantern: each level adds `1 − decay` of what is left.
    /// Open-ended dwarf multipliers compound through the upgrades and halve the run (workbook §10).
    static let abilityDecay = 0.88

    /// Highest training level: 20 for the abilities (92% of the cap), 10 for Bofrik.
    public static func maxLevel(dwarf id: Int) -> Int { id == 3 ? 10 : 20 }

    /// Round of ale: price in seconds of current pixel income, duration, cooldown (from the moment it is drunk).
    /// Sized for a companion game opened every couple of hours (v1.4): 30 min of ×2 for 12 min of income.
    public static let aleCostSeconds = 720.0
    public static let aleDuration = 1800.0
    public static let aleCooldown = 7200.0
    public static let aleMultiplier = 2.0

    /// Pixel cost of training dwarf `id` from `level` to `level + 1`.
    public static func trainingCost(dwarf id: Int, level: Int) -> Big {
        (Big(trainingBase[id]) * Big.pow(trainingGrowth, Double(level))).ceiled
    }

    /// Bofrik: offline hours and offline yield per level.
    public static let bofrikHoursPerLevel = 1.0
    public static let bofrikYieldPerLevel = 0.05

    /// Odo Lanternwick: base gem chance and gem vein length.
    public static let lamplighterGemChance = 0.02
    public static let lamplighterVeinFactor = 1.5
}

/// What a dwarf's training improves.
public enum DwarfAbility: Sendable, Equatable {
    /// `cap`: the most the ability can add (0.25 = +25%), approached level after level.
    case swings(cap: Double)
    case damage(cap: Double)
    case gemValue(cap: Double)
    case offline

    /// By dwarf id: Brunilda, Durgo, Ilsa, Bofrik.
    public static func of(dwarf id: Int) -> DwarfAbility {
        switch id {
        case 0: .swings(cap: 0.25)
        case 1: .damage(cap: 0.30)
        case 2: .gemValue(cap: 0.60)
        default: .offline
        }
    }

    public var name: String {
        switch self {
        case .swings: "Rallying cry"
        case .damage: "Heavy blow"
        case .gemValue: "Keen eye"
        case .offline: "Old habits"
        }
    }
}

/// A specialist hired at the Tavern. Hires survive the Rebirth.
public enum Hire: String, CaseIterable, Codable, Sendable, Identifiable {
    case smith, lamplighter, scout

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .smith: "Grenna Ashforge"
        case .lamplighter: "Odo Lanternwick"
        case .scout: "Maggra Deepdelve"
        }
    }

    public var role: String {
        switch self {
        case .smith: "Smith"
        case .lamplighter: "Lamplighter"
        case .scout: "Scout"
        }
    }

    /// Run depth needed to hire.
    public var depth: Int {
        switch self {
        case .smith: 150
        case .lamplighter: 300
        case .scout: 450
        }
    }

    public var effect: String {
        switch self {
        case .smith: "Opens the Forge: gems inlaid in the pickaxe"
        case .lamplighter: "+2% gem chance, gem veins last 50% longer"
        case .scout: "Leads expeditions that bring back rare gems"
        }
    }

    /// Pixel price: about 30 layers' worth of HP at the hiring depth.
    public var cost: Big { (Balance.hp(depth: depth) * 30).ceiled }
}

/// Before → after of a dwarf's next training level.
public struct TrainingPreview: Sendable, Equatable {
    public let before: String
    public let after: String
    /// Relative income increase, e.g. 0.1 = +10%.
    public let gain: Double?
    public let gainUnit: String?
}

extension GameEngine {
    public func dwarfLevel(_ id: Int) -> Int { state.dwarfLevels[id, default: 0] }

    public func isHired(_ h: Hire) -> Bool { state.hires.contains(h) }

    public func hasJoined(_ d: Dwarf) -> Bool { level(.squad) >= d.joinsAtSquadLevel }

    func abilityMultiplier(dwarf id: Int, level l: Int) -> Big {
        switch DwarfAbility.of(dwarf: id) {
        case let .swings(cap), let .damage(cap), let .gemValue(cap):
            Big(1 + cap * (1 - Foundation.pow(Tavern.abilityDecay, Double(l))))
        case .offline: .one
        }
    }

    /// Brunilda: swings per second of the whole crew.
    public var tavernSwingMultiplier: Big { abilityMultiplier(dwarf: 0, level: dwarfLevel(0)) }
    /// Durgo: damage per hit.
    public var tavernDamageMultiplier: Big { abilityMultiplier(dwarf: 1, level: dwarfLevel(1)) }
    /// Ilsa: gem value.
    public var tavernGemValueMultiplier: Big { abilityMultiplier(dwarf: 2, level: dwarfLevel(2)) }
    /// Gem rarity: Geologist levels plus half of Ilsa's.
    public var rarityLevel: Int { level(.geologist) + dwarfLevel(2) / 2 + (has(.coreBit) ? 10 : 0) + (has(.loadedDice) ? Gift.dice : 0) }

    public var isAleActive: Bool { state.aleRemaining > 0 }
    /// What a round multiplies pixels by.
    public var aleStrength: Double { has(.strongBrew) ? Gift.brew : Tavern.aleMultiplier }
    public var aleMultiplier: Big { isAleActive ? Big(aleStrength) : .one }
    /// Seconds a round lasts.
    public var aleDuration: Double { Tavern.aleDuration * (has(.storyteller) ? 1.5 : 1) }
    public var aleCost: Big { (pixelsPerSecond / aleMultiplier * Tavern.aleCostSeconds).ceiled }
    public var canDrinkAle: Bool { state.oath != .dryTavern && !isAleActive && state.aleCooldown <= 0 && state.pixels >= aleCost && !aleCost.isZero }

    public func trainingCost(_ d: Dwarf) -> Big { Tavern.trainingCost(dwarf: d.id, level: dwarfLevel(d.id)) }

    public func isMaxed(_ d: Dwarf) -> Bool { dwarfLevel(d.id) >= Tavern.maxLevel(dwarf: d.id) }

    public func canTrain(_ d: Dwarf) -> Bool { state.oath != .dryTavern && hasJoined(d) && !isMaxed(d) && state.pixels >= trainingCost(d) }

    public func canHire(_ h: Hire) -> Bool {
        !isHired(h) && state.maxDepth >= h.depth && state.pixels >= h.cost
    }

    /// Before → after of training `d` once more.
    public func trainingPreview(_ d: Dwarf) -> TrainingPreview {
        let l = dwarfLevel(d.id)
        func x(_ b: Big) -> String { NumberFormat.multiplier(b) }
        switch DwarfAbility.of(dwarf: d.id) {
        case .swings, .damage, .gemValue:
            let a = abilityMultiplier(dwarf: d.id, level: l), b = abilityMultiplier(dwarf: d.id, level: l + 1)
            let unit = DwarfAbility.of(dwarf: d.id).isGem ? "gems/s" : "pixels/s"
            return TrainingPreview(before: x(a), after: x(b), gain: (b / a).doubleValue - 1, gainUnit: unit)
        case .offline:
            let h = Tavern.bofrikHoursPerLevel, y = Tavern.bofrikYieldPerLevel * 100
            return TrainingPreview(before: "+\(Int(h * Double(l))) h +\(Int(y * Double(l)))%",
                                   after: "+\(Int(h * Double(l + 1))) h +\(Int(y * Double(l + 1)))%",
                                   gain: nil, gainUnit: nil)
        }
    }

    /// Income increase per pixel of the next training level (nil for Bofrik, whose ability is offline only).
    public func trainingScore(_ d: Dwarf) -> Double? {
        guard state.oath != .dryTavern, hasJoined(d), !isMaxed(d), let g = trainingPreview(d).gain, g > 0 else { return nil }
        let c = trainingCost(d).doubleValue
        guard c > 0, c.isFinite else { return nil }
        return Foundation.log(1 + g) / c
    }

    /// What the dwarf's ability does, in a few words.
    public func abilityText(_ d: Dwarf) -> String {
        switch DwarfAbility.of(dwarf: d.id) {
        case .swings: "swings"
        case .damage: "damage"
        case .gemValue: "gem value"
        case .offline: "offline"
        }
    }
}

extension DwarfAbility {
    var isGem: Bool { if case .gemValue = self { true } else { false } }
}
