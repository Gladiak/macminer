import Foundation

/// Where a map leads.
public enum Place: String, CaseIterable, Codable, Sendable, Identifiable {
    case fossilBed, crystalLake, buriedTavern, shardField

    static let gems = 10, shards = 4, ale = 10_800.0

    public var id: String { rawValue }

    public var name: String {
        switch self {
        case .fossilBed: "Fossil Bed"
        case .crystalLake: "Crystal Lake"
        case .buriedTavern: "Buried Tavern"
        case .shardField: "Shard Field"
        }
    }

    public var prize: String {
        switch self {
        case .fossilBed: "Something the Museum lacks"
        case .crystalLake: "\(Self.gems) more rare gems"
        case .buriedTavern: "Three hours of ale for everyone"
        case .shardField: "\(Self.shards) Core Shards"
        }
    }
}

/// Halfway through an expedition Maggra writes home with a question: always on the long ones, now and then on the short. No answer is fine too: she carries on as
/// planned. Design: workbook §5f.
public struct Letter: Sendable, Equatable {
    public struct Option: Sendable, Equatable {
        public let name: String
        public let detail: String
        /// Gems more, for sure and with luck (half of the times), odds of a map.
        let gems: Int, lucky: Int, map: Double
    }

    public let text: String
    public let options: [Option]

    static let shortTripOdds = 0.25
    public static let all: [Letter] = [
        Letter(text: "There is a door down here. Doors are not supposed to be down here. It is locked, but it looks tired.", options: [
            Option(name: "Kick it", detail: "Even odds: 8 more gems, or a sore foot", gems: 0, lucky: 8, map: 0),
            Option(name: "Leave it be", detail: "3 more gems from the corridor", gems: 3, lucky: 0, map: 0)]),
        Letter(text: "Found somebody's camp. Cold ashes, a chair with three legs, and drawings on the wall. I think it's a way to somewhere.", options: [
            Option(name: "Copy the drawings", detail: "She brings back a map", gems: 0, lucky: 0, map: 1),
            Option(name: "Search the camp", detail: "4 more gems", gems: 4, lucky: 0, map: 0)]),
        Letter(text: "The path splits. Left smells of rain, right smells of gems. I know what I would do, but you sign the papers.", options: [
            Option(name: "Follow the rain", detail: "Even odds of a map, and 1 more gem", gems: 1, lucky: 0, map: 0.5),
            Option(name: "Follow the gems", detail: "4 more gems", gems: 4, lucky: 0, map: 0)]),
        Letter(text: "A mole offers to guide me. He wants half my sandwich. It is a good sandwich.", options: [
            Option(name: "Share the sandwich", detail: "He knows a place: she brings back a map", gems: 0, lucky: 0, map: 1),
            Option(name: "Keep the sandwich", detail: "A fed scout digs better: 4 more gems", gems: 4, lucky: 0, map: 0)]),
        Letter(text: "Big blue thing asleep on a pile of sapphires. It snores in tune. I could be very quiet.", options: [
            Option(name: "Be very quiet", detail: "Even odds: 10 more gems, or none", gems: 0, lucky: 10, map: 0),
            Option(name: "Be somewhere else", detail: "3 more gems, and no blue thing", gems: 3, lucky: 0, map: 0)]),
        Letter(text: "Someone left pages here, neat handwriting, and an arrow drawn on the last one. It isn't one of ours. Is it?", options: [
            Option(name: "Follow the arrow", detail: "She brings back a map", gems: 0, lucky: 0, map: 1),
            Option(name: "Stay on the trail", detail: "4 more gems", gems: 4, lucky: 0, map: 0)]),
    ]
}

extension GameEngine {
    /// The letter of the expedition under way, from halfway on.
    public var letter: Letter? {
        guard let x = currentExpedition, x != .map, state.expeditionRemaining <= x.length / 2,
              x != .short || WorldHash.unit(state.expeditionSerial, 4, 75, seed: state.seed) < Letter.shortTripOdds else { return nil }
        return Letter.all[state.expeditionSerial % Letter.all.count]
    }

    /// Waiting for an answer: only while she is still away.
    public var letterToAnswer: Letter? { isExpeditionAway && state.late.answer == 0 ? letter : nil }

    @discardableResult
    public func answerLetter(_ option: Int) -> Bool {
        guard letterToAnswer != nil, (0..<2).contains(option) else { return false }
        state.late.answer = option + 1
        return true
    }

    private var answered: Letter.Option? { state.late.answer > 0 ? letter?.options[state.late.answer - 1] : nil }

    /// Rare gems the answer adds.
    var letterGems: Int {
        guard let o = answered else { return 0 }
        return o.gems + (o.lucky > 0 && WorldHash.unit(state.expeditionSerial, 1, 75, seed: state.seed) < 0.5 ? o.lucky : 0)
    }

    /// The map she comes back with.
    var letterMap: Place? {
        guard let o = answered, o.map > 0, WorldHash.unit(state.expeditionSerial, 2, 75, seed: state.seed) < o.map else { return nil }
        return Place.allCases[Int(WorldHash.unit(state.expeditionSerial, 3, 75, seed: state.seed) * Double(Place.allCases.count))]
    }

    public var canFollowMap: Bool { canStartExpedition && !state.late.maps.isEmpty }

    /// Sends Maggra where the oldest map leads.
    @discardableResult
    public func followMap() -> Bool {
        guard canFollowMap else { return false }
        state.late.followed = state.late.maps.removeFirst()
        return startExpedition(.map)
    }

    /// What was at the end of the map.
    func explore(_ p: Place) {
        switch p {
        case .fossilBed: if let f = missingFind(in: FindSet.of(biome)) { add(f) } else { collect(rareLoot(count: Place.gems, serial: state.expeditionSerial, salt: 76)) }
        case .crystalLake: collect(rareLoot(count: Place.gems, serial: state.expeditionSerial, salt: 76))
        case .buriedTavern: if state.oath != .dryTavern { state.aleRemaining += Place.ale } else { collect(rareLoot(count: Place.gems, serial: state.expeditionSerial, salt: 76)) }
        case .shardField:
            state.shards += Place.shards
            state.lifetimeShards += Place.shards
        }
        emit(.placeExplored(p))
    }
}
