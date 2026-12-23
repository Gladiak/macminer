import Foundation
import Testing
@testable import MacMinerCore

/// The lamp, the stories, the sheets of the days, and what stays in the den.
@MainActor @Suite("Hearth") struct HearthTests {
    private final class Clock { var now: Date; init(_ d: Date) { now = d } }
    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 10) -> Date { Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: h))! }
    private func engine(_ change: (inout GameState) -> Void = { _ in }, on clock: Clock) -> GameEngine {
        var s = GameState(seed: 11, now: at(2026, 3, 5))
        s.levels[.squad] = 12
        // At the first guardian: before it the crew has no time for stories.
        (s.depth, s.maxDepth) = (100, 100)
        change(&s)
        let e = GameEngine(state: s)
        e.now = { clock.now }
        return e
    }

    // MARK: Lamp

    @Test("The lamp calls a few times a day, however much is waiting")
    func lamp() {
        let start = at(2027, 1, 11, 9)
        var l = Lamp(), calls = 0, lit = 0, was = false
        for s in 0..<(9 * 3600) {
            l.update(waiting: true, shiftOver: false, onShift: false, looking: false, at: start.addingTimeInterval(Double(s)))
            if l.isLit { lit += 1; if !was { calls += 1 } }
            was = l.isLit
        }
        #expect((2...3).contains(calls) && Double(lit) / 32400 < 0.2, "\(calls) calls, \(lit) s")
    }

    @Test("A look answers the lamp; the end of a shift calls at once, a shift never")
    func lampAnswers() {
        let t = at(2027, 1, 11, 9)
        var l = Lamp()
        func step(_ m: Double, waiting: Bool = true, over: Bool = false, shift: Bool = false, looking: Bool = false) -> Bool {
            l.update(waiting: waiting, shiftOver: over, onShift: shift, looking: looking, at: t.addingTimeInterval(m * 60)); return l.isLit
        }
        #expect(!step(0, waiting: false) && step(1) && !step(2, looking: true) && !step(60) && !step(181) && step(183))
        #expect(!step(184, looking: true) && !step(400, shift: true) && step(401, over: true) && step(500, over: true))
        #expect(step(510) && !step(531), "the questions stay up for half an hour after the pack of the shift")
        // The clock went back: no waiting for days.
        l = Lamp(rested: t.addingTimeInterval(1e7))
        _ = step(0)
        #expect(step(181))
    }

    // MARK: Stories

    @Test("Every story is heard to its end in forty days, a part every two, one story at a time")
    func tales() {
        let clock = Clock(at(2027, 1, 1)), e = engine({ $0.hires = [.scout] }, on: clock)
        var order: [Tale] = []
        for _ in 0..<45 {
            if let t = e.taleWaiting {
                #expect(e.resting(at: 5000, hour: 10).contains(t.tale.teller), "whoever has a story is by the fire")
                e.hear(t.tale)
                #expect(e.taleWaiting == nil, "one part, then two days")
                order.append(t.tale)
            }
            clock.now.addTimeInterval(86400)
        }
        #expect(order.count == 20 && zip(order, order.dropFirst()).filter { $0 != $1 }.count == 4, "no story starts before the last one ends")
        #expect(e.taleWaiting == nil && e.talesHeard.count == 20)
        #expect([Keepsake.hand, .stone, .key, .cage, .plan].allSatisfy(e.keepsakes.contains))
        // Nothing expires: a story waits for months.
        let late = engine(on: clock)
        clock.now.addTimeInterval(200 * 86400)
        #expect(late.taleWaiting?.part == 0)
    }

    @Test("Without Maggra nobody tells about the door; alone, Brunilda has the plan")
    func tellers() {
        let clock = Clock(at(2027, 1, 1)), e = engine(on: clock)
        for _ in 0..<60 { if let t = e.taleWaiting { #expect(t.tale != .door); e.hear(t.tale) }; clock.now.addTimeInterval(86400) }
        #expect(e.talesHeard.count == 16)
        #expect(engine({ $0.levels[.squad] = 0 }, on: clock).taleWaiting?.tale == .plan)
    }

    @Test("Each line of a story fits under the den")
    func lines() {
        for t in Tale.allCases { for p in 0..<Tale.parts {
            let l = t.lines(p, bird: "Bartholomew")
            #expect(l.count == 4 && l.allSatisfy { $0.count <= 95 }, "\(t) \(p): \(l.map(\.count))")
        } }
    }

    // MARK: Sheets

    @Test("One sheet a day, from the evening on, and yesterday's when the Mac was asleep")
    func days() {
        let clock = Clock(at(2027, 1, 11, 10)), e = engine(on: clock)
        e.note(.expedition); e.note(.guardian, "Lava Wyrm"); e.note(.shift); e.note(.shift); e.note(.shift)
        e.writeDays()
        #expect(e.state.late.days.isEmpty, "too early")
        clock.now = at(2027, 1, 11, 18)
        e.writeDays()
        let p = e.newDayPage
        #expect(p?.lines(bird: "Pip") == ["Three shifts. The lantern wants more oil.", "Maggra lost a sock.", "The Lava Wyrm lost more."]
            || p?.lines(bird: "Pip") == ["Three shifts. We are getting good at this.", "Maggra lost a sock.", "The Lava Wyrm lost more."], "\(p?.lines(bird: "Pip") ?? [])")
        e.seeDayPage()
        // The evening goes on: the sheet keeps up, and isn't new again.
        clock.now = at(2027, 1, 11, 22)
        e.note(.rebirth, count: 4)
        e.writeDays()
        #expect(e.state.late.days.count == 1 && e.state.late.days[0].subject.kind == .rebirth && e.newDayPage == nil)
        clock.now = at(2027, 1, 12, 9)
        e.note(.diamond)
        clock.now = at(2027, 1, 14, 9)
        e.writeDays(); e.writeDays()
        #expect(e.state.late.days.map(\.shifts) == [3, 0] && e.newDayPage != nil, "a day without the mine leaves no sheet")
    }

    @Test("A year of sheets stays, in little room, and each one has something to say")
    func year() throws {
        let clock = Clock(at(2027, 1, 1, 19)), e = engine(on: clock)
        for i in 0..<365 {
            for (j, k) in JournalKind.allCases.enumerated() where (i + j) % 6 == 0 { e.note(k, "Sunken River") }
            e.writeDays()
            clock.now.addTimeInterval(86400)
        }
        #expect(e.state.late.days.count >= 364)
        for p in e.state.late.days { let l = p.lines(bird: "Pip"); #expect((2...3).contains(l.count) && l.allSatisfy { !$0.isEmpty && !$0.contains("  ") }) }
        let size = try JSONEncoder().encode(e.state.late.days).count
        #expect(size < 60_000, "\(size) bytes")
    }

    // MARK: Keepsakes and feasts

    @Test("The den fills up with the game, and a new game has none of it")
    func keepsakes() {
        let clock = Clock(at(2027, 5, 1))
        #expect(engine(on: clock).keepsakes.isEmpty && engine({ $0.maxDepth = 100 }, on: clock).trophy == nil)
        #expect(engine({ $0.maxDepth = 101 }, on: clock).trophy == .troll && engine({ $0.bestDepth = 1300 }, on: clock).trophy == .warden)
        let e = engine({ $0.rebirths = 3; $0.bestDepth = 700; $0.seals = [.oldWay: 1]; $0.late.mineBest = [.sunken: 40] }, on: clock)
        #expect(e.keepsakes == [.rug, .tally, .trophy, .tide, .seal])
        for k in Keepsake.allCases { #expect(!e.label(k).name.isEmpty && e.label(k).words.count <= 100) }
    }

    @Test("The feasts come back every year, and give nothing")
    func feasts() {
        let clock = Clock(at(2026, 12, 23)), e = engine(on: clock)
        func on(_ m: Int, _ d: Int, _ y: Int = 2027) -> [Feast] { clock.now = at(y, m, d); return e.feasts }
        #expect(on(12, 23) == [.winter] && on(1, 6) == [.winter] && on(1, 7) == [] && on(12, 7) == [] && on(12, 4) == [.miners])
        #expect(on(10, 31) == [.pumpkins] && on(11, 2) == [] && on(3, 5, 2026) == [] && on(3, 5) == [.birthday] && on(3, 5, 2031) == [.birthday])
        for f in Feast.allCases { #expect(f.words.count <= 100); for who in 0...Den.scout { #expect(!f.line(who).isEmpty) } }
    }

    // MARK: Saves

    @Test("A save of version 10 opens, and nothing of this is written before it happens")
    func saves() throws {
        let clock = Clock(at(2027, 1, 11, 19)), e = engine({ $0.hires = [.scout]; $0.late.ancients = 2 }, on: clock)
        let text = String(decoding: try SaveCodec.encode(e.state), as: UTF8.self)
        for key in ["tales", "taleDay", "days", "daySeen"] { #expect(!text.contains("\"\(key)\"")) }
        let old = Data(text.replacingOccurrences(of: "\"version\" : 11", with: "\"version\" : 10").utf8)
        #expect(try SaveCodec.decode(old).get().state.late.ancients == 2)
        e.hear(e.taleWaiting!.tale); e.note(.diamond); e.writeDays(); e.seeDayPage()
        #expect(try SaveCodec.decode(SaveCodec.encode(e.state)).get().state.late == e.state.late)
    }
}
