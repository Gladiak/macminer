import Foundation

/// What can end up in the crew's journal.
public enum JournalKind: String, Codable, Sendable, CaseIterable {
    case biome, guardian, relic, tunnel, road, gift, rebirth, oath, hire, dwarf, firstGem, diamond, shift, expedition, away, pip, mole, grotto, stranger, page
    case ancient, find, combo, trade, rank, trial, mine, map, tale

    /// The day keeps the entries that weigh most.
    var weight: Int {
        switch self {
        case .rebirth, .oath, .relic, .rank: 10
        case .ancient, .trade, .trial, .mine, .combo: 9
        case .find, .map: 6
        case .biome, .firstGem, .hire, .dwarf: 8
        case .stranger, .pip, .tunnel: 7
        case .guardian, .page, .road, .gift: 6
        case .mole, .grotto, .diamond, .tale: 5
        case .shift, .expedition: 4
        case .away: 3
        }
    }

    /// Things that happen more than once in a day share one entry with a counter.
    var addsUp: Bool { [.shift, .expedition, .diamond, .away, .guardian, .page].contains(self) }
}

/// One line of the journal: only the facts are saved, the words are found when it is read.
public struct JournalEntry: Codable, Sendable, Equatable, Identifiable {
    /// Seconds since 1970.
    public var at: Int
    public let kind: JournalKind
    public var depth: Int
    /// What it is about: a guardian, a gem, a tunnel…
    public var what: String?
    public var count: Int

    public init(at: Int, kind: JournalKind, depth: Int, what: String? = nil, count: Int = 1) {
        (self.at, self.kind, self.depth, self.what, self.count) = (at, kind, depth, what, count)
    }

    public var id: String { "\(at)-\(kind.rawValue)-\(what ?? "")" }
    public var date: Date { Date(timeIntervalSince1970: Double(at)) }

    /// Who writes it, by dwarf id.
    public var author: Int {
        switch kind {
        case .biome, .rebirth, .tunnel, .oath, .dwarf, .rank, .mine: 0
        case .guardian, .road, .gift, .grotto, .shift, .ancient, .combo: 1
        case .firstGem, .diamond, .relic, .mole, .expedition, .map: 2
        case .away, .hire, .pip, .stranger, .page, .find, .trade, .trial, .tale: 3
        }
    }

    public func text(bird: String) -> String {
        let w = what ?? "", many = count > 1
        let lines: [String]
        switch kind {
        case .biome:
            lines = ["\(w) at \(depth) m. New rock, same shovels.",
                     "We are in the \(w) now. Everyone wiped their boots. No idea why.",
                     "\(depth) m: \(w). I told the crew it was all planned."]
        case .guardian:
            lines = many ? ["\(count) guardians down today, the last a \(w) at \(depth) m. My arms are longer than this morning."]
                : ["The \(w) at \(depth) m fell. I said sorry first. It is only polite.",
                   "Hit the \(w) until it stopped being in the way.",
                   "The \(w) singed my beard. The \(w) no longer has that option."]
        case .relic:
            lines = ["It was holding the \(w). I polished it. It hummed at me.",
                     "Found the \(w) in the rubble. Nobody is allowed to sit on it."]
        case .tunnel:
            lines = w == Tunnel.mainShaft.name ? ["Two tunnels, and we took neither. Straight down never lied to me."]
                : ["We took the \(w). The other tunnel looked at us sadly.", "The \(w) it is. Whoever is upstairs has taste."]
        case .road:
            lines = ["New trick: \(w). I practiced on a wall. There is no wall now.", "They let me choose. \(w). Nobody let me choose. Still, \(w)."]
        case .gift:
            lines = ["It left us a gift: \(w). I wrote a thank-you note. Nobody to give it to.", "\(w), from under a guardian. Smells of guardian."]
        case .rebirth:
            lines = ["Shaft number \(count). Clean boots, morning light. I keep reaching for things that aren't there yet.",
                     "New shaft, number \(count). The grass is wet. I could swear I know this stake."]
        case .oath:
            lines = ["Oath kept: \(w). The Guild sent a seal and no biscuits."]
        case .hire:
            lines = ["\(w) joined us. Knew where the mugs were without asking.", "\(w) signed on. In my day we were fewer, and louder."]
        case .dwarf:
            lines = ["\(w) turned up with a pick and an appetite."]
        case .firstGem:
            lines = ["Our first \(w)! I didn't cry. The lamp was smoking.", "First \(w). It looked at me first."]
        case .diamond:
            lines = many ? ["\(count) diamonds in a day. I have run out of names for them."]
                : ["A diamond. I am calling this one Margaret.", "Diamond at \(depth) m. Everybody went quiet, even Durgo."]
        case .shift:
            lines = many ? ["\(count) shifts with the one upstairs. We are getting good at this."]
                : ["A full shift with the one upstairs. They work, we work. Good arrangement.", "Shift done. I like it when we stop at the same time."]
        case .expedition:
            lines = many ? ["Maggra came back \(count) times. She counts her toes each time."] : ["Maggra is back. She won't say where the third sandwich went."]
        case .away:
            lines = ["Quiet hours. \(count) layers and nobody watching. We sang anyway.",
                     "They were away. We dug \(count) layers and left the lamp on."]
        case .pip:
            lines = ["\(bird) let someone scratch its head today. In my day you had to earn that.", "\(bird) sings differently when they look in. I notice these things."]
        case .mole:
            lines = ["Bought \(w) from the mole. The suitcase was warm.", "The mole had \(w). I paid. It bowed. We all bowed."]
        case .grotto:
            lines = ["A cave full of glowing mushrooms. I touched one. I am fine. My thumb glows."]
        case .stranger:
            lines = ["A lamp, far off, where nobody digs. We waved. It waved back. I didn't sleep much.",
                     "That light again. \(bird) sang to it, the way you sing to someone you know."]
        case .ancient:
            lines = ["The \(w) went down in three goes. It said something at the end. Ilsa thinks it was “finally”.",
                     "\(depth) m. The \(w) is gravel. I kept a piece. It is heavier in the evening."]
        case .find:
            lines = ["Something for the glass case: \(w). I wrote the label myself.", "Dug up a \(w). In my day you didn't find such things, you owned them."]
        case .combo:
            lines = ["Put two gifts in the same pocket by mistake. \(w)! I am calling it a plan.", "\(w). Nobody told us they did that together. Nobody ever tells us anything."]
        case .trade:
            lines = ["We have a \(w) now. There was a small ceremony. There was a large ale."]
        case .rank:
            lines = ["A letter from the Guild. We are “\(w)” now. I read it aloud, twice, slowly.", "\(w). My granny would have pretended not to be impressed."]
        case .trial:
            lines = ["An hour in the \(w). \(depth) m. My knees have filed a complaint.", "\(w), \(depth) m, one hour. The others say I told them it would be fun."]
        case .mine:
            lines = w == Mine.old.name ? ["Back to the \(w). It smells of us."] : ["New mountain: \(w). Same shovels. Different socks."]
        case .map:
            lines = ["Maggra came back with a map. It is a very good drawing of somewhere. Now to find out where."]
        case .tale:
            lines = ["A story by the fire: “\(w)”. The soup went cold. Nobody minded.", "“\(w)”, by the fire. I have heard it before. It was longer."]
        case .page:
            lines = many ? ["\(count) pages today, same careful hand. I read them twice."] : ["Found a page in the rock. Ninth Company. Neat writing. Mine used to look like that."]
        }
        return lines[at / 60 % lines.count]
    }
}

public enum Journal {
    static let perDay = 7, limit = 84

    /// Adds an entry: the ones that add up join today's, and a full day drops what weighs least.
    static func add(_ e: JournalEntry, to list: inout [JournalEntry], calendar: Calendar = .current) {
        let today = list.indices.filter { calendar.isDate(list[$0].date, inSameDayAs: e.date) }
        if e.kind.addsUp, let i = today.first(where: { list[$0].kind == e.kind }) {
            list[i].count += e.count
            list[i].depth = e.depth
            list[i].what = e.what
            return
        }
        list.append(e)
        if today.count >= perDay, let i = (today + [list.count - 1]).min(by: { list[$0].kind.weight < list[$1].kind.weight }) { list.remove(at: i) }
        if list.count > limit { list.removeFirst(list.count - limit) }
    }
}
