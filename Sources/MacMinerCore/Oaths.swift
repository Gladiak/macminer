import Foundation

/// A run with a rule, sworn at a Rebirth: reaching the goal pays Core Shards and a seal for the Guild Hall.
/// Each oath can be kept five times, each time deeper. Breaking one costs nothing. Design: workbook §5d.
public enum Oath: String, CaseIterable, Codable, Sendable, Identifiable {
    case noPowder, dryTavern, singleLamp, smallCrew, oldWay

    public static let maxSeals = 5
    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .noPowder: "No Powder"
        case .dryTavern: "Dry Tavern"
        case .singleLamp: "Single Lamp"
        case .smallCrew: "Small Crew"
        case .oldWay: "The Old Way"
        }
    }

    public var rule: String {
        switch self {
        case .noPowder: "no Dynamite"
        case .dryTavern: "no training and no ale"
        case .singleLamp: "the Lantern stays at level 0"
        case .smallCrew: "the Crew stops at level \(Self.smallCrewLevel)"
        case .oldWay: "Core Shards give nothing"
        }
    }

    static let smallCrewLevel = 25

    /// Depth to reach with `seals` already earned.
    /// Without the Core Shards every shaft is like the first one: The Old Way asks for a little more each time.
    public func goal(seals: Int) -> Int { Rebirth.minDepth + (self == .oldWay ? 50 : 250) * seals }

    /// Core Shards for the next seal.
    public func prize(seals: Int) -> Int {
        let base = switch self {
        case .noPowder: 6
        case .dryTavern: 8
        case .singleLamp: 8
        case .smallCrew: 12
        case .oldWay: 15
        }
        return base * (seals + 1)
    }
}

extension GameEngine {
    /// Oaths come with the first Rebirth done.
    public var areOathsOpen: Bool { state.rebirths > 0 || state.oath != nil }

    public func seals(_ o: Oath) -> Int { state.seals[o, default: 0] }
    public var sealsEarned: Int { state.seals.values.reduce(0, +) }

    /// Oaths that can still be sworn.
    public var openOaths: [Oath] { Oath.allCases.filter { seals($0) < Oath.maxSeals } }

    /// Highest level the current oath allows for an upgrade.
    public func levelCap(_ id: UpgradeID) -> Int? {
        if trial == .lonePick { return id == .pickaxe ? nil : 0 }
        return switch (state.oath, id) {
        case (.noPowder, .dynamite), (.singleLamp, .lantern): 0
        case (.smallCrew, .squad): Oath.smallCrewLevel
        default: nil
        }
    }

    /// The oath leaves no room for one more level.
    public func isForbidden(_ id: UpgradeID) -> Bool { levelCap(id).map { level(id) >= $0 } ?? false }

    /// Whether the Core Shards work in this run.
    var shardsWork: Bool { state.oath != .oldWay }
}
