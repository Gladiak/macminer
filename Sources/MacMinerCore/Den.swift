import Foundation

/// The crew's den, behind the notch: who is on a break and what they say. Company only: nothing here gives or costs
/// anything. Design: workbook §5g.
public enum Den {
    /// Maggra, after the four dwarves.
    public static let scout = 4
    /// Seconds before others come in for a break.
    static let turn = 900.0

    public static func isNight(_ hour: Double) -> Bool { hour >= 23 || hour < 6 }
    public static func isLunch(_ hour: Double) -> Bool { hour >= 12.5 && hour < 13.5 }

    public static func name(_ who: Int) -> String {
        who == scout ? "Maggra" : String(Dwarf.crew[who].name.prefix { $0 != " " })
    }

    /// Said at any time.
    static let small: [[String]] = [
        ["I planned it all. Even this break.", "Five minutes. Then five more, to be safe.", "I can hear them slacking from here.",
         "The plan is down. It has always been down.", "Sit. The rock has waited longer than you.", "I counted the crew twice. We are one canary up.",
         "Good work up there. Whatever it is.", "If anyone asks, this is a meeting."],
        ["I said sorry to a rock today. Habit.", "The sausage is not for sharing. Fine. Half.", "Trolls are all right. They just don't listen.",
         "I broke the stool. This is the new stool.", "Do you also hit things for a living?", "Quiet in here. I don't trust it.",
         "I named the hammer. It didn't help.", "My back says hello. Loudly."],
        ["Second-best gem of the day. Don't tell it.", "I'm not hoarding. I'm keeping them company.", "Hold still. No, not you. The ruby.",
         "Everybody digs. I look.", "If it sparkles twice, it's mine.", "This one hums when nobody is lying.",
         "Sapphires are blue. You would be too.", "Bad light. They look better shy."],
        ["In my day breaks were shorter. And uphill.", "I have read this page before. Still good.", "Somebody dug here before us. Tidy people.",
         "The fire was bigger when I was small.", "Fifty years down here. Never once sunburnt.", "You remind me of someone. He also sat a lot.",
         "I'm not asleep. I'm checking my eyelids.", "Write it down, then lose the paper. Works."],
        ["Roads are tunnels with the roof off.", "I came back with everything I took. Nearly.", "Found a door down there. Closed it again.",
         "Socks. Nobody warns you about the socks.", "There is always a left fork.", "It's warm in here. I give it ten minutes."],
    ]

    static let asleep = ["Zzz… left a bit… zzz", "Zzz… sorry… zzz", "Zzz… mine… zzz", "Zzz… in my day… zzz", "Zzz… left fork… zzz"]
    static let afterShift = ["Shift's over. Stand up, stretch. You too.", "Done already? My arms have questions.", "Open the pack. Act surprised.",
                             "A fine shift. I slept through most of it.", "You worked. I walked. Fair."]
    static let lunch = ["Lunch. The plan can wait. It's a plan.", "Soup. It was going to be something else.", "Someone put salt in my soup. Actual salt.",
                        "We used to eat the lantern oil. Not often.", "I had lunch on a cliff once. Half of it."]

    /// What fits this moment, before the small talk.
    @MainActor static func now(_ who: Int, _ e: GameEngine) -> [String] {
        var out: [String] = []
        switch (who, e.mine) {
        case (0, .frozen): out.append("My beard froze. Best it ever looked.")
        case (2, .frozen): out.append("Cold down there. Suits the gems.")
        case (1, .sunken): out.append("Water. You can't hit water. I tried.")
        case (3, .sunken): out.append("The tide took a sock of mine. It can keep it.")
        default: break
        }
        if who == 1, e.guardianName(at: e.state.depth) != nil { out.append("There's a big one in the way. Poor thing.") }
        if who == 3, e.state.depth >= 1000 { out.append("A thousand meters. My mother warned me.") }
        if who == 1, e.isAleActive { out.append("One round. Doctor's orders. I'm the doctor.") }
        if who == 2, e.findsOwned == 0 { out.append("That shelf is very empty. I notice shelves.") }
        for f in e.feasts { out.append(f.line(who)) }
        if who == 0, e.hasChoice { out.append("There's a question upstairs. No hurry. Rocks.") }
        return out
    }
}

extension GameEngine {
    /// Who is in the den, in the order of the seats. Nobody during a work shift: the crew works while you do.
    public func resting(at seconds: Double, hour: Double) -> [Int] {
        guard !isOnShift else { return [] }
        let crew = Dwarf.members(squadLevel: level(.squad)).map(\.id)
        let home = isExpeditionOpen && !isExpeditionAway
        var out: [Int]
        if isPaused || isShiftOver || Den.isNight(hour) || Den.isLunch(hour) {
            out = crew
        } else {
            let turn = Int(seconds / Den.turn)
            out = Array(crew.sorted { WorldHash.unit(turn, $0, 71, seed: state.seed) < WorldHash.unit(turn, $1, 71, seed: state.seed) }.prefix(crew.count > 2 ? 2 : 1))
        }
        // Whoever has a story to tell doesn't miss the break.
        if let who = taleWaiting?.tale.teller, crew.contains(who), !out.contains(who) { out[out.count - 1] = who }
        // Back with a pack or between two trips she is always here.
        if home { out.append(Den.scout) }
        return out
    }

    /// The `n`th thing `who` says; every day starts from another one.
    public func denLine(_ who: Int, _ n: Int, hour: Double, day: Int = 0) -> String {
        if Den.isNight(hour) { return Den.asleep[who] }
        var first = Den.now(who, self)
        if isShiftOver { first.insert(Den.afterShift[who], at: 0) } else if Den.isLunch(hour) { first.insert(Den.lunch[who], at: 0) }
        if n < first.count { return first[n] }
        let all = Den.small[who]
        return all[(n - first.count + Int(WorldHash.unit(day, who, 72, seed: state.seed) * Double(all.count))) % all.count]
    }
}
