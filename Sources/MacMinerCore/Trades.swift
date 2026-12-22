import Foundation

/// A dwarf trained to the top picks a trade: Brunilda after the first Rebirth, then one more dwarf with each. It stays through the Rebirth, and can be changed whenever the dwarf is
/// at the top again. Some trades work better side by side. Design: workbook §5f.
public enum Trade: String, CaseIterable, Codable, Sendable, Identifiable {
    case drummer, quartermaster, powderman, breaker, appraiser, dowser, storyteller, nightWatch

    public var id: String { rawValue }

    /// Dwarf id.
    public var dwarf: Int { Self.allCases.firstIndex(of: self)! / 2 }
    public static func of(dwarf: Int) -> [Trade] { allCases.filter { $0.dwarf == dwarf } }

    public var name: String {
        switch self {
        case .drummer: "Drummer"
        case .quartermaster: "Quartermaster"
        case .powderman: "Powder Hand"
        case .breaker: "Giant Breaker"
        case .appraiser: "Appraiser"
        case .dowser: "Dowser"
        case .storyteller: "Storyteller"
        case .nightWatch: "Night Watch"
        }
    }

    public var effect: String {
        switch self {
        case .drummer: "+12% swings"
        case .quartermaster: "Shop prices −6%"
        case .powderman: "Explosions +35%"
        case .breaker: "+50% damage to guardians"
        case .appraiser: "Gem value +15%"
        case .dowser: "Gem veins 40% more often"
        case .storyteller: "Ale lasts half again as long"
        case .nightWatch: "+25% digging while away"
        }
    }
}

/// Two trades that get along.
public enum TradePair: String, CaseIterable, Sendable, Identifiable {
    case choir, warDrums, spoilsOfWar, goodBusiness, luckyBlast, fireworks, tallTales, moonlight

    public var id: String { rawValue }

    public var trades: (Trade, Trade) {
        switch self {
        case .choir: (.drummer, .storyteller)
        case .warDrums: (.drummer, .breaker)
        case .spoilsOfWar: (.quartermaster, .breaker)
        case .goodBusiness: (.quartermaster, .appraiser)
        case .luckyBlast: (.powderman, .dowser)
        case .fireworks: (.powderman, .nightWatch)
        case .tallTales: (.appraiser, .storyteller)
        case .moonlight: (.dowser, .nightWatch)
        }
    }

    public var name: String {
        switch self {
        case .choir: "The Choir"
        case .warDrums: "War Drums"
        case .spoilsOfWar: "Spoils of War"
        case .goodBusiness: "Good Business"
        case .luckyBlast: "Lucky Blast"
        case .fireworks: "Night Fireworks"
        case .tallTales: "Tall Tales"
        case .moonlight: "Moonlight"
        }
    }

    public var effect: String {
        switch self {
        case .choir: "+15% swings while the ale flows"
        case .warDrums: "+40% damage to guardians"
        case .spoilsOfWar: "Guardians leave 1 more rare gem"
        case .goodBusiness: "Contracts pay 30% more"
        case .luckyBlast: "One explosion in 25 opens a gem vein"
        case .fireworks: "+20% digging while away"
        case .tallTales: "Expeditions bring 1 more gem"
        case .moonlight: "+10% gem chance"
        }
    }
}

extension GameEngine {
    public func trade(of dwarf: Int) -> Trade? { state.late.trades[dwarf] }
    public func has(_ t: Trade) -> Bool { state.late.trades[t.dwarf] == t }
    public func has(_ p: TradePair) -> Bool { has(p.trades.0) && has(p.trades.1) }
    /// Rebirths a dwarf wants to have seen before settling down.
    public func rebirthsForTrade(_ d: Dwarf) -> Int { d.id + 1 }
    public func canPickTrade(_ d: Dwarf) -> Bool { hasJoined(d) && isMaxed(d) && state.rebirths >= rebirthsForTrade(d) }

    /// The first dwarf at the top without a trade.
    public var tradeToChoose: Dwarf? { Dwarf.crew.first { canPickTrade($0) && trade(of: $0.id) == nil } }

    /// What `t` would share with the trades the others already have.
    public func pairs(with t: Trade) -> [TradePair] {
        TradePair.allCases.filter { $0.trades.0 == t && has($0.trades.1) || $0.trades.1 == t && has($0.trades.0) }
    }

    @discardableResult
    public func choose(_ t: Trade) -> Bool {
        guard canPickTrade(Dwarf.crew[t.dwarf]), !has(t) else { return false }
        state.late.trades[t.dwarf] = t
        emit(.tradeChosen(t))
        return true
    }

    var tradeSwings: Double { (has(.drummer) ? 1.12 : 1) * (has(TradePair.choir) && isAleActive ? 1.15 : 1) }
    var tradeGuardian: Double { (has(.breaker) ? 1.5 : 1) * (has(TradePair.warDrums) ? 1.4 : 1) }
    var tradeAway: Double { (has(.nightWatch) ? 1.25 : 1) * (has(TradePair.fireworks) ? 1.2 : 1) }
}
