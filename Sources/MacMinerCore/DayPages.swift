import Foundation

/// A day of the mine on one sheet: a drawing and a few words. Written in the evening from the journal, which forgets;
/// the sheets stay. Only facts are saved, the words are found when it is read.
public struct DayPage: Codable, Sendable, Hashable, Identifiable {
    public struct Note: Codable, Sendable, Hashable {
        public let kind: JournalKind
        public let what: String?
        public let count: Int
        public init(kind: JournalKind, what: String? = nil, count: Int = 1) { (self.kind, self.what, self.count) = (kind, what, count) }
        enum CodingKeys: String, CodingKey { case kind = "k", what = "w", count = "n" }
    }

    /// Days since 1970, local.
    public let day: Int
    /// The deepest point written down that day, and the work shifts done together.
    public let depth: Int, shifts: Int
    /// What weighed most, at most two.
    public let notes: [Note]
    enum CodingKeys: String, CodingKey { case day = "d", depth = "m", shifts = "s", notes = "n" }

    public var id: Int { day }
    /// Noon in Greenwich: format it with that time zone.
    public var date: Date { Date(timeIntervalSince1970: Double(day) * 86400 + 43200) }

    /// Written from six in the evening; nothing stays forever but a thousand days are a lot of drawings.
    static let hour = 18, limit = 1000

    public init(day: Int, depth: Int, shifts: Int, notes: [Note]) { (self.day, self.depth, self.shifts, self.notes) = (day, depth, shifts, notes) }

    init?(day: Int, from entries: [JournalEntry]) {
        guard !entries.isEmpty else { return nil }
        self.day = day
        depth = entries.map(\.depth).max() ?? 0
        shifts = entries.filter { $0.kind == .shift }.reduce(0) { $0 + $1.count }
        var picked: [Note] = []
        for e in entries.filter({ $0.kind != .shift }).sorted(by: { ($0.kind.weight, $0.at) > ($1.kind.weight, $1.at) }) where picked.count < 2 {
            if !picked.contains(where: { $0.kind == e.kind }) { picked.append(Note(kind: e.kind, what: e.what, count: e.count)) }
        }
        // Maggra first: whoever stood in the way always lost more than a sock.
        if picked.count == 2, picked[1].kind == .expedition { picked.reverse() }
        notes = picked
    }

    /// What the drawing is about.
    public var subject: Note { notes.first { $0.kind != .expedition && $0.kind != .away } ?? notes.first ?? Note(kind: .shift, what: nil, count: shifts) }

    private static let numbers = ["No", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]
    private static func number(_ n: Int) -> String { n < numbers.count ? numbers[n] : "\(n)" }

    /// Two or three short sentences.
    public func lines(bird: String) -> [String] {
        func pick(_ l: [String], _ k: Int) -> String { l[(day + k) % l.count] }
        var out: [String] = []
        if shifts > 0 {
            let n = Self.number(shifts)
            out.append(shifts == 1 ? pick(["One shift, side by side.", "One shift. They worked, we worked."], 0)
                : pick(["\(n) shifts. We are getting good at this.", "\(n) shifts. The lantern wants more oil."], 0))
        }
        for (i, n) in notes.enumerated() {
            if i == 1, notes[0].kind == .expedition, n.kind == .guardian || n.kind == .ancient {
                out[out.count - 1] = "Maggra lost a sock."
                out.append("The \(n.what ?? "troll") lost more.")
            } else {
                out.append(pick(Self.words(n, bird: bird), i))
            }
        }
        if out.count < 2 {
            out.append(day % 7 == 1 ? "Friday. Durgo hung up the hammer."
                : pick(["The kettle held.", "Nobody counted the spoons.", "Soup. It was fine.", "Bofrik disagreed. With all of it.", "The fire stayed in."], 1))
        }
        return out
    }

    private static func words(_ n: Note, bird: String) -> [String] {
        let w = n.what ?? "", c = number(n.count), many = n.count > 1
        return switch n.kind {
        case .biome: ["\(w). New rock, same shovels.", "Down to the \(w). Boots wiped."]
        case .guardian: many ? ["\(c) guardians. Durgo ran out of sorries.", "\(c) guardians. They queue now."] : ["The \(w) was in the way. Briefly.", "Durgo apologized to a \(w)."]
        case .ancient: ["The \(w). Three goes. Gravel."]
        case .relic: ["Found the \(w). Nobody may sit on it.", "The \(w). It hums."]
        case .tunnel: w == Tunnel.mainShaft.name ? ["Two tunnels. We took neither."] : ["Took the \(w). No regrets yet."]
        case .road: ["New trick: \(w). A wall is missing."]
        case .gift: ["A gift: \(w). Smells of guardian."]
        case .rebirth: ["Shaft number \(n.count). The grass was wet.", "A new shaft. Clean boots, for once."]
        case .oath: ["Oath kept: \(w). No biscuits."]
        case .hire: ["\(w) joined. Took the good mug."]
        case .dwarf: ["\(w) turned up, with an appetite."]
        case .firstGem: ["Our first \(w). Nobody cried. Smoke."]
        case .diamond: many ? ["\(c) diamonds. We ran out of names."] : ["A diamond. We called it Margaret."]
        case .shift: ["A shift, side by side."]
        case .expedition: many ? ["Maggra came and went. \(c) times."] : ["Maggra lost a sock.", "Maggra is back, minus a sandwich."]
        case .away: ["Quiet hours. We sang anyway.", "Nobody upstairs. We left the lamp on."]
        case .pip: ["\(bird) sang. On purpose, this time."]
        case .mole: ["Bought \(w) from a suitcase."]
        case .grotto: ["Mushrooms. A thumb still glows."]
        case .stranger: ["A lamp, far off. It waved back."]
        case .page: many ? ["\(c) pages in the rock. Neat writing."] : ["A page in the rock. Neat writing."]
        case .find: ["Dug up: \(w).", "\(w). It has a label now."]
        case .combo: ["\(w)! We are calling it a plan."]
        case .trade: ["We have a \(w) now. There was ale."]
        case .rank: ["We are “\(w)” now. In writing."]
        case .trial: ["An hour in the \(w). Knees complained."]
        case .mine: w == Mine.old.name ? ["Back to the old mine. It smells of us."] : ["New mountain: \(w). Other socks."]
        case .map: ["A map. Of somewhere. Good drawing."]
        case .tale: ["A story by the fire. The soup got cold.", "A story by the fire. Nobody moved."]
        }
    }
}

extension GameEngine {
    static func day(of date: Date) -> Int { Int(((date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: date))) / 86400).rounded(.down)) }

    /// Writes the sheets that are due: the days gone by, and today's from the evening on. Until midnight today's keeps
    /// up with the day; so does yesterday's, if something came after it.
    public func writeDays() {
        let evening = Calendar.current.component(.hour, from: now()) >= DayPage.hour
        for (day, entries) in Dictionary(grouping: state.journal, by: { Self.day(of: $0.date) }).sorted(by: { $0.key < $1.key }) {
            guard day < today || day == today && evening, let page = DayPage(day: day, from: entries) else { continue }
            if let i = state.late.days.firstIndex(where: { $0.day == day }) {
                if day >= today - 1, state.late.days[i] != page { state.late.days[i] = page }
            } else if day > (state.late.days.last?.day ?? 0) {
                state.late.days.append(page)
            }
        }
        if state.late.days.count > DayPage.limit { state.late.days.removeFirst(state.late.days.count - DayPage.limit) }
    }

    /// The latest sheet, if it wasn't looked at.
    public var newDayPage: DayPage? { state.late.days.last.flatMap { $0.day > state.late.daySeen ? $0 : nil } }
    public func seeDayPage() { if let d = state.late.days.last?.day { state.late.daySeen = max(state.late.daySeen, d) } }
}
