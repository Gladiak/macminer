import Foundation
import Testing
@testable import MacMinerCore

@Suite("Big")
struct BigTests {
    @Test func normalizesAndConverts() {
        let x = Big(12345)
        #expect(x.exponent == 4)
        #expect(abs(x.mantissa - 1.2345) < 1e-12)
        #expect(x.doubleValue == 12345)
        #expect(Big(0).isZero)
    }

    @Test func arithmetic() {
        #expect((Big(1500) + Big(500)).doubleValue == 2000)
        #expect((Big(1500) - Big(500)).doubleValue == 1000)
        #expect((Big(5) - Big(9)).isZero, "subtraction saturates at zero")
        #expect((Big(3) * Big(4)).doubleValue == 12)
        #expect((Big(1) / Big(4)).doubleValue == 0.25)
        #expect((Big(log10: 400) + Big(1)) == Big(log10: 400), "huge differences: the larger one wins")
    }

    @Test func beyondDouble() {
        let huge = Big.pow(1.05, 20000)
        #expect(huge.exponent > 400)
        #expect(huge.doubleValue == .infinity)
        #expect((huge * huge).isApproximately(Big(log10: huge.log10 * 2)))
        #expect(huge > Big(log10: 300))
    }

    @Test func codableRoundTrip() throws {
        let values: [Big] = [.zero, 1, 0.5, Big(log10: 1234.5678), 999_999]
        let data = try JSONEncoder().encode(values)
        let back = try JSONDecoder().decode([Big].self, from: data)
        #expect(back == values)
    }
}

@Suite("Formatting")
struct FormatTests {
    @Test func shortNumbers() {
        #expect(NumberFormat.short(Big(0)) == "0")
        #expect(NumberFormat.short(Big(999)) == "999")
        #expect(NumberFormat.short(Big(1234)) == "1.23K")
        #expect(NumberFormat.short(Big(12_345_678)) == "12.3M")
        #expect(NumberFormat.short(Big(999_999)) == "999K", "truncates, never 1000K")
        #expect(NumberFormat.short(Big(log10: 15)) == "1.00aa")
        #expect(NumberFormat.short(Big(log10: 18.5)) == "3.16ab")
        #expect(NumberFormat.short(Big(log10: 5000)).contains("e5000"))
    }

    @Test func rates() {
        #expect(NumberFormat.rate(Big(105)) == "105")
        #expect(NumberFormat.rate(Big(1234)) == "1.23K")
        #expect(NumberFormat.rate(Big(12.34)) == "12.3")
        #expect(NumberFormat.rate(Big(1.234)) == "1.23")
        #expect(NumberFormat.rate(Big(0.01234)) == "0.0123")
        #expect(NumberFormat.rate(Big(0)) == "0")
    }

    @Test func durations() {
        #expect(NumberFormat.duration(42) == "42 s")
        #expect(NumberFormat.duration(3 * 3600 + 5 * 60) == "3 h 05 min")
        #expect(NumberFormat.duration(2 * 86400 + 4 * 3600) == "2 d 4 h")
        #expect(NumberFormat.multiplier(Big(1.05)) == "×1.05")
        #expect(NumberFormat.percent(0.0745) == "7.4%")
        #expect(NumberFormat.percent(8) == "800%")
    }
}

@Suite("Balance")
struct BalanceTests {
    @Test func layersBreakableMatchesSum() {
        for depth in [0, 10, 500, 5000] {
            for n in [1, 2, 7, 100, 3000] {
                let sum = Balance.hpSum(from: depth, count: n)
                #expect(Balance.layersBreakable(damage: sum * 1.000001, from: depth) == n)
                #expect(Balance.layersBreakable(damage: sum * 0.999, from: depth) == n - 1)
            }
        }
    }

    @Test func costsGrowWithOwnLevelOnly() {
        let pick = UpgradeSpec.spec(.pickaxe)
        #expect(pick.cost(level: 1) > pick.cost(level: 0))
        #expect(pick.cost(level: 3, count: 2) == pick.cost(level: 3) + pick.cost(level: 4))
        // After the steep levels, growth softens.
        let k = Balance.steepLevels
        let early = (pick.cost(level: k) / pick.cost(level: k - 1)).doubleValue
        let late = (pick.cost(level: k + 2) / pick.cost(level: k + 1)).doubleValue
        #expect(late < early)
    }

    /// Reported bug: with 4.3 gems the balance showed "4" and the price "4", but you couldn't buy.
    @Test func displayedPriceMatchesAffordability() {
        for id in UpgradeID.allCases {
            let spec = UpgradeSpec.spec(id)
            for level in 0..<30 {
                let c = spec.cost(level: level)
                #expect(abs(c.doubleValue - c.doubleValue.rounded()) <= c.doubleValue * 1e-12, "whole-number cost")
                let almost = c - Big(0.3)
                #expect(NumberFormat.short(almost) != NumberFormat.short(c) || c.exponent >= 3)
            }
        }
        #expect(UpgradeSpec.spec(.pickaxe).cost(level: 0) == Big(50))
        #expect(UpgradeSpec.spec(.lantern).cost(level: 0) == Big(3))
    }

    @Test func milestonesDoubleEffects() {
        let m = Balance.milestones[0]
        let before = Effects.damagePerSwing(pickaxe: m - 1), at = Effects.damagePerSwing(pickaxe: m)
        #expect((at / before).doubleValue > 1.9)
        #expect(PickaxeTier.at(level: m - 1) == .wood)
        #expect(PickaxeTier.at(level: m) == .stone)
    }

    @Test func lanternChanceIsBounded() {
        #expect(Balance.gemChance(lanternLevel: 0) == 0.02)
        #expect(Balance.gemChance(lanternLevel: 10_000) <= 0.2 + 1e-9)
    }

    @Test func biomesAreEndless() {
        #expect(Biome.at(depth: 0).name == "Topsoil")
        #expect(Biome.at(depth: 199).name == "Bedrock")
        #expect(Biome.at(depth: 200).name == "Crystal Caverns")
        #expect(Biome.at(depth: 1500).name == "Ancient Core")
        #expect(Biome.at(depth: 2000).name == "Bedrock II")
        #expect(Biome.at(depth: 3260).name == "Crystal Caverns III")
    }
}

@Suite("Engine")
@MainActor
struct EngineTests {
    @Test func digsAndEarns() {
        let e = GameEngine(state: GameState(seed: 42))
        for _ in 0..<600 { e.tick(1) }
        #expect(e.state.depth > 10)
        #expect(e.state.totalPixels > .zero)
        #expect(e.state.layersBroken == e.state.depth)
    }

    @Test func gemsAreDeterministic() {
        let a = GameEngine(state: GameState(seed: 7))
        let b = GameEngine(state: GameState(seed: 7))
        for d in 0..<200 {
            for c in 0..<3 { #expect(a.gem(atDepth: d, column: c) == b.gem(atDepth: d, column: c)) }
        }
    }

    @Test func buyingSpendsTheRightCurrency() {
        var s = GameState(seed: 1)
        s.pixels = 1000
        s.gems = 10
        let e = GameEngine(state: s)
        let price = e.cost(.pickaxe)
        #expect(e.buy(.pickaxe))
        #expect(e.level(.pickaxe) == 1)
        #expect(e.state.pixels.isApproximately(Big(1000) - price))
        #expect(e.state.gems == Big(10), "the pickaxe is paid in pixels")
        #expect(e.buy(.lantern))
        #expect(e.state.gems == Big(10) - e.cost(.lantern, count: 0) - UpgradeSpec.spec(.lantern).cost(level: 0))
        #expect(!e.buy(.drill), "the drill unlocks at 100 m")
        let n = e.maxAffordable(.squad)
        #expect(n > 0)
        #expect(e.buy(.squad, count: n))
        #expect(!e.buy(.squad), "after MAX there isn't enough left")
    }

    @Test func gemValuesAreWholeNumbers() {
        let e = GameEngine(state: GameState(seed: 2))
        for d in [0, 37, 150, 999] {
            for g in GemType.allCases {
                let v = e.gemValue(g, depth: d).doubleValue
                #expect(v >= 1 && v == v.rounded())
            }
        }
    }

    @Test func previewsDescribeTheChange() {
        var s = GameState(seed: 4)
        s.maxDepth = 1000
        let e = GameEngine(state: s)
        for id in UpgradeID.allCases {
            let p = e.preview(id)
            #expect(p.before != p.after, "\(id): before and after are equal")
            if id != .elevator { #expect((p.gain ?? 0) > 0, "\(id): no gain") }
        }
        #expect(e.preview(.squad).note == "Durgo joins!", "Durgo arrives at level 1")
        #expect(e.bestBuy(in: .pixels) != nil)
    }

    @Test func contractsAreAlwaysAvailableAndPay() {
        let e = GameEngine(state: GameState(seed: 9))
        #expect(e.state.contracts.count == Balance.activeContracts)
        #expect(Set(e.state.contracts.map(\.kind)).count == Balance.activeContracts, "distinct kinds")
        var claimed = 0
        for _ in 0..<1800 {
            e.tick(1)
            e.manualHit()
            for c in e.state.contracts where c.isComplete(e.state) {
                let gems = e.state.gems
                #expect(e.claimContract(c.id))
                #expect(e.state.gems > gems)
                claimed += 1
            }
            if e.canAfford(.pickaxe) { e.buy(.pickaxe) }
            if e.canAfford(.squad) { e.buy(.squad) }
        }
        #expect(claimed >= 3, "contracts claimed in 30 min: \(claimed)")
        #expect(e.state.contracts.count == Balance.activeContracts)
    }

    @Test func offlineIsCapped() {
        var s = GameState(seed: 3, now: Date(timeIntervalSince1970: 0))
        s.lastSaved = Date(timeIntervalSince1970: 0)
        let e = GameEngine(state: s)
        let r = e.applyOffline(now: Date(timeIntervalSince1970: 3 * 86400))
        #expect(r?.capped == true)
        #expect(r.map { Int($0.credited) } == 8 * 3600)
        #expect((r?.layers ?? 0) > 0)
        #expect(e.state.depth == r?.layers)
    }

    /// Every level of an income upgrade must change the per-second values shown.
    @Test func everyPurchaseIsVisible() {
        var s = GameState(seed: 8)
        s.maxDepth = 1000
        s.pixels = Big(log10: 60)
        s.gems = Big(log10: 30)
        let e = GameEngine(state: s)
        for id: UpgradeID in [.pickaxe, .squad, .cart, .drill, .dynamite, .pickaxe, .squad, .cart] {
            for _ in 0..<5 {
                let px = NumberFormat.rate(e.pixelsPerSecond)
                #expect(e.buy(id))
                #expect(NumberFormat.rate(e.pixelsPerSecond) != px, "px/s unchanged after \(id)")
            }
        }
        for id: UpgradeID in [.lantern, .geologist] {
            let gems = NumberFormat.rate(e.expectedGemsPerSecond)
            #expect(e.buy(id))
            #expect(NumberFormat.rate(e.expectedGemsPerSecond) != gems, "gems/s unchanged after \(id)")
        }
    }

    @Test func manyLayersInOneTickUseBulk() {
        var s = GameState(seed: 5)
        s.levels[.pickaxe] = 400
        let e = GameEngine(state: s)
        e.tick(1)
        #expect(e.state.depth > Balance.maxDiscreteLayersPerTick)
        #expect(e.state.layerDamage < e.currentHP)
    }

    /// Pacing: a player who always buys the "Best buy!" pick (in pixels and in gems)
    /// and claims contracts, but never clicks. Targets in `workbook.md` §5.
    @Test func pacing() {
        let e = GameEngine(state: GameState(seed: 11))
        var t = 0.0
        var buys: [Double] = []
        var marks: [Int: (depth: Int, buys: Int, gap: Double)] = [:]
        let checkpoints = [300, 3600, 4 * 3600, 86400, 7 * 86400]
        var ci = 0
        while t < 7 * 86400 {
            let dt = t < 1800 ? 1.0 : (t < 7200 ? 5 : 30)
            e.tick(dt)
            t += dt
            for c in e.state.contracts where c.isComplete(e.state) { e.claimContract(c.id) }
            for cur in [Currency.pixels, .gems] {
                while let id = e.bestBuy(in: cur), e.canAfford(id) {
                    e.buy(id)
                    buys.append(t)
                }
            }
            if ci < checkpoints.count, Int(t) >= checkpoints[ci] {
                let gap = buys.count > 6 ? (buys[buys.count - 1] - buys[buys.count - 6]) / 5 : 0
                marks[checkpoints[ci]] = (e.state.depth, buys.count, gap)
                ci += 1
            }
        }
        for k in checkpoints {
            let m = marks[k]!
            print("PACING \(NumberFormat.duration(Double(k))): \(m.depth) m, \(m.buys) purchases, one every ~\(Int(m.gap)) s")
        }
        print("PACING first purchase at \(Int(buys.first ?? -1)) s · levels \(e.state.levels.sorted { $0.key.rawValue < $1.key.rawValue }.map { "\($0.key.rawValue)=\($0.value)" }.joined(separator: " ")) · contracts \(e.state.contractsDone)")
        #expect((buys.first ?? 999) <= 20, "first purchase")
        #expect((8...50).contains(marks[300]!.buys), "purchases at 5 min")
        #expect((35...140).contains(marks[3600]!.buys), "purchases at 1 h")
        #expect((100...400).contains(marks[3600]!.depth), "depth at 1 h")
        #expect((350...1300).contains(marks[86400]!.depth), "depth at 1 d")
        #expect(marks[86400]!.gap <= 3600, "at 1 d at least one purchase per hour")
        #expect((600...3500).contains(marks[7 * 86400]!.depth), "depth at 7 d")
    }
}

@Suite("Saves")
struct SaveTests {
    @Test func roundTripAndValidation() throws {
        var s = GameState(seed: 99)
        s.gems = Big(log10: 450.25)
        s.depth = 1234
        s.maxDepth = 1300
        s.levels[.pickaxe] = 12
        s.gemsFound[.diamond] = 3
        let data = try SaveCodec.encode(s)
        let file = try SaveCodec.decode(data).get()
        #expect(file.state.depth == 1234)
        #expect(file.state.gems.isApproximately(s.gems))
        #expect(file.state.level(.pickaxe) == 12)
        #expect(file.state.gemsFound[.diamond] == 3)
    }

    /// v1 → v2: total pixels ×100. v2 → v3: two-currency economy, levels and gems are kept.
    @Test func migratesOldSaves() throws {
        var s = GameState(seed: 5)
        s.depth = 40; s.maxDepth = 40
        s.layerDamage = Big(12)
        s.totalPixels = Big(3000)
        s.gems = Big(77)
        s.levels[.pickaxe] = 3
        let v3 = try #require(String(data: try SaveCodec.encode(s), encoding: .utf8))
        let v1 = v3.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 1")
        let file = try SaveCodec.decode(Data(v1.utf8)).get()
        #expect(file.version == SaveFile.currentVersion)
        #expect(file.state.totalPixels.isApproximately(Big(300_000)))
        #expect(file.state.gems.isApproximately(Big(77)))
        #expect(file.state.level(.pickaxe) == 3)
        #expect(file.state.layerDamage.isZero)
        #expect(file.state.maxDepth == 40)
        #expect(try SaveCodec.decode(Data(v3.utf8)).get().state.layerDamage.isApproximately(Big(12)), "v3 is not migrated")
    }

    /// Bug: a v1/v2 save (without the v3 fields) was reported as "tampered", because the state
    /// read back re-encoded with the new fields and the checksum no longer matched.
    @Test func oldSavesWithoutNewFieldsPassChecksum() throws {
        var s = GameState(seed: 12)
        s.depth = 30; s.maxDepth = 30
        s.levels[.pickaxe] = 4
        let json = try #require(String(data: try SaveCodec.encode(s), encoding: .utf8))
        for key in ["\"pixels\"", "\"contracts\"", "\"contractSerial\"", "\"contractsDone\""] {
            #expect(!json.contains(key), "\(key) with its initial value must not be written")
        }
        let old = json.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 2")
        let file = try SaveCodec.decode(Data(old.utf8)).get()
        #expect(file.state.level(.pickaxe) == 4)
        #expect(file.state.maxDepth == 30)
    }

    /// v2 → v3: if the layer is too hard for the current levels with the new HP, climb back up.
    @MainActor @Test func migrationAvoidsStuckDepth() throws {
        var s = GameState(seed: 6)
        s.depth = 900; s.maxDepth = 900
        let v3 = try #require(String(data: try SaveCodec.encode(s), encoding: .utf8))
        let v2 = v3.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 2")
        let st = try SaveCodec.decode(Data(v2.utf8)).get().state
        #expect(st.depth < 900)
        #expect(st.maxDepth == 900, "the record is kept")
        let e = GameEngine(state: st)
        #expect((e.currentHP / e.dps).doubleValue <= 10.5)
    }

    @Test func rejectsBadFiles() throws {
        let good = try SaveCodec.encode(GameState(seed: 1))
        var json = try #require(String(data: good, encoding: .utf8))
        json = json.replacingOccurrences(of: "\"depth\" : 0", with: "\"depth\" : 5")
        #expect(throws: SaveError.tampered) { try SaveCodec.decode(Data(json.utf8)).get() }
        #expect(throws: SaveError.notJSON) { try SaveCodec.decode(Data("hello".utf8)).get() }
        #expect(throws: SaveError.notMacMiner) { try SaveCodec.decode(Data("{\"app\":\"Other\"}".utf8)).get() }
        let future = String(data: good, encoding: .utf8)!.replacingOccurrences(of: "\"version\" : 4", with: "\"version\" : 9")
        #expect(throws: SaveError.newerVersion(9)) { try SaveCodec.decode(Data(future.utf8)).get() }
    }

    @Test func storeWritesAndBacksUp() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = SaveStore(directory: dir)
        var s = GameState(seed: 2)
        s.depth = 5; s.maxDepth = 5
        try store.save(s)
        #expect(try store.load()?.get().depth == 5)
        let url = try store.backup(s, reason: "test")
        #expect(FileManager.default.fileExists(atPath: url.path))
        try? FileManager.default.removeItem(at: dir)
    }
}

@Suite("Rebirth")
@MainActor
struct RebirthTests {
    @Test func shardsFollowTheFormula() {
        #expect(Rebirth.shards(forDepth: 499) == 0)
        #expect(Rebirth.shards(forDepth: 500) == 22)
        #expect(Rebirth.shards(forDepth: 615) == 35)
        #expect(Rebirth.shards(forDepth: 750) == 53)
        #expect(Rebirth.shards(forDepth: 1000) == 93)
        for n in [1, 22, 23, 40, 93, 200] {
            let d = Rebirth.depth(forShards: n)
            #expect(Rebirth.shards(forDepth: d) >= n)
            #expect(d == Rebirth.minDepth || Rebirth.shards(forDepth: d - 1) < n, "smallest depth for \(n) shards")
        }
    }

    @Test func rebirthResetsTheRunAndKeepsProgress() {
        var s = GameState(seed: 5)
        s.depth = 540; s.maxDepth = 560
        s.pixels = Big(1e9); s.gems = Big(500)
        s.levels = [.pickaxe: 40, .squad: 30, .lantern: 9]
        s.gemsFound[.emerald] = 12
        s.layersBroken = 9000
        let e = GameEngine(state: s)
        #expect(e.canRebirth)
        let earned = e.rebirth()
        #expect(earned == Rebirth.shards(forDepth: 560))
        #expect(e.state.shards == earned && e.state.lifetimeShards == earned && e.state.rebirths == 1)
        #expect(e.state.depth == 0 && e.state.maxDepth == 0 && e.state.bestDepth == 560)
        #expect(e.state.pixels.isZero && e.state.gems.isZero && e.state.levels.isEmpty)
        #expect(e.state.gemsFound[.emerald] == 12 && e.state.layersBroken == 9000, "statistics and collection stay")
        #expect(e.state.contracts.count == 3)
        #expect(e.rebirth() == 0, "a fresh run cannot rebirth")
    }

    @Test func passiveBonusRaisesIncome() {
        var s = GameState(seed: 5)
        s.levels = [.pickaxe: 10, .squad: 5]
        let plain = GameEngine(state: s).pixelsPerSecond
        s.lifetimeShards = 20
        let boosted = GameEngine(state: s).pixelsPerSecond
        #expect(abs((boosted / plain).doubleValue - 2) < 1e-9, "+5% per lifetime shard")
    }

    @Test func shardNodesApply() {
        var s = GameState(seed: 5)
        s.shards = 200
        s.levels = [.pickaxe: 10, .squad: 5]
        s.bestDepth = 600
        let e = GameEngine(state: s)
        let dmg = e.damagePerSwing, price = e.cost(.pickaxe), cap = e.offlineCap
        #expect(e.buy(.ancestralPick) && e.buy(.guildDiscount) && e.buy(.longShifts) && e.buy(.fourthContract))
        #expect(!e.buy(.fourthContract), "maxed")
        #expect(abs((e.damagePerSwing / dmg).doubleValue - 1.25) < 1e-9)
        #expect(e.cost(.pickaxe) < price)
        #expect(e.offlineCap == cap + 7200)
        #expect(e.state.contracts.count == 4)
        #expect(e.state.shards == 200 - 1 - 2 - 2 - 15)

        e.buy(.headStart); e.buy(.deepLift)
        var r = e.state
        r.maxDepth = 520; r.depth = 520
        e.replaceState(r)
        e.rebirth()
        #expect(e.state.level(.pickaxe) == 5 && e.state.level(.cart) == 5)
        #expect(e.state.depth == 25)
    }

    @Test func rebirthStateSurvivesSaving() throws {
        var s = GameState(seed: 8)
        s.shards = 7; s.lifetimeShards = 30; s.rebirths = 2; s.bestDepth = 640
        s.shardTree = [.ancestralPick: 3, .fourthContract: 1]
        let st = try SaveCodec.decode(SaveCodec.encode(s)).get().state
        #expect(st.shards == 7 && st.lifetimeShards == 30 && st.rebirths == 2 && st.bestDepth == 640)
        #expect(st.shardTree == s.shardTree)
    }

    /// Greedy player who also rebirths and spends shards: the Rebirth loop must speed up later runs.
    @Test func rebirthPacing() {
        let e = GameEngine(state: GameState(seed: 11))
        var t = 0.0, lastBuy = 0.0
        var rebirthTimes: [Double] = []
        var reach500: [Double] = []
        var runStart = 0.0
        while t < 14 * 86400 {
            let dt = t - runStart < 1800 ? 1.0 : (t - runStart < 7200 ? 5 : 30)
            e.tick(dt)
            t += dt
            for c in e.state.contracts where c.isComplete(e.state) { e.claimContract(c.id) }
            for cur in [Currency.pixels, .gems] {
                while let id = e.bestBuy(in: cur), e.canAfford(id) { e.buy(id); lastBuy = t }
            }
            if reach500.count == rebirthTimes.count, e.state.maxDepth >= Rebirth.minDepth { reach500.append(t - runStart) }
            if e.canRebirth, e.shardsOnOffer >= max(1, 2 * e.state.lifetimeShards) || t - lastBuy > 7200 {
                e.rebirth()
                rebirthTimes.append(t)
                runStart = t; lastBuy = t
                while let node = ShardNode.allCases.filter({ e.canBuy($0) }).min(by: {
                    $0.cost(level: e.shardLevel($0)) < $1.cost(level: e.shardLevel($1))
                }) { e.buy(node) }
            }
        }
        print("REBIRTH reached 500 m after: \(reach500.map { NumberFormat.duration($0) }.joined(separator: ", "))")
        print("REBIRTH at: \(rebirthTimes.map { NumberFormat.duration($0) }.joined(separator: ", ")) · lifetime shards \(e.state.lifetimeShards) · best \(e.state.deepestEver) m · tree \(e.state.shardTree.sorted { $0.key.rawValue < $1.key.rawValue }.map { "\($0.key.rawValue)=\($0.value)" }.joined(separator: " "))")
        #expect(rebirthTimes.count >= 2, "at least two Rebirths in two weeks")
        #expect((12 * 3600...3 * 86400).contains(reach500[0]), "first run reaches 500 m in about a day")
        if reach500.count > 1 { #expect(reach500[1] <= reach500[0] / 2, "the second run is much faster") }
    }
}
