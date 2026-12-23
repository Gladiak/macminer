import Foundation

/// What a fallen guardian leaves to choose from: one gift out of three, until the next Rebirth. Each one can be taken
/// once in a run. Many lean on something else (the ale, the gems, the tunnels, other gifts), so what is right depends
/// on what the run already has. Design: workbook §5e.
public enum Gift: String, CaseIterable, Codable, Sendable, Identifiable {
    case oldMaps, powderKeg, trophyWall, goldenRubble, deepVeins, strongBrew, spoils, haggler
    case loadedDice, overtime, heavyHands, cursedPick, glassHammer, drillSergeant, snowball, bothRoads

    /// Gifts to choose from each time.
    static let offered = 3
    static let brew = 3.0, dice = 20, extraFinds = 4

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .oldMaps: "Old Maps"
        case .powderKeg: "Powder Keg"
        case .trophyWall: "Trophy Wall"
        case .goldenRubble: "Golden Rubble"
        case .deepVeins: "Deep Veins"
        case .strongBrew: "Strong Brew"
        case .spoils: "Spoils"
        case .haggler: "Haggler"
        case .loadedDice: "Loaded Dice"
        case .overtime: "Overtime"
        case .heavyHands: "Heavy Hands"
        case .cursedPick: "Cursed Pick"
        case .glassHammer: "Glass Hammer"
        case .drillSergeant: "Drill Sergeant"
        case .snowball: "Snowball"
        case .bothRoads: "Both Roads"
        }
    }

    public var effect: String {
        switch self {
        case .oldMaps: "Tunnels lose their drawback"
        case .powderKeg: "Explosions twice as strong"
        case .trophyWall: "+4% damage for each relic"
        case .goldenRubble: "Pixels up by as much as your gem chance"
        case .deepVeins: "Gem veins last 3 times as long"
        case .strongBrew: "Ale gives ×3, not ×2"
        case .spoils: "Guardians leave 4 more rare gems"
        case .haggler: "Shop prices −10%"
        case .loadedDice: "Rarer gems, like 20 Geologist levels"
        case .overtime: "+50% damage during work shifts"
        case .heavyHands: "Your clicks hit 3 times as hard"
        case .cursedPick: "Damage ×1.4, gem chance halved"
        case .glassHammer: "Pixels ×1.4, guardians twice as tough"
        case .drillSergeant: "+1% swings per training level"
        case .snowball: "+5% damage for each gift you hold"
        case .bothRoads: "Tools at level 50 take both roads"
        }
    }
}

extension GameEngine {
    public func has(_ g: Gift) -> Bool { state.gifts.contains(g) }

    /// Guardians behind the crew in this run, plus the gift the Strongbox carried over. A shaft that starts deep finds their gifts at the entrance.
    var giftsEarned: Int {
        let guardians = max(0, (state.depth - 1) / Guardian.spacing)
        return min(Gift.allCases.count, trial == .draft ? Trial.draftGifts : guardians * (trial == .stair ? 2 : 1) + (state.keptGift ? 1 : 0))
    }
    /// Gifts not chosen yet.
    public var giftsWaiting: Int { max(0, giftsEarned - state.gifts.count) }

    /// The three on offer, four with the Fourfold Key (fewer when hardly any is left; nil: nothing to choose).
    public var giftOffer: [Gift]? {
        guard giftsWaiting > 0 else { return nil }
        var pool = Gift.allCases.filter { !has($0) && isUseful($0) }
        guard !pool.isEmpty else { return nil }
        return (0..<min(has(.key) ? Gift.offered + 1 : Gift.offered, pool.count)).map { i in
            let u = WorldHash.unit(state.gifts.count * 8 + i, state.rebirths, 65, seed: state.seed)
            return pool.remove(at: min(pool.count - 1, Int(u * Double(pool.count))))
        }
    }

    /// Nothing the oath of this run forbids.
    private func isUseful(_ g: Gift) -> Bool {
        switch (state.oath, g) {
        case (.noPowder, .powderKeg), (.dryTavern, .strongBrew), (.dryTavern, .drillSergeant): false
        default: true
        }
    }

    // Together, by what they change.
    var giftDamage: Double {
        (has(.trophyWall) ? 1 + 0.04 * Double(relicsFound) : 1) * (has(.cursedPick) ? 1.4 : 1) * (has(.overtime) && isOnShift ? 1.5 : 1)
            * (has(.snowball) ? 1 + 0.05 * Double(state.gifts.count) : 1) * (has(.avalanche) ? 1.25 : 1)
    }
    var giftSwings: Double { (has(.drillSergeant) ? 1 + 0.01 * Double(state.dwarfLevels.values.reduce(0, +)) : 1) * (has(.bootCamp) ? 1.15 : 1) }
    var giftPixels: Double { (has(.glassHammer) ? 1.4 : 1) * (has(.goldenRubble) ? 1 + gemChance : 1) * (has(.liquidGold) && isAleActive ? 1.3 : 1) }
    var giftGemChance: Double { has(.cursedPick) && !has(.devilsBargain) ? 0.5 : 1 }
}

/// Where the crew puts its strength. Free to change at any time: the point is to match it to what comes next
/// (a guardian, a price in gems, a long meeting).
public enum CrewOrder: String, CaseIterable, Codable, Sendable, Identifiable {
    case steady, dig, haul, prospect

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .steady: "Steady"
        case .dig: "Dig"
        case .haul: "Haul"
        case .prospect: "Prospect"
        }
    }

    /// What it gives and what it takes.
    public var good: String {
        switch self {
        case .steady: "A bit of everything"
        case .dig: "Digging +60%"
        case .haul: "Pixels +20%"
        case .prospect: "Gems +40%"
        }
    }
    public var bad: String? {
        switch self {
        case .steady: nil
        case .dig: "Pixels, gems −15%"
        case .haul: "Gems −30%"
        case .prospect: "Pixels −15%"
        }
    }

    /// The crew takes orders once it has dug this deep.
    public static let depth = 120

    // Pixels and gems come with the layers: digging faster would raise them too, so they are divided by it.
    var damage: Double { self == .dig ? 1.6 : 1 }
    var pixels: Double {
        switch self {
        case .steady: 1
        case .dig: 0.85 / 1.6
        case .haul: 1.2
        case .prospect: 0.85
        }
    }
    var gemChance: Double {
        switch self {
        case .steady: 1
        case .dig: 0.85 / 1.6
        case .haul: 0.7
        case .prospect: 1.4
        }
    }
    /// The same without what it takes (the core collection of the Museum).
    var freePixels: Double { self == .dig ? 1 / 1.6 : max(1, pixels) }
    var freeGemChance: Double { self == .dig ? 1 / 1.6 : max(1, gemChance) }
}

/// A crack that glitters in the working layer while the player watches. Hitting it is worth seconds of digging, more
/// with every hit in a row, and every fifth one frees a gem. Letting it go only costs one step of the streak.
public struct WeakSpot: Sendable, Equatable {
    /// Block of the layer, 0…2.
    public let column: Int
    public var remaining: Double

    public static let stay = 6.0
    static let pause: ClosedRange<Double> = 4...8
    /// Seconds of digging of the first hit, what each step of the streak adds, and its last step.
    static let seconds = 3.0, step = 0.2
    public static let maxStreak = 8
    static let gemEvery = 5
}

extension GameEngine {
    public var areOrdersOpen: Bool { state.deepestEver >= CrewOrder.depth || state.order != .steady }

    /// Damage of the next clean hit.
    var weakSpotDamage: Big {
        dps * WeakSpot.seconds * (1 + WeakSpot.step * Double(min(streak, WeakSpot.maxStreak - 1))) * (has(.heavyHands) ? 3 : 1)
    }

    /// Only while the popover is open.
    func advanceWeakSpot(by dt: Double) {
        guard isWatched else {
            weakSpot = nil
            return
        }
        if weakSpot != nil {
            weakSpot!.remaining -= dt
            if weakSpot!.remaining <= 0 {
                weakSpot = nil
                streak = max(0, streak - 1)
            }
            return
        }
        guard areWeakSpotsOpen else { return }
        nextSpotIn -= dt
        guard nextSpotIn <= 0 else { return }
        spotSerial += 1
        let r = WeakSpot.pause
        nextSpotIn = r.lowerBound + (r.upperBound - r.lowerBound) * WorldHash.unit(spotSerial, 1, 66, seed: state.seed)
        weakSpot = WeakSpot(column: Int(WorldHash.unit(spotSerial, 0, 66, seed: state.seed) * Double(Balance.blocksPerLayer)), remaining: WeakSpot.stay)
    }
}
