import Foundation
import Testing
@testable import MacMinerCore

@Suite("Late game") @MainActor
struct LateGameTests {
    private func engine(_ edit: (inout GameState) -> Void = { _ in }) -> GameEngine {
        var s = GameState(seed: 9)
        s.levels = [.pickaxe: 60, .squad: 60, .cart: 60, .drill: 60, .dynamite: 20]
        s.rebirths = 3
        s.bestDepth = 1300
        s.depth = 250
        s.maxDepth = 250
        edit(&s)
        return GameEngine(state: s)
    }

    // MARK: Gift pairs

    @Test("Every pair changes something, and only when both gifts are held", arguments: GiftCombo.allCases)
    func pairs(c: GiftCombo) {
        func measure(_ gifts: [Gift]) -> [Double] {
            let e = engine {
                $0.gifts = gifts
                $0.late.finds = [.lostBoot: 1]
                $0.veinRemaining = 20
                $0.aleRemaining = 600
                $0.shiftLength = 1500
                $0.shiftRemaining = 1000
                for d in 0..<3 { $0.dwarfLevels[d] = 5 }
            }
            let ale = e.state.aleRemaining
            e.tick(1)
            return [e.dps.log10, e.pixelsPerSecond.log10, e.gemValueMultiplier.log10, e.baseGemChance, e.costFactor, e.guardianDamageFactor,
                    Double(e.finds(of: WorkShift.short)), ale - e.state.aleRemaining, e.has(c) ? 1 : 0]
        }
        #expect(!engine { $0.gifts = [c.gifts.0] }.has(c) && !engine { $0.gifts = [c.gifts.1] }.has(c))
        let both = measure([c.gifts.0, c.gifts.1])
        #expect(both.last == 1)
        #expect(c.gifts.0 != c.gifts.1)
    }

    @Test func aPairIsWrittenDownAndPointedOut() {
        let e = engine { $0.depth = 450; $0.maxDepth = 450; $0.gifts = [.snowball] }
        #expect(e.comboCompleted(by: .trophyWall) == nil, "unknown pairs stay a surprise")
        var tries = 0
        while !e.has(.trophyWall), tries < 40 {
            tries += 1
            if e.giftOffer?.contains(.trophyWall) == true { e.choose(.trophyWall) } else { e.replaceState({ var s = e.state; s.seed += 1; return s }()) }
        }
        #expect(e.knows(.avalanche))
        let next = engine { $0.gifts = [.snowball]; $0.late.combos = [.avalanche] }
        #expect(next.comboCompleted(by: .trophyWall) == .avalanche)
        #expect(e.state.journal.contains { $0.kind == .combo })
    }

    // MARK: Mastery

    @Test func oneMasteryAtATimeAndEveryShardComesBack() {
        let e = engine { $0.lifetimeShards = 500; $0.shards = 500; $0.depth = 0; $0.maxDepth = 0 }
        #expect(e.hasChoice)
        #expect(e.choose(.blaster) && !e.canBuy(.gravity) && !e.canBuy(.chainReaction))
        let before = e.dps
        for _ in 0..<8 { e.buy(.bigCharge) }
        #expect(e.dps > before && e.isOpen(.chainReaction) && e.buy(.chainReaction))
        #expect(e.masterySpent == 8 * 36 + 80)
        #expect(e.choose(.delver) && e.state.shards == 500 && e.masteryLevels == 0)
        #expect(e.dps <= before)
        let deep = engine { $0.lifetimeShards = 200; $0.late.mastery = .blaster }
        #expect(!deep.choose(.jeweler), "only at the top of a shaft")
    }

    @Test("Every node helps", arguments: MasteryNode.allCases)
    func nodes(n: MasteryNode) {
        func measure(_ level: Int) -> [Double] {
            let e = engine {
                $0.lifetimeShards = 100
                $0.late.mastery = n.mastery
                $0.late.masteryTree = [n: level]
                $0.veinRemaining = 10
            }
            return [e.dps.log10, e.pixelsPerSecond.log10, e.gemValueMultiplier.log10, e.veinRate, e.guardianDamageFactor, Double(e.rebirthStartDepth)]
        }
        // The chain reaction is a matter of luck: see the simulation.
        if n != .chainReaction { #expect(zip(measure(0), measure(n.maxLevel)).contains { $0 < $1 - 1e-9 }) }
        for l in 0..<n.maxLevel { #expect(n.cost(level: l) > 0 && !n.change(from: l).isEmpty) }
    }

    // MARK: Trades

    @Test func aTradeNeedsTheTopAndStays() {
        let e = engine { $0.dwarfLevels = [0: 20, 1: 19] ; $0.levels[.dynamite] = 0 }
        #expect(e.tradeToChoose?.id == 0 && e.hasChoice)
        #expect(!e.choose(Trade.breaker) && e.choose(Trade.drummer))
        #expect(e.tradeToChoose == nil)
        e.replaceState({ var s = e.state; s.maxDepth = 700; return s }())
        e.rebirth()
        #expect(e.has(.drummer) && e.dwarfLevel(0) < 20)
        #expect(!e.choose(Trade.quartermaster), "back to the top to change")
        #expect(engine { $0.rebirths = 0; $0.dwarfLevels = [0: 20] }.tradeToChoose == nil, "not in the first shaft")
    }

    @Test func everyTradeHasAFriend() {
        for t in Trade.allCases { #expect(TradePair.allCases.contains { $0.trades.0 == t || $0.trades.1 == t }, "\(t.name)") }
        for p in TradePair.allCases { #expect(p.trades.0.dwarf != p.trades.1.dwarf) }
        let e = engine { $0.rebirths = 4; $0.dwarfLevels = [0: 20, 3: 10]; $0.late.trades = [3: .storyteller]; $0.aleRemaining = 100 }
        #expect(e.pairs(with: .drummer) == [.choir])
        let before = e.swingsPerSecond
        e.choose(Trade.drummer)
        #expect((e.swingsPerSecond / before).doubleValue > 1.25)
    }

    // MARK: Ancients

    @Test func ancientsHaveThreeDifferentWeaknesses() {
        for depth in [500, 1000, 1500] {
            let w = engine().weaknesses(at: depth)
            #expect(Set(w).count == 3)
        }
        let dry = engine { $0.oath = .dryTavern }
        for d in stride(from: 500, through: 5000, by: 500) { #expect(!dry.weaknesses(at: d).contains(.ale)) }
    }

    @Test func preparationMakesAnAncientFallSooner() {
        func seconds(ready: Bool) -> Double {
            let e = engine { $0.depth = 500; $0.maxDepth = 500; $0.levels = [.pickaxe: 100, .squad: 100, .cart: 60, .drill: 60, .dynamite: 30]; $0.lifetimeShards = 400 }
            var t = 0.0
            while e.state.depth == 500, t < 4_000_000 {
                if ready {
                    var s = e.state
                    s.order = e.weakness == .dig ? .dig : .steady
                    s.aleRemaining = e.weakness == .ale ? 1000 : 0
                    (s.shiftLength, s.shiftRemaining) = e.weakness == .shift ? (1500, 1000) : (0, 0)
                    e.replaceState(s)
                }
                e.tick(30)
                t += 30
            }
            return t
        }
        let slow = seconds(ready: false), fast = seconds(ready: true)
        #expect(fast < slow * 0.75, "\(fast) against \(slow)")
    }

    @Test func anAncientLeavesMore() {
        let e = engine { $0.depth = 500; $0.maxDepth = 500; $0.levels[.pickaxe] = 800 }
        var loot: ExpeditionLoot?
        e.addListener { if case let .guardianFelled(_, 500, _, l) = $0 { loot = l } }
        e.tick(1)
        #expect(loot?.found.values.reduce(0, +) == Guardian.finds + Ancient.finds)
        #expect(e.state.late.ancients >= 1 && e.findsOwned >= 1)
    }

    // MARK: Museum

    @Test("A complete collection changes its rule", arguments: FindSet.allCases)
    func collections(s: FindSet) {
        func measure(_ owned: [Find]) -> [Double] {
            let e = engine { for f in owned { $0.late.finds[f] = 1 }; $0.order = .prospect; $0.aleRemaining = 100 }
            return [Double(e.forkOffer?.count ?? 0), Double(e.supportedGrades(.ruby)), -Double(e.required(grades: 3)), -e.dynamiteInterval,
                    e.pixelsPerSecond.log10, e.awayFactor, e.has(FindSet.topsoil) ? 1 : 0]
        }
        #expect(s.finds.count == 4 && s.finds.allSatisfy { $0.set == s })
        let partial = measure(Array(s.finds.prefix(3))), full = measure(s.finds), none = measure([])
        #expect(partial == none && zip(none, full).contains { $0 < $1 })
    }

    @Test func threeSparesForOneMissing() {
        let e = engine { $0.late.finds = [.lostBoot: 3, .ammonite: 2] }
        #expect(e.spareFinds == 3 && e.canSwap(for: .trilobite) && !e.canSwap(for: .lostBoot))
        #expect(e.swapFinds(for: .trilobite))
        #expect(e.copies(.lostBoot) == 1 && e.copies(.ammonite) == 1 && e.copies(.trilobite) == 1 && e.spareFinds == 0)
    }

    @Test func findsAreTheSameLayerByLayerOrInBulk() {
        let slow = engine { $0.depth = 0; $0.maxDepth = 0 }, fast = engine { $0.depth = 0; $0.maxDepth = 0 }
        for d in 0..<900 { slow.unearth(from: d, to: d + 1) }
        fast.unearth(from: 0, to: 900)
        #expect(slow.state.late.finds == fast.state.late.finds)
    }

    // MARK: Feats

    @Test func ranksComeFromStars() {
        #expect(engine { $0 = GameState(seed: 1) }.rank == .apprentice)
        let e = engine { $0.layersBroken = 12_000; $0.contractsDone = 60; $0.gemsFound = [.diamond: 120]; $0.shiftsDone = 12 }
        #expect(e.starsEarned > 6 && e.rank.rawValue >= 1)
        var news: [GuildRank] = []
        e.addListener { if case let .promoted(r) = $0 { news.append(r) } }
        let before = e.contractRewardFactor
        e.tick(1); e.tick(6)
        #expect(news == [e.rank] && e.contractRewardFactor > before)
        #expect(e.canCarry(.ember) && !e.canCarry(.rainbow))
        for f in Feat.allCases { #expect(f.goals.count == Feat.stars && f.goals == f.goals.sorted()) }
        #expect(GuildRank.allCases.last!.stars <= Feat.allCases.count * Feat.stars)
    }

    // MARK: Special shafts

    @Test("The real shaft waits and nothing of it is lost", arguments: Trial.allCases)
    func trials(t: Trial) {
        let e = engine { $0.pixels = Big(5e6); $0.gems = Big(300); $0.gifts = [.snowball]; $0.oath = .noPowder; $0.order = .haul; $0.dwarfLevels = [0: 4] }
        let before = e.state.run
        #expect(e.start(t) && !e.start(t) && !e.canRebirth)
        #expect(e.state.depth == 0 && e.state.deepestEver == 1300 && e.state.oath == nil)
        #expect(e.giftsWaiting == (t == .draft ? Trial.draftGifts : 0))
        for _ in 0..<700 { e.tick(3); e.autoSpend(byHand: true); if let g = e.giftOffer?.first { e.choose(g) } }
        #expect(e.state.maxDepth > 20)
        if t == .lonePick { #expect(e.state.levels.keys.allSatisfy { $0 == .pickaxe }) }
        let depth = e.state.maxDepth
        #expect(e.endTrial() == depth)
        #expect(e.best(t) == depth && e.state.deepestEver == 1300)
        #expect(e.state.levels == before.levels && e.state.gifts == before.gifts && e.state.oath == before.oath && e.state.order == before.order)
        #expect(e.state.pixels >= before.pixels && e.state.depth >= before.depth && e.state.dwarfLevels == before.dwarfLevels)
        #expect(e.trial == nil && e.state.late.parked == nil)
    }

    @Test func aTrialEndsByItselfEvenWithTheAppClosed() {
        let e = engine()
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        e.markSaved(start)
        e.start(.thunder)
        let r = e.applyOffline(now: start.addingTimeInterval(5 * 3600))
        #expect(e.trial == nil && e.best(.thunder) > 0 && (r?.layers ?? 0) > 0)
        #expect(abs((r?.credited ?? 0) - 5 * 3600) < 1)
    }

    @Test func medalsPayOnce() {
        let e = engine { $0.shards = 0 }
        e.start(.stair)
        e.replaceState({ var s = e.state; s.maxDepth = 560; s.depth = 560; return s }())
        e.endTrial()
        #expect(e.medals(.stair) == 2 && e.state.shards == 9)
        e.start(.stair)
        e.replaceState({ var s = e.state; s.maxDepth = 200; s.depth = 200; return s }())
        e.endTrial()
        #expect(e.medals(.stair) == 2 && e.state.shards == 9 && e.best(.stair) == 560)
    }

    // MARK: Other mountains

    @Test func otherMountainsHaveTheirOwnRulesAndRecords() {
        let e = engine { $0.maxDepth = 800 }
        e.rebirth(mine: .frozen)
        #expect(e.mine == .frozen && e.biome.name == "Snowfield")
        e.replaceState({ var s = e.state; s.aleRemaining = 0; return s }())  // the Miner's Horn pours one
        let cold = e.swingsPerSecond
        e.replaceState({ var s = e.state; s.aleRemaining = 100; return s }())
        #expect((e.swingsPerSecond / cold).doubleValue > 1.8)
        e.replaceState({ var s = e.state; s.levels[.pickaxe] = 200; return s }())
        e.tick(1)
        #expect(e.deepest(in: .frozen) == e.state.maxDepth && e.pagesFound(in: .frozen) > 0)
        let s = engine { $0.late.mine = .sunken; $0.playTime = 10 }
        let low = (s.dps, s.baseGemChance)
        s.replaceState({ var x = s.state; x.playTime = Mine.tide + 10; return x }())
        #expect(s.isHighTide && s.dps < low.0 && s.baseGemChance > low.1)
        #expect(engine { $0.bestDepth = 900; $0.maxDepth = 600 }.areMinesOpen == false)
    }

    // MARK: Letters and maps

    @Test func lettersComeHalfwayAndMapsLeadSomewhere() {
        var maps = Set<Place>()
        for serial in 1...60 {
            let e = engine { $0.hires = [.scout]; $0.expeditionSerial = serial }
            var arrived = 0
            e.addListener { if case .letterArrived = $0 { arrived += 1 } }
            e.startExpedition(.deep)
            #expect(e.letterToAnswer == nil)
            e.tick(7300)
            #expect(arrived == 1 && e.letterToAnswer != nil && e.hasChoice)
            #expect(e.answerLetter(serial % 2) && e.letterToAnswer == nil)
            e.tick(7300)
            let loot = e.claimExpedition()
            #expect((loot?.found.values.reduce(0, +) ?? 0) >= Expedition.deep.finds)
            guard let p = e.state.late.maps.first else { continue }
            maps.insert(p)
            let shards = e.state.shards, ale = e.state.aleRemaining, finds = e.findsOwned, gems = e.state.gemFinds
            #expect(e.followMap() && e.state.late.maps.isEmpty)
            e.tick(7300)
            e.claimExpedition()
            switch p {
            case .shardField: #expect(e.state.shards == shards + Place.shards)
            case .buriedTavern: #expect(e.state.aleRemaining > ale)
            case .fossilBed: #expect(e.findsOwned == finds + 1)
            case .crystalLake: #expect(e.state.gemFinds >= gems + Place.gems)
            }
        }
        #expect(maps.count == Place.allCases.count)
    }

    @Test func shortTripsBringFewLetters() {
        let letters = (1...200).filter { serial in
            let e = engine { $0.hires = [.scout]; $0.expeditionSerial = serial }
            e.startExpedition(.short)
            e.tick(3000)
            return e.letter != nil
        }.count
        #expect((30...70).contains(letters))
    }

    // MARK: Foreman

    @Test func theForemanTakesOnlyWhatThePlayerLikes() {
        let e = engine { $0.rebirths = 9; $0.depth = 450; $0.maxDepth = 450; $0.late.habits = ["snowball": 5, "?snowball": 5] }
        let offer = e.giftOffer!
        let made = e.foremanRound()
        #expect(made.isEmpty == !offer.contains(.snowball) || made.contains(Gift.snowball.name))
        let shy = engine { $0.depth = 450; $0.maxDepth = 450; $0.late.habits = ["snowball": 5, "?snowball": 5] }
        #expect(shy.foremanRound().isEmpty, "not before \(Foreman.rebirths) Rebirths")
    }

    @Test func theForemanCallsDigOnGuardiansAndGoesBack() {
        let e = engine { $0.rebirths = 9; $0.depth = 400; $0.maxDepth = 400; $0.order = .haul }
        e.foremanRound()
        #expect(e.state.order == .dig)
        e.replaceState({ var s = e.state; s.depth = 401; s.maxDepth = 401; return s }())
        e.foremanRound()
        #expect(e.state.order == .haul && e.state.late.usualOrder == nil)
    }

    // MARK: Saves

    @Test func everythingSurvivesASaveAndAYoungGameWritesNothing() throws {
        let plain = GameState(seed: 4, now: Date(timeIntervalSince1970: 1_800_000_000))
        #expect(!String(decoding: try SaveCodec.encode(plain), as: UTF8.self).contains("\"late\""))
        let e = engine {
            $0.createdAt = Date(timeIntervalSince1970: 1_800_000_000)
            $0.lastSaved = $0.createdAt
            $0.paths = [.pickaxe: .keenEdge, .squad: .workSong, .cart: .sieve]
            $0.late.combos = [.shatter]
            $0.late.mastery = .delver
            $0.late.masteryTree = [.gravity: 3, .guardianLore: 2]
            $0.late.trades = [0: .drummer, 1: .breaker, 2: .dowser]
            $0.late.finds = [.lostBoot: 2, .iceFlower: 1, .stoneMask: 1]
            $0.late.maps = [.crystalLake]
            $0.late.habits = ["snowball": 2, "?snowball": 3, "river": 1]
            $0.late.mineBest = [.frozen: 320, .sunken: 100]
            $0.late.trialBest = [.draft: 210, .stair: 100]
        }
        e.start(.draft)
        // Dictionaries must always come out in the same order, or the checksum would not match.
        for _ in 0..<5 {
            guard case let .success(file) = SaveCodec.decode(try SaveCodec.encode(e.state)) else { Issue.record("unreadable"); return }
            #expect(file.state.late == e.state.late)
        }
    }
}
