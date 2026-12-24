import Foundation

/// A special shaft: an hour of digging under an odd rule, from the grass, with its own record. The real shaft waits,
/// and the crew's second shift keeps it going meanwhile. Always open, never in a hurry. Design: workbook §5f.
public enum Trial: String, CaseIterable, Codable, Sendable, Identifiable, CodingKeyRepresentable {
    case draft, stair, thunder, lonePick

    /// Seconds on the clock; it runs only while the shaft is being dug.
    public static let length = 3600.0
    /// Depth ever reached to open them.
    public static let depth = 500
    /// Best depth for each medal; every medal pays this many shards more than the one before.
    public static let medals = 5
    static let prize = 3

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .draft: "The Draft"
        case .stair: "Giants' Stair"
        case .thunder: "Thunder Shaft"
        case .lonePick: "Lone Pick"
        }
    }

    public var rule: String {
        switch self {
        case .draft: "Six gifts to choose at the entrance, none on the way"
        case .stair: "Guardians 5 times as tough, two gifts from each"
        case .thunder: "The crew barely swings; explosions do the work"
        case .lonePick: "Only the Pickaxe is for sale, at half price"
        }
    }

    public var goals: [Int] {
        switch self {
        case .draft: [300, 500, 750, 1000, 1300]
        case .stair: [300, 550, 800, 1050, 1350]
        case .thunder: [300, 550, 800, 1050, 1350]
        case .lonePick: [150, 300, 500, 700, 950]
        }
    }

    static let draftGifts = 6, stairToughness = 5.0, thunderSwings = 0.15, thunderBlast = 8.0, thunderLevel = 5
}

extension GameEngine {
    public var areTrialsOpen: Bool { state.deepestEver >= Trial.depth }
    public var trial: Trial? { state.late.trial }
    public func best(_ t: Trial) -> Int { state.late.trialBest[t, default: 0] }
    public func medals(_ t: Trial) -> Int { let b = best(t); return t.goals.prefix { $0 <= b }.count }
    public var medalsEarned: Int { Trial.allCases.reduce(0) { $0 + medals($1) } }
    /// Shards of the next medal.
    public func prize(_ t: Trial) -> Int { Trial.prize * (medals(t) + 1) }

    @discardableResult
    public func start(_ t: Trial) -> Bool {
        guard areTrialsOpen, trial == nil else { return false }
        var s = state
        s.bestDepth = s.deepestEver
        s.late.parked = s.run
        s.late.trial = t
        s.late.trialLeft = Trial.length
        let head = 5 * s.shardLevel(.headStart)
        var levels: [UpgradeID: Int] = head > 0 ? [.pickaxe: head] : [:]
        if t != .lonePick, head > 0 { (levels[.squad], levels[.cart]) = (head, head) }
        if t == .thunder { levels[.dynamite] = Trial.thunderLevel }
        s.run = Run(depth: 0, maxDepth: 0, layerDamage: .zero, pixels: .zero, gems: .zero, levels: levels, dwarfLevels: [:], contracts: [],
                    dynamiteTimer: 0, veinRemaining: 0, nextVeinIn: 600, aleRemaining: 0, aleCooldown: 0, tunnel: nil, tunnelDepth: 0,
                    paths: [:], oath: nil, gifts: [], keptGift: false, order: .steady, mine: .old, lode: nil)
        state = s
        refillContracts()
        emit(.trialStarted(t))
        return true
    }

    /// Time is up, or the player has had enough: the depth is written down and the real shaft goes on.
    @discardableResult
    public func endTrial() -> Int? {
        guard let t = trial, let run = state.late.parked else { return nil }
        let depth = state.maxDepth, before = medals(t), record = depth > best(t)
        let away = Trial.length - state.late.trialLeft
        if record { state.late.trialBest[t] = depth }
        let won = medals(t) - before
        let shards = (0..<won).reduce(0) { $0 + Trial.prize * (before + $1 + 1) }
        state.shards += shards
        state.lifetimeShards += shards
        state.run = run
        state.late.trial = nil
        state.late.parked = nil
        state.late.trialLeft = 0
        // The second shift dug the real shaft all the while.
        let damage = dps * away
        if breakInBulk(damage: state.layerDamage + damage).layers == 0 { state.layerDamage += damage }
        refillContracts()
        emit(.trialOver(t, depth: depth, record: record, medals: won, shards: shards))
        return depth
    }

    func advanceTrial(by dt: Double) {
        guard trial != nil else { return }
        state.late.trialLeft = max(0, state.late.trialLeft - dt)
        if state.late.trialLeft <= 0 { endTrial() }
    }

    var trialSwings: Double { trial == .thunder ? Trial.thunderSwings : 1 }
    var trialBlast: Double { trial == .thunder ? Trial.thunderBlast : 1 }
    var trialPrices: Double { trial == .lonePick ? 0.5 : 1 }
}
