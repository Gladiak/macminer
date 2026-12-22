import Foundation

/// The mystery at the bottom: pages left by the Ninth Company, which went down before this crew and never came back.
/// A page is found when the deepest point ever reached passes its depth, so there is nothing to save but how many
/// were read. Story and spoilers: workbook §5d.
public struct LostPage: Sendable, Identifiable {
    /// 1…24.
    public let number: Int
    public let depth: Int
    public let title: String
    private let raw: String

    public var id: Int { number }

    /// The canary of the Ninth Company answers to the name the player gave to theirs.
    public func text(bird: String) -> String { raw.replacingOccurrences(of: "{bird}", with: bird) }

    public static func found(deepest: Int) -> Int { all.prefix { $0.depth <= deepest }.count }

    public static let all: [LostPage] = [
        (25, "The Order", "The Guild wants to know what is at the bottom. Nobody in the room asked why. We are the Ninth Company: four diggers, a canary, and me, the clerk. I was given a pencil and told to be brief."),
        (60, "The Bird", "The canary is supposed to warn us about bad air. So far it has warned us about breakfast, about the cat upstairs, and twice about me. It answers to {bird}. Nobody remembers naming it."),
        (90, "A Good Start", "The Boss says we are ahead of schedule. There is no schedule. I looked."),
        (130, "The Troll", "Something was asleep in the shaft. The big one hit it on the knuckle and apologized. Then he hit it again. We are calling it progress."),
        (170, "Old Songs", "They sing while they dig. I asked who taught them that one about the kettle. Each of them said it was one of the others."),
        (220, "Crystals", "The walls ring here. If you hum, they hum back, a little late. The old one says they used to be bigger. He has never been here before. None of us have."),
        (270, "Marks", "Found pick marks on a wall we had not touched yet. Same width as ours. The Boss measured them, put the ruler away and gave everyone a round of ale."),
        (320, "Company Policy", "Rule four: a clerk does not speculate. I will only note that the marks are left-handed, that the Boss is left-handed, and that rule four is a very good rule."),
        (380, "The Echo", "At night, when we stop, the digging goes on a little longer. Everyone hears it. Everyone has decided it is the echo."),
        (440, "Gems", "Our seeker talks to the stones before she takes them. Today she stopped in front of a sapphire and said: I know, you told me last time."),
        (500, "Heat", "The rock is warm as bread. {bird} has moved into my hat. I have been informed that the hat is now a post, with duties."),
        (560, "The Eighth", "We found a camp. Four bowls, a birdcage with the door open, a hook for a lamp. On the beam somebody carved: EIGHTH COMPANY, ALMOST THERE. The carving is very neat. It looks like my handwriting."),
        (620, "I Do Not Carve", "For the record, I do not carve."),
        (680, "Counting", "I counted the crew this evening, as every evening. Four. Then I counted the bowls we had washed. Eight. I washed them again until it was four."),
        (740, "Shards", "There are pieces of something in the rock now. Hold one and you remember how to do a thing you never learned. The big one held one and fixed the winch. He cannot read, and he fixed it from the manual."),
        (800, "Hammers", "The echo has changed. It does not come after us any more. It comes from above. Someone is digging down, the way we did, and they are good at it."),
        (860, "Waiting", "I proposed that we wait for them. The Boss thought about it longer than she thinks about most things. She said: if we wait, who will they be following?"),
        (930, "Left Behind", "Nothing dramatic. My knee, and somebody ought to keep the lamp lit and write things down. They left me ale and the good blanket. {bird} looked at them, looked at me, and went with them. Quite right."),
        (1000, "The Core", "I heard them break through. No scream, no thunder. A sound like a door in a house where people live. And then, I would swear to it, grass."),
        (1200, "What the Bottom Is", "I went to see, on the bad knee. There is a hole in the floor of the world, and through it a meadow in the morning, and a stake in the ground with the Guild's seal. The stake says: TENTH COMPANY, BEGIN HERE."),
        (1450, "Four Diggers", "They were already at work, down there, or up there. The same four. Clean beards. They were singing the one about the kettle. I called. They looked up at the sky and said it might rain."),
        (1700, "Rule Four", "So I will speculate. The bottom is a top. Whoever goes through forgets the way, but the hands do not, and the shards do not. Every shaft goes a little deeper than the last. Something in us wants to know how it ends."),
        (2000, "The Clerk", "Someone has to stay between one shaft and the next and leave the pages where they will be found. I have the lamp, and the time. If you see a light far off in the rock, that is only me, checking your spelling."),
        (2500, "To the Boss", "You always read the last page first, so: hello. You are doing fine. It is a good crew, it always was. Mind the big one's knuckles, let the old one win an argument, and keep the bird warm. I have kept your place by the fire. There is no hurry."),
    ].enumerated().map { LostPage(number: $0.offset + 1, depth: $0.element.0, title: $0.element.1, raw: $0.element.2) }

    private static func pages(_ list: [(Int, String, String)]) -> [LostPage] {
        list.enumerated().map { LostPage(number: $0.offset + 1, depth: $0.element.0, title: $0.element.1, raw: $0.element.2) }
    }

    /// Other hands, other mountains.
    static let elsewhere: [Mine: [LostPage]] = [
        .frozen: pages([
            (40, "The Kitchen", "I cook for the Fourth Company. I was told it would be a short job in the mountains, bring a coat. I brought two. I have never been so right about anything."),
            (120, "Soup", "The soup freezes between the pot and the bowl. We have started to serve it by the slice. Nobody complains. Nobody can move their beard."),
            (250, "Footprints", "Footprints in the snow this morning, going down, ahead of us. Small boots, a careful walk, and every so often a round hole, as if somebody leaned on a pencil."),
            (400, "The Bird", "We have a canary too. Everyone does, it seems. She is called {bird}. She sleeps in the oven, with the door open. We have agreed not to use the oven."),
            (550, "Clocks", "All the watches stopped at the same minute. The Boss says it is the cold. Lunch has been ready ever since. I keep it warm. It keeps being lunch."),
            (750, "Guests", "Four dwarves came by, digging. Polite. They ate standing up and said it tasted like home. I asked which company. They looked at each other. The youngest said: this one, I think."),
            (950, "The Heart", "It beats, down there. Once a winter. You would take it for a door closing, far away in a house you used to live in."),
            (1200, "Leftovers", "They went on. I stayed, because somebody has to be where the soup is. If you are reading this you are hungry, and you are late, and it is still warm. Sit down. Wipe your boots."),
        ]),
        .sunken: pages([
            (40, "The Bell", "My job is the bell. One stroke: tide in. Two strokes: tide out. Three strokes: I have never been told, and I have asked twice."),
            (120, "Boots", "Everything washes up here in the end. Today, a boot. A right one. I put it on the shelf with the others. All right ones."),
            (250, "The Diver", "The diver goes down every morning in his brass helmet and comes back with his pockets full of coral. He says there are streets. He says somebody has swept them."),
            (400, "The Bird", "A canary in a sunken mine is an act of optimism. {bird} has learned to imitate the bell. This has led to some confusion, and one very fast lunch."),
            (550, "Bottles", "I put a letter in a bottle and gave it to the tide. It came back in the evening with an answer. Neat handwriting. It said: received with thanks, please mind the punctuation."),
            (750, "Low Water", "Lowest tide I ever saw. You could see all the way down, and at the bottom of the down there were lamps, and people at work. One of them looked up and waved. I rang once. It was all I could think of."),
            (950, "Three Strokes", "I know now. Three strokes means: we have arrived. I heard it last night, from below. It was not my bell, and it was exactly my bell."),
            (1200, "High Water", "The sea is patient. It takes a mountain a cup at a time and never forgets where it put it. I am leaving the bell to whoever comes next. It isn't difficult. You listen, and then you tell the others."),
        ]),
    ]
}

extension GameEngine {
    public var pagesFound: Int { LostPage.found(deepest: state.deepestEver) }
    /// Pages found and not read yet, in every mountain.
    public var newPages: Int { Mine.allCases.reduce(0) { $0 + max(0, pagesFound(in: $1) - pagesRead(in: $1)) } }
}
