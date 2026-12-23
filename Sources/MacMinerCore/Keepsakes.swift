import Foundation

/// What stays in the den after things have happened. Nothing to buy and nothing to save: each one follows from the game.
public enum Keepsake: String, CaseIterable, Sendable {
    case rug, tally, trophy, frost, tide, seal
    /// Left by the stories, when they are told to the end.
    case hand, stone, key, cage, plan

    var tale: Tale? {
        switch self {
        case .hand: .sorry
        case .stone: .hum
        case .key: .door
        case .cage: .before
        case .plan: .plan
        default: nil
        }
    }
}

extension GameEngine {
    /// The biggest guardian felled so far, for the trophy.
    public var trophy: Guardian? { Guardian.at(max(0, state.deepestEver - 1) / Guardian.spacing * Guardian.spacing) }

    public var keepsakes: [Keepsake] { Keepsake.allCases.filter(isKept) }

    private func isKept(_ k: Keepsake) -> Bool {
        switch k {
        case .rug, .tally: state.rebirths > 0
        case .trophy: trophy != nil
        case .frost: hasSeen(.frozen)
        case .tide: hasSeen(.sunken)
        case .seal: state.seals.values.contains { $0 > 0 }
        default: k.tale.map { heard($0) == Tale.parts } ?? false
        }
    }
    private func hasSeen(_ m: Mine) -> Bool { mine == m || state.late.mineBest[m, default: 0] > 0 }

    /// Its name and what the crew has to say about it.
    public func label(_ k: Keepsake) -> (name: String, words: String) {
        let n = state.rebirths
        return switch k {
        case .rug: ("The rug", "A rug, from the first new shaft. Durgo wipes his boots before stepping off it.")
        case .tally: ("Marks on the post", n == 1 ? "One mark, for one shaft finished. Neat. Left-handed." : "\(n) marks, one for each shaft finished. Neat. All left-handed.")
        case .trophy:
            switch trophy {
            case .golem: ("A golem's splinter", "A splinter of a golem. It still catches the light, out of habit.")
            case .wyrm: ("A wyrm's horn", "The horn of a wyrm. Hats have been hung on it. They caught fire.")
            case .warden: ("A warden's plate", "A plate of a warden. Somebody polishes it at night. We take turns not asking.")
            default: ("A troll's tooth", "A troll's tooth. Durgo asked for it nicely.")
            }
        case .frost: (Mine.frozen.name, "\(Mine.frozen.name), painted from memory. The frame is cold on one side.")
        case .tide: (Mine.sunken.name, "\(Mine.sunken.name). It hangs straight only at high tide.")
        case .seal: ("A Guild seal", "The Guild's seal, for an oath kept. Bofrik framed it. Twice.")
        case .hand: ("A stone hand", "A small stone hand, the left one. It was on Durgo's pillow one morning.")
        case .stone: ("The blue stone", "Ilsa's sapphire. If you keep quiet, it hums. On key.")
        case .key: ("Maggra's key", "It opens nothing in here. It is always a little warm.")
        case .cage: ("A birdcage", "Bofrik's cage, door open. The swing moves now and then.")
        case .plan: ("The plan", "Page one: go down. Page two: still down. The last page is good.")
        }
    }
}

/// Days the crew keeps. They give nothing, and come back every year.
public enum Feast: String, CaseIterable, Sendable {
    /// Somebody drags a tree in; the miners' day; pumpkins; the day this mine was opened.
    case winter, miners, pumpkins, birthday

    static func on(_ date: Date, opened: Date, calendar: Calendar = .current) -> [Feast] {
        let d = calendar.dateComponents([.year, .month, .day], from: date), o = calendar.dateComponents([.year, .month, .day], from: opened)
        let k = d.month! * 100 + d.day!
        var out: [Feast] = []
        if k >= 1208 || k <= 106 { out.append(.winter) }
        if k == 1204 { out.append(.miners) }
        if (1025...1101).contains(k) { out.append(.pumpkins) }
        if d.year! > o.year!, d.month == o.month, d.day == o.day { out.append(.birthday) }
        return out
    }

    public var name: String {
        switch self {
        case .winter: "The tree"
        case .miners: "A candle"
        case .pumpkins: "A pumpkin"
        case .birthday: "A cake"
        }
    }

    public var words: String {
        switch self {
        case .winter: "It was straight when we bought it. The gems are yours, we only borrowed them."
        case .miners: "The fourth of December, the miners' day. One candle, for everybody who digs."
        case .pumpkins: "Durgo carved it. It is supposed to be a troll, smiling. He misses one."
        case .birthday: "The mine was opened on this day. There is cake. There was more cake."
        }
    }

    /// Something to say about it, by dwarf id.
    func line(_ who: Int) -> String {
        switch self {
        case .winter: ["The tree is crooked. It's planned.", "I carried the tree. It thanked me. I think.", "Mind the ruby on the left branch. It's new.",
                       "In my day we decorated a rock.", "I found that tree on a left fork."][who]
        case .miners: "To everybody down here. And up there."
        case .pumpkins: ["The pumpkin is not on the payroll.", "I carved it. It's smiling. On purpose.", "Orange. Not my color.", "In my day we were scared for free.", "I've met worse. With fewer candles."][who]
        case .birthday: "Happy birthday, mine. Same hole, older dwarves."
        }
    }
}

extension GameEngine {
    public var feasts: [Feast] { Feast.on(now(), opened: state.createdAt) }
}
