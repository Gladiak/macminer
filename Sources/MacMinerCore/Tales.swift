import Foundation

/// The stories told by the fire, one for each of the crew, in four parts. The next part is ready two days after the
/// last one was heard, and waits for as long as it takes. Spoilers: workbook §5h.
public enum Tale: String, Codable, CodingKeyRepresentable, CaseIterable, Sendable, Identifiable {
    case sorry, hum, door, before, plan

    /// Days between two parts.
    public static let rest = 2
    public static let parts = 4

    public var id: String { rawValue }

    /// By dwarf id; `Den.scout` is Maggra.
    public var teller: Int {
        switch self {
        case .plan: 0
        case .sorry: 1
        case .hum: 2
        case .before: 3
        case .door: Den.scout
        }
    }

    public var title: String {
        switch self {
        case .sorry: "Why I Say Sorry"
        case .hum: "The One That Hums"
        case .door: "The Door"
        case .before: "Who Was Here Before"
        case .plan: "The Plan"
        }
    }

    public func heading(_ part: Int) -> String { script[part].0 }
    /// Four short lines: one click each in the den.
    public func lines(_ part: Int, bird: String) -> [String] { script[part].1.map { $0.replacingOccurrences(of: "{bird}", with: bird) } }

    private var script: [(String, [String])] {
        switch self {
        case .sorry: [
            ("The First Troll", ["My first troll was asleep. I was nineteen and had a new hammer.",
                                 "I hit it. It opened one eye and asked me what I was doing.",
                                 "Nobody had ever asked me that. I said: I don't know. Sorry.",
                                 "It said: take your time. Then it went back to sleep."]),
            ("Room for Two", ["I went back the next day. It had moved over, to make room.",
                              "We sat. Trolls don't talk much. They wait until you have finished thinking.",
                              "I had never finished thinking before. It takes about four hours.",
                              "When I got up it said: same time tomorrow? So I had somewhere to be."]),
            ("The Paper", ["Then the Guild sent the paper. Shaft goes through. Remove obstacle.",
                           "I read it out loud. It listened to all of it, even the stamps.",
                           "It asked if it was a good shaft. I thought so. It said: mind the left knuckle, then.",
                           "And it walked into the rock, the way you walk into another room."]),
            ("Every Hundred Meters", ["So now, every hundred meters, somebody big stands in the way.",
                                      "I say sorry first, in case it's the one. They never answer.",
                                      "But the other day one of them put its left hand behind its back before I swung.",
                                      "I hit it very gently. It took all afternoon. Brunilda asked no questions."]),
        ]
        case .hum: [
            ("A Blue One", ["You want to know about the blue one. Everybody does. Nobody asks.",
                            "I found it when I was small. It was humming. Off key.",
                            "I told it the right note. It tried. We have been working on it since.",
                            "That's all for today. It's shy."]),
            ("The Gloves", ["Somebody came once, with gloves, and offered me a house for it.",
                            "I asked the stone. It went quiet. It had never gone quiet before.",
                            "The gloves said: it's only a sapphire. They hadn't even listened to it.",
                            "So I live in a bunk. It's a very good bunk."]),
            ("The Other Half", ["Then one day, a long way down, it changed tune. It wasn't practicing any more.",
                                "It was answering. Something further down was humming the other half.",
                                "I haven't told Brunilda. It would end up in the plan.",
                                "I keep the stone in my left pocket now. That's the side it leans to."]),
            ("The Right Note", ["Last night it got the note. The right one. First time in thirty years.",
                                "I woke everybody up. They said: very nice, Ilsa. Bofrik cried. He says smoke.",
                                "And from down there somebody clapped. Twice. Politely.",
                                "I have hung it by the fire. Nobody should practice alone."]),
        ]
        case .door: [
            ("The Left Fork", ["I always take the left fork. You can't get lost if you always make the same mistake.",
                               "Three days down the rock stopped. And there was a door.",
                               "A house door. Green. With a mat.",
                               "I wiped my boots. You would have too."]),
            ("The Handle", ["The handle was warm. Somebody had just gone in. Or was just coming out.",
                            "I stood there a while. You can be brave about cliffs and stupid about doors.",
                            "I knocked. Somebody inside said: just a minute.",
                            "It was my voice."]),
            ("Just a Minute", ["I sat on the mat and waited. I'm good at that. I ate the second sandwich.",
                               "You could hear a kettle in there, and four dwarves arguing about soup.",
                               "And somebody reading a map aloud. Badly, the way I do.",
                               "A minute can be very long. I left before it was over."]),
            ("The Key", ["I've looked for it since. Always the left fork. Never the door.",
                         "But there's a key in my pack. It wasn't there before. I don't own a lock.",
                         "I think I've worked it out. I wasn't supposed to go in. I was supposed to go home.",
                         "So I come home. Hang it there, by the bunk. It's still warm, feel it."]),
        ]
        case .before: [
            ("The Spoon", ["My first shaft, my first day, I dug up a spoon. With my initials on it.",
                           "I showed it to the old one of that crew. He said: put it back, lad.",
                           "So I put it back. Fifty years ago, that was.",
                           "Found it again this spring. Cleaner."]),
            ("The Kettle Song", ["You know the one about the kettle. Everybody thinks somebody else taught it to them.",
                                 "I asked my father. He said he had it from me.",
                                 "I was four. I didn't know any songs. I barely knew him.",
                                 "Good song, though. It's for when it rains. It never rains down here."]),
            ("The Sixth Bowl", ["We are four, and Maggra makes five. So why do I always put out six bowls?",
                                "I count them going out: five. I count them coming back: six, and one is washed.",
                                "The clean one smells of pencil.",
                                "I don't put it away any more. It's only manners."]),
            ("The Cage", ["There was a birdcage in the rubble. Door open. Good wire, well kept.",
                          "{bird} went in, had a look around, moved the swing a little, and came out.",
                          "Like you do when you visit the house you were born in.",
                          "I put it under the table. Door open. You never know who's coming."]),
        ]
        case .plan: [
            ("Page One", ["Everybody asks about the plan. Fine. I'll tell you page one.",
                          "Page one says: go down. My mother wrote it. She had very firm handwriting.",
                          "I asked her for page two. She said: you'll see when you get there.",
                          "I have been getting there for eleven years."]),
            ("Page Two", ["I did find page two. Behind a stove, in a shaft I had never seen before.",
                          "It says: still down. Then a stain. Then: bring the good socks.",
                          "I had the good socks on. I always do. I sat down for a bit.",
                          "Don't tell the others. They think I make it up as I go."]),
            ("As Planned", ["You'll want to know what the bottom is for. So did I.",
                            "You break through, there's a light, and it's morning, and you're standing on grass.",
                            "And everybody looks at me. So I say: right. As planned.",
                            "What would you have said?"]),
            ("The Last Page", ["I've written the last page myself. Somebody had to.",
                               "It says: sit down. Count the crew. Put the kettle on. They did well.",
                               "Whoever finds it will think it's an order. It's only what I'd do.",
                               "It's up on the bunk, with the rest. You may look. Page one is still the best."]),
        ]
        }
    }
}

extension GameEngine {
    /// Parts heard of a story.
    public func heard(_ t: Tale) -> Int { min(Tale.parts, state.late.tales[t, default: 0]) }
    /// Every part heard, in the order of the stories.
    public var talesHeard: [(tale: Tale, part: Int)] { Tale.allCases.flatMap { t in (0..<heard(t)).map { (t, $0) } } }

    private func isAround(_ who: Int) -> Bool {
        who == Den.scout ? isExpeditionOpen : Dwarf.members(squadLevel: level(.squad)).contains { $0.id == who }
    }

    /// The part somebody is ready to tell: a story once begun goes on to its end.
    public var taleWaiting: (tale: Tale, part: Int)? {
        guard areStoriesOpen, abs(today - state.late.taleDay) >= Tale.rest else { return nil }
        let open = Tale.allCases.filter { heard($0) < Tale.parts && isAround($0.teller) }
        guard let t = open.first(where: { heard($0) > 0 }) ?? open.first else { return nil }
        return (t, heard(t))
    }

    /// The part was heard to the end.
    public func hear(_ t: Tale) {
        guard let next = taleWaiting, next.tale == t else { return }
        state.late.tales[t] = next.part + 1
        state.late.taleDay = today
        note(.tale, t.heading(next.part))
    }
}
