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
            $0.oath = .dryTavern; $0.seals = [.noPowder: 2]; $0.gifts = [.spoils, .oldMaps]; $0.order = .haul
        }
        let back = try SaveCodec.decode(SaveCodec.encode(e.state)).get().state
        #expect(back.tunnel == .river && back.paths == e.state.paths && back.oath == .dryTavern && back.seals == [.noPowder: 2])
        #expect(back.gifts == [.spoils, .oldMaps] && back.order == .haul)
    }

    // MARK: Gifts

    @Test func everyGuardianLeavesAChoiceOfThree() {
        #expect(engine(depth: 100).giftOffer == nil, "still standing")
        let e = engine(depth: 301)
        #expect(e.giftsWaiting == 3 && e.hasChoice)
        for n in 1...3 {
            let offer = e.giftOffer ?? []
            #expect(Set(offer).count == 3 && offer.allSatisfy { !e.has($0) })
            #expect(!e.choose(Gift.allCases.first { !offer.contains($0) }!))
            #expect(e.choose(offer[1]) && e.state.gifts.count == n)
        }
        #expect(e.giftOffer == nil)
        // Every gift turns up sooner or later, and a very deep run ends with all of them.
        let all = engine(depth: 5000)
        while let g = all.giftOffer { all.choose(g[0]) }
        #expect(Set(all.state.gifts) == Set(Gift.allCases) && all.giftsWaiting == 0)
        #expect(!engine(depth: 5000, { $0.oath = .noPowder; $0.gifts = Gift.allCases.filter { $0 != .powderKeg } }).hasGift)
        let born = engine(depth: 650) { $0.gifts = [.haggler] }
        born.rebirth()
        #expect(born.state.gifts.isEmpty)
    }

    @Test func giftsDoWhatTheySay() {
        func with(_ g: [Gift], _ change: @escaping (inout GameState) -> Void = { _ in }) -> GameEngine {
            engine(depth: 250) {
                $0.levels = [.dynamite: 10, .lantern: 10, .pickaxe: 60]; $0.nextVeinIn = 600; $0.pixels = Big(1e30)
                $0.paths = [.pickaxe: .keenEdge]; $0.dwarfLevels = [0: 5, 1: 5]; $0.gifts = g; change(&$0)
            }
        }
        func ratio(_ g: Gift, _ change: @escaping (inout GameState) -> Void = { _ in }, _ f: (GameEngine) -> Double) -> Double {
            f(with([g], change)) / f(with([], change))
        }
        func near(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-6 }
        let dps = { (e: GameEngine) in e.baseDPS.doubleValue }, income = { (e: GameEngine) in e.pixelsPerSecond.doubleValue }
        #expect(near(ratio(.trophyWall) { dps($0) }, 1.08), "two relics at 250 m")
        #expect(near(ratio(.cursedPick) { dps($0) }, 1.4) && near(ratio(.cursedPick) { $0.gemChance }, 0.5))
        #expect(near(ratio(.glassHammer) { income($0) }, 1.4) && with([.glassHammer]).guardianDamageFactor == 0.5)
        #expect(near(ratio(.goldenRubble) { income($0) }, 1 + with([]).gemChance / 2))
        #expect(near(ratio(.drillSergeant) { dps($0) }, 1.1) && near(ratio(.snowball) { dps($0) }, 1.04))
        #expect(near(ratio(.overtime) { dps($0) }, 1) && near(ratio(.overtime, { $0.shiftLength = 1500; $0.shiftRemaining = 9 }) { dps($0) }, 1.5))
        #expect(near(ratio(.haggler) { $0.costFactor }, 0.9) && with([.loadedDice]).rarityLevel == with([]).rarityLevel + 8)
        #expect(near(ratio(.strongBrew, { $0.aleRemaining = 60 }) { income($0) }, 1.5))
        #expect(with([.spoils]).guardianLoot(300).found.values.reduce(0, +) == 6)
        #expect(near(ratio(.powderKeg) { $0.explosionMultiplier(level: 10).doubleValue - 1 }, 2))
        let soft: (inout GameState) -> Void = { $0.tunnel = .softRock; $0.tunnelDepth = 200 }
        #expect(near(ratio(.oldMaps, soft) { income($0) }, 1.5) && with([.oldMaps], soft).veinRate == 1)
        #expect(with([.bothRoads]).guardianDamageFactor == 2 && with([.bothRoads]).pathToChoose == nil)
        #expect(near(ratio(.heavyHands) { $0.manualHitDamage.doubleValue }, 3) && near(ratio(.heavyHands) { $0.weakSpotDamage.doubleValue }, 3))
        let vein = with([.deepVeins]), short = with([])
        vein.tick(601); short.tick(601)
        #expect(vein.state.veinRemaining > short.state.veinRemaining * 1.9)
    }

    @Test func glassHammerSlowsTheFightAndNothingElse() {
        let e = engine(depth: 100) { $0.gifts = [.glassHammer] }
        e.applyDamage(e.currentHP)
        #expect(e.state.depth == 100 && e.layerProgress > 0.49 && e.layerProgress < 0.51)
        e.applyDamage(e.currentHP)
        #expect(e.state.depth == 101)
    }

    // MARK: Orders and weak spots

    @Test func ordersTradeOneThingForAnother() {
        let e = engine(depth: 220) { $0.levels[.lantern] = 5; $0.levels[.pickaxe] = 40; $0.tunnel = .mainShaft; $0.tunnelDepth = 200 }
        func all() -> [Double] { [e.dps.doubleValue, e.pixelsPerSecond.doubleValue, e.expectedFindsPerSecond] }
        let base = all()
        func change(_ o: CrewOrder) -> [Double] { e.give(o); return zip(all(), base).map { ($0 / $1 * 1000).rounded() / 1000 } }
        #expect(change(.dig) == [1.3, 0.85, 0.85])
        #expect(change(.haul) == [1, 1.2, 0.7])
        #expect(change(.prospect) == [1, 0.85, 1.4])
        #expect(change(.steady) == [1, 1, 1])
    }

    @Test func weakSpotsRewardWhoWatchesAndForgiveWhoDoesNot() {
        let e = engine(depth: 60) { $0.levels[.pickaxe] = 5 }
        for _ in 0..<600 { e.tick(0.1) }
        #expect(e.weakSpot == nil, "nobody is looking")
        e.isWatched = true
        func wait() { for _ in 0..<200 where e.weakSpot == nil { e.tick(0.1) } }
        var hits: [Double] = [], gems = 0
        for _ in 0..<10 {
            wait()
            hits.append((e.weakSpotDamage / e.dps).doubleValue)
            if e.strikeWeakSpot() != nil { gems += 1 }
        }
        #expect(abs(hits[0] - 3) < 1e-9 && abs(hits[7] - 7.2) < 1e-9 && hits[9] == hits[7], "it grows up to the eighth")
        #expect(gems == 2 && e.streak == 10 && e.state.manualHits == 10)
        #expect(e.strikeWeakSpot() == nil && e.streak == 10, "one strike for each spot")
        wait()
        for _ in 0..<62 { e.tick(0.1) }
        #expect(e.streak == 9, "missing one costs a step, not the streak")
        e.isWatched = false
        e.tick(0.1)
        #expect(e.weakSpot == nil && e.streak == 9)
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
            while let g = e.giftOffer { e.choose(g[choices % g.count]); choices += 1; things += 1 }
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

extension GameEngine { fileprivate var hasGift: Bool { giftOffer != nil } }

extension Double {
    func isApproximatelyEqual(to o: Double) -> Bool { abs(self - o) < 1e-9 * Swift.max(1, abs(o)) }
}
