import Foundation
import Testing

@testable import MacMinerCore

@Suite("Choices") @MainActor
struct ChoiceTests {
    func engine(depth: Int, _ change: (inout GameState) -> Void = { _ in }) -> GameEngine {
        var s = GameState(seed: 91)
        s.depth = depth; s.maxDepth = depth
        change(&s)
        return GameEngine(state: s)
    }

    // MARK: Tunnels

    @Test func everyBorderOffersTwoTunnelsUntilTheNext() {
        #expect(engine(depth: 49).forkOffer == nil, "no fork in the topsoil")
        let e = engine(depth: 60)
        let offer = e.forkOffer ?? []
        #expect(Set(offer).count == 2 && !offer.contains(.mainShaft))
        #expect(e.needsAttention && e.tunnel == .mainShaft)
        #expect(!e.choose(Tunnel.offered.first { !offer.contains($0) }!), "only what is on offer")
        #expect(e.choose(offer[0]) && e.tunnel == offer[0] && e.forkOffer == nil)
        #expect(!e.choose(offer[1]), "one choice for each border")
        e.applyDamage(Balance.hpSum(from: 60, count: 145) * 200)
        #expect(e.state.depth >= 200 && e.tunnel == .mainShaft && e.forkOffer != nil, "a new border, a new fork")
        #expect(e.choose(.mainShaft) && e.forkOffer == nil, "saying no closes the question")
        // Different runs meet different tunnels, and every tunnel turns up.
        let all = (0..<12).flatMap { GameEngine.tunnels(at: 200, rebirths: $0, seed: 5) }
        #expect(Set(all) == Set(Tunnel.offered))
    }

    @Test func tunnelsDoWhatTheySay() {
        func with(_ t: Tunnel) -> GameEngine {
            engine(depth: 250) { $0.tunnel = t; $0.tunnelDepth = 200; $0.levels[.dynamite] = 5; $0.pixels = Big(1e30); $0.nextVeinIn = 600 }
        }
        let main = with(.mainShaft)
        func ratio(_ t: Tunnel, _ f: (GameEngine) -> Big) -> Double { (f(with(t)) / f(main)).doubleValue }
        func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-6 }
        #expect(near(ratio(.gemGallery) { Big($0.gemChance) }, 1.5) && near(ratio(.gemGallery) { $0.pixelsPerSecond }, 0.8))
        #expect(near(ratio(.softRock) { $0.dps }, 1.5) && near(ratio(.softRock) { $0.pixelsPerSecond }, 1), "same income, sooner")
        #expect(with(.oldRuins).guardianLoot(300).found.values.reduce(0, +) == 5)
        #expect(ratio(.echoHalls) { $0.dps } < 1 && near(ratio(.echoHalls) { $0.baseDPS }, 1))
        #expect(near(with(.river).awayFactor, 1.5) && near(ratio(.river) { Big($0.gemChance) }, 0.8))
        #expect(near(ratio(.cellar) { $0.gemValueMultiplier }, 0.8))
        let veins = with(.echoHalls), rock = with(.softRock)
        veins.tick(10); rock.tick(10)
        #expect(veins.state.nextVeinIn == 570 && rock.state.nextVeinIn == 600)
        let cellar = with(.cellar)
        #expect(cellar.drinkAle() && cellar.state.aleCooldown == Tavern.aleCooldown / 2)
    }

    // MARK: Roads

    @Test func toolsTakeOneRoadPerRun() {
        let e = engine(depth: 520) { $0.levels = [.pickaxe: 50, .cart: 49] }
        #expect(e.pathToChoose == .pickaxe)
        #expect(!e.choose(ToolPath.sieve), "the Minecart is not there yet")
        let before = e.damagePerSwing
        #expect(e.choose(ToolPath.keenEdge) && !e.choose(ToolPath.giantSlayer))
        #expect((e.damagePerSwing / before).doubleValue.isApproximatelyEqual(to: 1.1))
        #expect(e.pathToChoose == nil)
        e.rebirth()
        #expect(e.state.paths.isEmpty && e.state.tunnel == nil)
        for u in [UpgradeID.pickaxe, .squad, .cart, .drill] { #expect(ToolPath.roads(of: u).count == 2) }
    }

    @Test func giantSlayerDoublesEveryBlowOnGuardians() {
        let plain = engine(depth: 100), slayer = engine(depth: 100) { $0.paths = [.pickaxe: .giantSlayer] }
        plain.applyDamage(Big(10)); slayer.applyDamage(Big(10))
        #expect((slayer.state.layerDamage / plain.state.layerDamage).doubleValue == 2)
        #expect(slayer.layerSecondsLeft < plain.layerSecondsLeft / 1.9)
    }

    // MARK: Oaths

    @Test func oathsAreSwornAtTheRebirthAndPayAtTheGoal() {
        let first = engine(depth: 600)
        first.rebirth(oath: .noPowder)
        #expect(first.state.oath == nil, "not on the first Rebirth")
        let e = engine(depth: 600) { $0.rebirths = 1; $0.shards = 0 }
        e.rebirth(oath: .noPowder)
        #expect(e.state.oath == .noPowder && e.levelCap(.dynamite) == 0)
        let had = e.state.lifetimeShards
        var kept: (Oath, Int, Int)?
        e.addListener { if case let .oathKept(o, n, p) = $0 { kept = (o, n, p) } }
        e.applyDamage(Balance.hpSum(from: 0, count: 500) * 3)
        #expect(e.state.maxDepth >= 500 && e.state.oath == nil && e.seals(.noPowder) == 1)
        #expect(kept?.0 == .noPowder && kept?.1 == 1 && e.state.lifetimeShards == had + Oath.noPowder.prize(seals: 0))
        #expect(Oath.noPowder.goal(seals: 1) == 750 && Oath.noPowder.prize(seals: 1) == 12)
    }

    @Test func oathsForbidWhatTheySay() {
        func sworn(_ o: Oath) -> GameEngine {
            engine(depth: 520) {
                $0.oath = o; $0.pixels = Big(1e40); $0.gems = Big(1e20); $0.rebirths = 1; $0.lifetimeShards = 40
                $0.levels = [.squad: 20]; $0.shardTree = [.ancestralPick: 4, .deepLift: 2, .headStart: 1]
            }
        }
        #expect(!sworn(.noPowder).buy(.dynamite) && sworn(.noPowder).buy(.lantern))
        #expect(!sworn(.singleLamp).buy(.lantern))
        let crew = sworn(.smallCrew)
        #expect(!crew.buy(.squad, count: 6) && crew.maxAffordable(.squad) == 5 && crew.buy(.squad, count: 5) && !crew.canAfford(.squad))
        #expect(crew.buyScore(.squad) == nil)
        let dry = sworn(.dryTavern)
        #expect(!dry.canDrinkAle && !dry.train(Dwarf.crew[0]))
        dry.autoSpend(byHand: true)
        #expect(dry.state.dwarfLevels.isEmpty)
        #expect(sworn(.oldWay).shardBonus == .one && sworn(.oldWay).shardDamageMultiplier == .one)
        let old = engine(depth: 600) { $0.rebirths = 1; $0.shardTree = [.deepLift: 2, .headStart: 1] }
        old.rebirth(oath: .oldWay)
        #expect(old.state.depth == 0 && old.level(.pickaxe) == 0)
        old.breakOath()
        #expect(old.state.oath == nil && old.state.rebirths == 2)
    }

    @Test func choicesSurviveSaving() throws {
        let e = engine(depth: 250) {
            $0.tunnel = .river; $0.tunnelDepth = 200; $0.paths = [.pickaxe: .giantSlayer, .cart: .sieve]
            $0.oath = .dryTavern; $0.seals = [.noPowder: 2]
        }
        let back = try SaveCodec.decode(SaveCodec.encode(e.state)).get().state
        #expect(back.tunnel == .river && back.paths == e.state.paths && back.oath == .dryTavern && back.seals == [.noPowder: 2])
    }

    // MARK: Two weeks

    /// The companion player of two weeks: opens every 2 hours for 16 hours a day, presses Spend best and makes the
    /// choices. Counts what each opening finds. The Rebirth comes when openings go quiet or the shards double.
    @Test func twoWeeks() {
        let e = GameEngine(state: GameState(seed: 11))
        var t = 0.0, quiet = 0, runStart = 0.0
        var openings: [(day: Int, purchases: Int, things: Int)] = [], births: [String] = [], choices = 0
        while t < 14 * 86400 {
            let night = openings.count % 9 == 8
            let gap: Double = night ? 28800 : 7200
            var w = 0.0
            while w < gap { let dt = t + w - runStart < 1800 ? 1.0 : 10; e.tick(dt); w += dt }
            t += gap
            var things = e.contractsReady + (e.isExpeditionBack ? 1 : 0) + (e.canDrinkAle ? 1 : 0)
            while let f = e.forkOffer { e.choose(f[choices % 2]); choices += 1; things += 1 }
            while let u = e.pathToChoose { e.choose(ToolPath.roads(of: u)[choices % 2]); choices += 1; things += 1 }
            let r = e.autoSpend(byHand: true)
            openings.append((Int((t - 1) / 86400), r.purchases, things + r.purchases))
            quiet = r.purchases < 4 ? quiet + 1 : 0
            if e.canRebirth, e.shardsOnOffer >= max(1, 2 * e.state.lifetimeShards) || (quiet >= 2 && e.shardsOnOffer >= 12) {
                let oath = e.areOathsOpen ? e.openOaths.min { e.seals($0) < e.seals($1) } : nil
                births.append("d\(Int(t / 86400) + 1) \(e.state.maxDepth) m +\(e.shardsOnOffer)")
                e.rebirth(oath: oath); e.autoSpend(byHand: true)
                quiet = 0; runStart = t
            }
        }
        var bad = 0
        for d in 0..<14 {
            let o = openings.filter { $0.day == d }.map(\.purchases)
            bad += o.filter { $0 < 3 }.count
            print("WEEKS day \(d + 1): purchases \(o) things \(openings.filter { $0.day == d }.map(\.things))")
        }
        print("WEEKS rebirths \(births.joined(separator: " · ")) · choices \(choices) · seals \(e.sealsEarned) · shards \(e.state.lifetimeShards) · best \(e.state.deepestEver) m · under 3 purchases: \(bad) of \(openings.count)")
        #expect(openings.allSatisfy { $0.things >= 3 }, "always at least three things to do")
        #expect(Double(bad) < 0.1 * Double(openings.count), "quiet openings are rare for two weeks")
    }
}

extension Double {
    func isApproximatelyEqual(to o: Double) -> Bool { abs(self - o) < 1e-9 * Swift.max(1, abs(o)) }
}
