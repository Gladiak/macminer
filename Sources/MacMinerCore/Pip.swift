import Foundation

/// The mine's canary. It keeps the player company and grows fond of them: a friendship that only goes up, with new
/// plumage to choose from. It never asks for anything and gives no income. Design: workbook §5d.
public enum Plumage: String, CaseIterable, Codable, Sendable, Identifiable {
    case canary, bluebird, moss, robin, lagoon, lovebird, sunset, ember, dusk

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .canary: "Canary"
        case .bluebird: "Bluebird"
        case .moss: "Moss"
        case .robin: "Robin"
        case .lagoon: "Lagoon"
        case .lovebird: "Lovebird"
        case .sunset: "Sunset"
        case .ember: "Ember"
        case .dusk: "Dusk"
        }
    }

    /// Friendship needed to wear it.
    public var bond: Int { Pip.steps[Self.allCases.firstIndex(of: self)!] }
}

public enum Pip {
    public static let defaultName = "Pip"
    public static let maxNameLength = 12

    /// Friendship points of each level. A day of work is worth 2 to 9 points: the last level takes about a month.
    public static let steps = [0, 5, 12, 22, 35, 50, 70, 95, 125]
    static let titles = ["Shy", "Curious", "Used to you", "Fond of you", "Friend", "Good friend", "Old friend", "Inseparable", "Family"]

    /// The first look of the day, a caress (three a day count), a full work shift.
    static let greeting = 2, caress = 1, caressesPerDay = 3, shift = 2

    /// 0…8.
    public static func level(bond: Int) -> Int { steps.lastIndex { $0 <= bond } ?? 0 }
}

extension GameEngine {
    public var pipLevel: Int { Pip.level(bond: state.pipBond) }
    public var pipTitle: String { Pip.titles[pipLevel] }
    /// 0…1 towards the next level (1 at the last one).
    public var pipProgress: Double {
        guard pipLevel + 1 < Pip.steps.count else { return 1 }
        let a = Pip.steps[pipLevel], b = Pip.steps[pipLevel + 1]
        return Double(state.pipBond - a) / Double(b - a)
    }
    public func canWear(_ p: Plumage) -> Bool { state.pipBond >= p.bond }
}
