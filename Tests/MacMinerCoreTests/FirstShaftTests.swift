import Foundation
import Testing
@testable import MacMinerCore

/// What a new player finds in the first minutes: one thing at a time, each with its next step.
@MainActor @Suite("First shaft") struct FirstShaftTests {
    /// Somebody who clicks for a minute, looks at the Shop every four seconds and does what the crew says.
    private func play(_ seconds: Double, seed: UInt64, _ each: (GameEngine, Double) -> Void) {
        let e = GameEngine(state: GameState(seed: seed))
        e.isWatched = true
        for step in 1...Int(seconds * 10) {
            e.tick(0.1)
            each(e, Double(step) / 10)
            if step < 600, step % 10 == 0 { e.manualHit() }
            guard step % 40 == 0 else { continue }
            switch e.nudge {
            case .contract: for c in e.state.contracts where c.isComplete(e.state) { e.claimContract(c.id) }
            case .train: e.train(Dwarf.crew[0])
            case .weakSpot: e.strikeWeakSpot()
            default: break
            }
            for c in [Currency.pixels, .gems] { if let id = e.bestBuy(in: c), e.canAfford(id) { e.buy(id) } }
        }
    }

    @Test("One thing opens at a time, and nothing big in the first half minute", arguments: [11, 77, 4242])
    func openings(seed: UInt64) {
        var seen: [String: Double] = [:]
        play(600, seed: seed) { e, t in
            var now = Building.allCases.filter(e.isOpen).map(\.rawValue)
            if e.areOrdersOpen { now.append("orders") }
            if e.forkOffer != nil { now.append("fork") }
            if e.giftOffer != nil { now.append("gift") }
            if e.weakSpot != nil { now.append("weakSpot") }
            for n in now where seen[n] == nil { seen[n] = t }
        }
        let order = seen.sorted { $0.value < $1.value }
        print("FIRST \(seed): " + order.map { "\($0.key) \(Int($0.value)) s" }.joined(separator: " · "))
        #expect(order.first?.key == "weakSpot")
        #expect(order.dropFirst().allSatisfy { $0.value > 20 })
        #expect(seen["fork"]! > 90 && seen["orders"]! > seen["gift"]! + 30)
        #expect(seen["shards"] == nil && seen["expeditions"] == nil)
        for (a, b) in zip(order, order.dropFirst()) { #expect(b.value - a.value >= 10, "\(a.key) and \(b.key) together") }
    }

    @Test("The crew says every next step once, and then stops", arguments: [11, 77, 4242])
    func nudges(seed: UInt64) {
        var said: [Nudge] = []
        play(900, seed: seed) { e, _ in
            if let n = e.nudge, said.last != n { said.append(n) }
            if e.state.deepestEver >= FirstShaft.grownUp { #expect(e.nudge == nil) }
        }
        print("NUDGES \(seed): \(said)")
        #expect(said.first == .click)
        #expect(Set([.pickaxe, .contract, .train, .goodbye]).isSubset(of: Set(said)))
    }

    @Test("After a Rebirth, and for whoever was already deep, everything is as before")
    func nobodyLosesAnything() {
        var s = GameState(seed: 5)
        s.rebirths = 1
        s.lifetimeShards = 22
        let again = GameEngine(state: s)
        #expect(Building.allCases.filter { ![.forge, .expeditions].contains($0) }.allSatisfy(again.isOpen))
        #expect(again.nudge == nil && again.areQuantitiesOpen && again.knowsGems)
        s = GameState(seed: 5)
        (s.depth, s.maxDepth) = (520, 520)
        #expect(Building.allCases.allSatisfy(GameEngine(state: s).isOpen))
        s = GameState(seed: 5)
        (s.depth, s.maxDepth, s.order) = (60, 60, .haul)
        #expect(GameEngine(state: s).areOrdersOpen, "an order already given can be changed")
    }
}
