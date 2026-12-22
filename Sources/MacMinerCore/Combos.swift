import Foundation

/// Two gifts that do something more together. Nobody tells the player: a pair is discovered by holding it, and from
/// then on the book in the Museum remembers it and the offers point it out. Design: workbook §5f.
public enum GiftCombo: String, CaseIterable, Codable, Sendable, Identifiable {
    case goldenBlast, avalanche, motherLode, oneForTheRoad, shatter, devilsBargain
    case bulkDiscount, bootCamp, treasureMap, doubleShift, liquidGold, fireworks

    /// One explosion in this many frees a rare gem (Golden Blast): about three an hour.
    static let blastOdds = 40.0

    public var id: String { rawValue }

    public var gifts: (Gift, Gift) {
        switch self {
        case .goldenBlast: (.powderKeg, .goldenRubble)
        case .avalanche: (.snowball, .trophyWall)
        case .motherLode: (.deepVeins, .loadedDice)
        case .oneForTheRoad: (.strongBrew, .overtime)
        case .shatter: (.glassHammer, .spoils)
        case .devilsBargain: (.cursedPick, .loadedDice)
        case .bulkDiscount: (.haggler, .snowball)
        case .bootCamp: (.drillSergeant, .heavyHands)
        case .treasureMap: (.oldMaps, .spoils)
        case .doubleShift: (.bothRoads, .overtime)
        case .liquidGold: (.goldenRubble, .strongBrew)
        case .fireworks: (.powderKeg, .trophyWall)
        }
    }

    public var name: String {
        switch self {
        case .goldenBlast: "Golden Blast"
        case .avalanche: "Avalanche"
        case .motherLode: "Mother Lode"
        case .oneForTheRoad: "One for the Road"
        case .shatter: "Shatter"
        case .devilsBargain: "Devil's Bargain"
        case .bulkDiscount: "Bulk Discount"
        case .bootCamp: "Boot Camp"
        case .treasureMap: "Treasure Map"
        case .doubleShift: "Double Shift"
        case .liquidGold: "Liquid Gold"
        case .fireworks: "Fireworks"
        }
    }

    public var effect: String {
        switch self {
        case .goldenBlast: "One explosion in \(Int(Self.blastOdds)) frees a rare gem"
        case .avalanche: "Damage ×1.25"
        case .motherLode: "Gems worth double during veins"
        case .oneForTheRoad: "Ale stands still during work shifts"
        case .shatter: "The Glass Hammer spares you its drawback"
        case .devilsBargain: "The Cursed Pick no longer scares gems away"
        case .bulkDiscount: "Shop prices −1% for each gift you hold"
        case .bootCamp: "+15% swings per second"
        case .treasureMap: "Museum finds twice as often"
        case .doubleShift: "Full work shifts pay double"
        case .liquidGold: "Pixels ×1.3 while the ale flows"
        case .fireworks: "Explosions half again as strong"
        }
    }
}

extension GameEngine {
    /// Both gifts are held: it works whether or not it had been discovered before.
    public func has(_ c: GiftCombo) -> Bool { has(c.gifts.0) && has(c.gifts.1) }
    public func knows(_ c: GiftCombo) -> Bool { state.late.combos.contains(c) }

    /// A known pair that taking `g` would complete.
    public func comboCompleted(by g: Gift) -> GiftCombo? {
        GiftCombo.allCases.first { knows($0) && !has(g) && ($0.gifts.0 == g && has($0.gifts.1) || $0.gifts.1 == g && has($0.gifts.0)) }
    }

    /// Writes down the pairs held for the first time. What happens in a special shaft stays there.
    func discoverCombos() {
        guard trial == nil else { return }
        for c in GiftCombo.allCases where has(c) && !knows(c) {
            state.late.combos.append(c)
            emit(.comboFound(c))
        }
    }
}
