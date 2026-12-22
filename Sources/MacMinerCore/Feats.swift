import Foundation

/// Long goals of the Guild, five stars each. Stars make ranks; a rank is a title, a look for the pickaxe and better
/// contracts. Everything is read from what the game already counts. Design: workbook §5f.
public enum Feat: Int, CaseIterable, Sendable, Identifiable {
    case depth, layers, rebirths, contracts, shifts, expeditions, diamonds
    case seals, ancients, combos, museum, medals, mines, bird

    public static let stars = 5
    public var id: Int { rawValue }

    public var name: String {
        switch self {
        case .depth: "Deeper"
        case .layers: "One More Layer"
        case .rebirths: "From the Top"
        case .contracts: "Paperwork"
        case .shifts: "Colleagues"
        case .expeditions: "Good Boots"
        case .diamonds: "Best Friends"
        case .seals: "Our Word"
        case .ancients: "Respect Your Elders"
        case .combos: "Happy Accidents"
        case .museum: "Curators"
        case .medals: "Odd Jobs"
        case .mines: "Other Mountains"
        case .bird: "The Bird"
        }
    }

    /// What is counted.
    public var unit: String {
        switch self {
        case .depth: "m deep"
        case .layers: "layers"
        case .rebirths: "Rebirths"
        case .contracts: "contracts"
        case .shifts: "full shifts"
        case .expeditions: "expeditions"
        case .diamonds: "diamonds"
        case .seals: "oath seals"
        case .ancients: "ancients felled"
        case .combos: "gift pairs"
        case .museum: "finds"
        case .medals: "medals"
        case .mines: "m elsewhere"
        case .bird: "friendship"
        }
    }

    public var goals: [Int] {
        switch self {
        case .depth: [500, 1000, 1500, 2000, 3000]
        case .layers: [500, 5_000, 20_000, 60_000, 150_000]
        case .rebirths: [1, 5, 12, 25, 50]
        case .contracts: [10, 100, 500, 1500, 4000]
        case .shifts: [1, 10, 40, 100, 250]
        case .expeditions: [1, 20, 80, 200, 500]
        case .diamonds: [1, 50, 300, 1500, 5000]
        case .seals: [1, 5, 10, 17, 25]
        case .ancients: [1, 5, 20, 50, 100]
        case .combos: [1, 3, 6, 9, 12]
        case .museum: [1, 7, 14, 21, 28]
        case .medals: [1, 4, 9, 14, 20]
        case .mines: [300, 800, 1200, 1700, 2300]
        case .bird: [5, 22, 50, 95, 125]
        }
    }
}

/// Eight ranks in the Guild.
public enum GuildRank: Int, CaseIterable, Sendable, Identifiable {
    case apprentice, digger, journeyman, shaftwright, stonewarden, master, deepLord, legend

    /// More for each rank from every contract.
    public static let contractBonus = 0.1
    public var id: Int { rawValue }
    public var stars: Int { [0, 6, 13, 21, 30, 40, 51, 63][rawValue] }

    public var title: String {
        ["Apprentice", "Digger", "Journeyman", "Shaftwright", "Stonewarden", "Guild Master", "Deep Lord", "Legend Below"][rawValue]
    }
}

/// How the crew's pickaxes look: one for each rank, only for show.
public enum PickaxeLook: String, CaseIterable, Codable, Sendable, Identifiable {
    case plain, ember, moss, tide, rose, moon, sun, rainbow

    public var id: String { rawValue }
    public var rank: GuildRank { GuildRank(rawValue: Self.allCases.firstIndex(of: self)!)! }

    public var name: String {
        switch self {
        case .plain: "Plain"
        case .ember: "Ember"
        case .moss: "Moss"
        case .tide: "Tide"
        case .rose: "Rose"
        case .moon: "Moon"
        case .sun: "Sun"
        case .rainbow: "Rainbow"
        }
    }
}

extension GameEngine {
    public func count(_ f: Feat) -> Int {
        let s = state
        return switch f {
        case .depth: s.deepestEver
        case .layers: s.layersBroken
        case .rebirths: s.rebirths
        case .contracts: s.contractsDone
        case .shifts: s.shiftsDone
        case .expeditions: s.expeditionSerial
        case .diamonds: s.gemsFound[.diamond, default: 0]
        case .seals: sealsEarned
        case .ancients: s.late.ancients
        case .combos: s.late.combos.count
        case .museum: findsOwned
        case .medals: medalsEarned
        case .mines: s.late.mineBest.values.max() ?? 0
        case .bird: s.pipBond
        }
    }

    public func stars(_ f: Feat) -> Int { let n = count(f); return f.goals.prefix { $0 <= n }.count }
    public var starsEarned: Int { Feat.allCases.reduce(0) { $0 + stars($1) } }
    public var rank: GuildRank { let n = starsEarned; return GuildRank.allCases.last { $0.stars <= n } ?? .apprentice }
    public func canCarry(_ l: PickaxeLook) -> Bool { rank.rawValue >= l.rank.rawValue }
    public func carry(_ l: PickaxeLook) { if canCarry(l) { state.late.look = l } }

    /// Announces a new rank, once.
    func checkRank() {
        let r = rank
        guard r.rawValue > state.late.rankSeen else { return }
        state.late.rankSeen = r.rawValue
        emit(.promoted(r))
    }
}
