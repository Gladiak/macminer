import Foundation
import Testing
@testable import MacMinerCore

@MainActor @Suite("Den") struct DenTests {
    private func engine(squad: Int = 12) -> GameEngine {
        var s = GameState(seed: 11)
        s.levels[.squad] = squad
        return GameEngine(state: s)
    }

    @Test("A couple of them at a time, everybody at lunch and at night, nobody during a shift")
    func resting() {
        let e = engine()
        var seen: Set<Int> = []
        for turn in 0..<40 {
            let now = e.resting(at: Double(turn) * Den.turn + 1, hour: 10)
            #expect(now.count == 2 && now == e.resting(at: Double(turn) * Den.turn + 800, hour: 10), "nobody comes and goes in the middle of a turn")
            seen.formUnion(now)
        }
        #expect(seen == [0, 1, 2, 3])
        #expect(e.resting(at: 0, hour: 13).count == 4 && e.resting(at: 0, hour: 2).count == 4)
        #expect(engine(squad: 0).resting(at: 0, hour: 10) == [0])
        e.startShift(.short)
        #expect(e.resting(at: 0, hour: 13).isEmpty)
        e.tick(1501)
        #expect(e.resting(at: 0, hour: 10).count == 4, "the shift is over: they all sit down")
    }

    @Test("Maggra is in when she isn't on the road")
    func scout() {
        var s = GameState(seed: 11)
        s.hires = [.scout]
        let e = GameEngine(state: s)
        #expect(e.resting(at: 0, hour: 10).contains(Den.scout))
        #expect(e.startExpedition(.short))
        #expect(!e.resting(at: 0, hour: 10).contains(Den.scout))
    }

    @Test("Everybody has something to say, and doesn't repeat it at once")
    func lines() {
        let e = engine()
        for who in 0...Den.scout {
            for hour in [2.0, 10, 13] {
                let said = (0..<6).map { e.denLine(who, $0, hour: hour, day: 3) }
                #expect(said.allSatisfy { !$0.isEmpty && $0.count <= 48 })
                if !Den.isNight(hour) { #expect(Set(said).count == said.count) }
            }
        }
    }

    @Test("The den gives nothing: looking and talking change no number")
    func free() {
        let e = engine(), before = e.state
        _ = e.resting(at: 5000, hour: 10)
        _ = e.denLine(1, 0, hour: 10)
        #expect(e.state == before)
    }
}
