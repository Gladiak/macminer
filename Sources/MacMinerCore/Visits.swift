import Foundation

/// Small surprises: now and then someone or something turns up in the shaft and stays for a while. Missing one costs
/// nothing, so they never light the menu bar lamp. Design: workbook §5d.
public enum Visit: String, CaseIterable, Codable, Sendable, Identifiable {
    /// A merchant with rare gems for the collection.
    case mole
    /// Mushrooms, light, and two rare gems on the floor.
    case grotto
    /// A lamp far away in the rock. It waves back.
    case stranger

    public var id: String { rawValue }

    /// Seconds between two visits, and before the first.
    static let interval: ClosedRange<Double> = 10_800...18_000
    static let first = 5400.0

    public var name: String {
        switch self {
        case .mole: "A mole with a suitcase"
        case .grotto: "A glowing grotto"
        case .stranger: "A light, far away"
        }
    }

    /// Seconds it stays.
    var length: Double {
        switch self {
        case .mole: 7200
        case .grotto: 5400
        case .stranger: 2700
        }
    }
}

public struct MoleOffer: Sendable, Equatable {
    public let gem: GemType
    public let count: Int
    /// In gems.
    public let price: Big
}

extension GameEngine {
    /// Who is here now.
    public var visit: Visit? { state.visitRemaining > 0 ? state.visit : nil }

    /// What the mole sells today: gems for the collection, at the price the mine would pay for them.
    public var moleOffer: MoleOffer {
        let u = WorldHash.unit(state.visitSerial, 1, 62, seed: state.seed)
        let gem: GemType = u < 0.45 ? .emerald : u < 0.8 ? .amethyst : .diamond
        let count = gem == .diamond ? 1 : gem == .amethyst ? 2 : 4
        return MoleOffer(gem: gem, count: count, price: gemValue(gem, depth: state.maxDepth) * Double(count))
    }

    /// The gems on the floor of the grotto.
    func grottoLoot() -> ExpeditionLoot { rareLoot(count: 2, serial: state.visitSerial, salt: 63) }

    func nextVisitor(serial: Int) -> Visit {
        // The clerk's lamp only makes sense to those who have read a few of his pages.
        let pool: [Visit] = pagesFound >= 6 ? [.mole, .grotto, .stranger, .mole, .grotto] : [.mole, .grotto]
        return pool[serial % pool.count]
    }
}
