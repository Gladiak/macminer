import Foundation

/// The Museum: things that turn up in the rock, four for each part of the mine. A complete collection changes a rule.
/// Design: workbook §5f.
public enum FindSet: Int, CaseIterable, Sendable, Identifiable {
    case topsoil, bedrock, crystals, magma, core, frozen, sunken

    /// Odds that a stretch of the mine hides something, and spare copies the curator wants for a missing one.
    static let odds = 0.4
    public static let swap = 3
    /// Seconds the magma collection takes off the fuse.
    static let fuse = 5.0

    public var id: Int { rawValue }
    public var finds: [Find] { Array(Find.allCases[rawValue * 4..<rawValue * 4 + 4]) }

    public var name: String {
        switch self {
        case .topsoil: "Things in the Mud"
        case .bedrock: "Old Bones"
        case .crystals: "What the Crystals Kept"
        case .magma: "Fireproof"
        case .core: "Not From Here"
        case .frozen: "Under the Ice"
        case .sunken: "Washed Ashore"
        }
    }

    public var place: String {
        switch self {
        case .topsoil: "Topsoil"
        case .bedrock: "Bedrock"
        case .crystals: "Crystal Caverns"
        case .magma: "Magma Seams"
        case .core: "Ancient Core"
        case .frozen: "Frostpeak"
        case .sunken: "Sunken Mine"
        }
    }

    public var rule: String {
        switch self {
        case .topsoil: "Every contract also pays a rare gem"
        case .bedrock: "The shaft forks in three, not two"
        case .crystals: "The Forge asks for a third fewer finds"
        case .magma: "Explosions come \(Int(Self.fuse)) seconds sooner"
        case .core: "Crew orders lose their drawback"
        case .frozen: "The crew swings 25% faster on ale"
        case .sunken: "+50% digging while the app is closed"
        }
    }

    static func of(_ b: Biome) -> FindSet {
        switch b.mine {
        case .old: FindSet(rawValue: min(b.style, 4))!
        case .frozen: .frozen
        case .sunken: .sunken
        }
    }
}

public enum Find: String, CaseIterable, Codable, Sendable, Identifiable, CodingKeyRepresentable {
    case lostBoot, snailShell, clayPipe, rustyKey
    case ammonite, trilobite, dragonTooth, fernPrint
    case amberFly, singingShard, glassEye, frozenDrop
    case fireBeetle, charredCoin, lavaPearl, ironRose
    case oldCompass, bronzeGear, stoneMask, brokenClock
    case mammothHair, iceFlower, frostBell, sleepingFish
    case shipNail, coralComb, messageBottle, brassHelmet

    public var id: String { rawValue }
    public var set: FindSet { FindSet(rawValue: Self.allCases.firstIndex(of: self)! / 4)! }

    public var name: String {
        switch self {
        case .lostBoot: "Lost Boot"
        case .snailShell: "Snail Shell"
        case .clayPipe: "Clay Pipe"
        case .rustyKey: "Rusty Key"
        case .ammonite: "Ammonite"
        case .trilobite: "Trilobite"
        case .dragonTooth: "Dragon Tooth"
        case .fernPrint: "Fern Print"
        case .amberFly: "Fly in Amber"
        case .singingShard: "Singing Shard"
        case .glassEye: "Glass Eye"
        case .frozenDrop: "Petrified Drop"
        case .fireBeetle: "Fire Beetle"
        case .charredCoin: "Charred Coin"
        case .lavaPearl: "Lava Pearl"
        case .ironRose: "Iron Rose"
        case .oldCompass: "Compass Without North"
        case .bronzeGear: "Bronze Gear"
        case .stoneMask: "Stone Mask"
        case .brokenClock: "Clock Running Backwards"
        case .mammothHair: "Mammoth Hair"
        case .iceFlower: "Ice Flower"
        case .frostBell: "Frost Bell"
        case .sleepingFish: "Sleeping Fish"
        case .shipNail: "Ship's Nail"
        case .coralComb: "Coral Comb"
        case .messageBottle: "Message in a Bottle"
        case .brassHelmet: "Diver's Helmet"
        }
    }

    /// The label in the glass case, by Bofrik.
    public var label: String {
        switch self {
        case .lostBoot: "Left foot. We are still looking for the right one, and for the foot."
        case .snailShell: "Its owner moved out. Took nothing with it."
        case .clayPipe: "Still warm. Nobody has admitted anything."
        case .rustyKey: "Opens nothing we have tried. We have tried the pantry."
        case .ammonite: "A snail with ambitions."
        case .trilobite: "Three hundred million years old and better kept than I am."
        case .dragonTooth: "Ilsa says goat. The label stays."
        case .fernPrint: "It leaned on a rock for a moment. Look at it now."
        case .amberFly: "Late for something, by the look of it."
        case .singingShard: "Knows one song. It is the one about the kettle."
        case .glassEye: "It follows you. We turned it to the wall. It follows the wall."
        case .frozenDrop: "Took ten thousand years to fall. We caught it a little early."
        case .fireBeetle: "Do not feed. Do not let it feed itself."
        case .charredCoin: "Heads on both sides. That explains a few old arguments."
        case .lavaPearl: "Ask the oyster. Carefully."
        case .ironRose: "Nobody made it. Durgo has watered it, just in case."
        case .oldCompass: "It points at you. Every time, whoever holds it."
        case .bronzeGear: "It fits our winch perfectly. Our winch has all its gears."
        case .stoneMask: "Four faces on one side. I count the crew more often now."
        case .brokenClock: "Runs the wrong way. It will be right again by yesterday."
        case .mammothHair: "Clogged the drain for an ice age."
        case .iceFlower: "Blooms below zero. Sulks near the stove."
        case .frostBell: "Rings before it snows. Underground. We don't ask."
        case .sleepingFish: "It is not dead, says Brunilda, it is on break."
        case .shipNail: "From a ship, four hundred meters below the grass."
        case .coralComb: "Beards were taken seriously down there."
        case .messageBottle: "It says: thank you for the boot."
        case .brassHelmet: "Dry inside. Tidy, too. Someone had left the lamp on."
        }
    }
}

extension GameEngine {
    public func copies(_ f: Find) -> Int { state.late.finds[f, default: 0] }
    /// The collection is complete and its rule is in force.
    public func has(_ s: FindSet) -> Bool { s.finds.allSatisfy { copies($0) > 0 } }
    public var findsOwned: Int { state.late.finds.values.filter { $0 > 0 }.count }
    public var spareFinds: Int { state.late.finds.values.reduce(0) { $0 + max(0, $1 - 1) } }

    /// Sets the player can already find something for.
    public var openSets: [FindSet] { areMinesOpen ? FindSet.allCases : FindSet.allCases.filter { $0 != .frozen && $0 != .sunken } }

    public func canSwap(for f: Find) -> Bool { copies(f) == 0 && spareFinds >= FindSet.swap && openSets.contains(f.set) }

    /// Three spare copies for one that is missing: the most common ones go first.
    @discardableResult
    public func swapFinds(for f: Find) -> Bool {
        guard canSwap(for: f) else { return false }
        for _ in 0..<FindSet.swap {
            let most = Find.allCases.max { copies($0) < copies($1) }!
            state.late.finds[most, default: 0] -= 1
        }
        add(f)
        return true
    }

    func add(_ f: Find) {
        let complete = has(f.set)
        state.late.finds[f, default: 0] += 1
        emit(.findAdded(f, completed: !complete && has(f.set)))
    }

    /// Each stretch of the mine hides one thing at most, at a depth and with odds decided by the seed for this run.
    func unearth(from old: Int, to new: Int) {
        guard state.late.trial == nil else { return }
        var b = Biome.at(depth: old + 1, mine: state.late.mine)
        while b.startDepth <= new {
            guard let end = b.endDepth else { return }
            let span = Double(end - b.startDepth)
            let at = b.startDepth + 1 + Int(WorldHash.unit(b.startDepth, state.rebirths, 72, seed: state.seed) * (span - 1))
            if at > old, at <= new, WorldHash.unit(b.startDepth, state.rebirths, 73, seed: state.seed) < FindSet.odds * (has(.treasureMap) ? 2 : 1) {
                add(FindSet.of(b).finds[Int(WorldHash.unit(b.startDepth, state.rebirths, 74, seed: state.seed) * 4)])
            }
            b = Biome.at(depth: end, mine: state.late.mine)
        }
    }

    /// Something missing: from the set given, or from any other already open.
    func missingFind(in s: FindSet) -> Find? {
        s.finds.first { copies($0) == 0 } ?? openSets.flatMap(\.finds).first { copies($0) == 0 }
    }
}
