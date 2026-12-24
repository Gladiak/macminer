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
        #expect(NumberFormat.percent(0.00031) == "0.03%")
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
        let m = Balance.milestoneEvery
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

    /// A Mac asleep wakes up by itself every quarter of an hour: the night must pay, and tell, the same as in one piece.
    @Test func aNightInPiecesIsOneNight() throws {
        let t0 = Date(timeIntervalSince1970: 0)
        func night(_ piece: Double) throws -> (report: OfflineReport, engine: GameEngine, empty: Int) {
            var s = GameState(seed: 3, now: t0)
            (s.depth, s.maxDepth, s.lastSaved) = (260, 260, t0)
            s.levels = [.pickaxe: 30, .squad: 24, .cart: 20]
            let e = GameEngine(state: s)
            var all: OfflineReport?, empty = 0
            for t in stride(from: piece, through: 8 * 3600, by: piece) {
                let r = try #require(e.applyOffline(now: t0 + t))
                if r.layers == 0 { empty += 1 }
                all = all?.joined(with: r) ?? r
            }
            return (try #require(all), e, empty)
        }
        let whole = try night(8 * 3600), pieces = try night(120)
        #expect(pieces.empty > 10, "some pieces break nothing, as in the night that showed +0")
        #expect(pieces.report.elapsed == whole.report.elapsed && pieces.report.layers == whole.report.layers && whole.report.layers > 0)
        #expect(pieces.engine.state.depth == whole.engine.state.depth)
        #expect(pieces.report.pixels.isApproximately(whole.report.pixels))
        #expect(pieces.report.pixels.isApproximately(pieces.engine.state.totalPixels) && pieces.report.gems == pieces.engine.state.totalGems)
        // A nap in which nothing broke is not worth a card.
        let nap = OfflineReport(elapsed: 145, credited: 145, capped: false, pixels: .zero, gems: .zero, layers: 0)
        #expect(!nap.isWorthTelling && whole.report.isWorthTelling && whole.report.joined(with: nap).isWorthTelling)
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
        let future = String(data: good, encoding: .utf8)!.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 99")
        #expect(throws: SaveError.newerVersion(99)) { try SaveCodec.decode(Data(future.utf8)).get() }
    }

    /// Development builds play a copy: they read the real save once and never write it.
    @Test func developmentBuildsHaveTheirOwnGame() throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("macminer-stores-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: base) }
        #expect(SaveStore.standard(development: true, base: base).load() == nil, "no real game yet")

        let real = SaveStore.standard(development: false, base: base)
        var s = GameState(seed: 91)
        s.depth = 40; s.maxDepth = 40
        try real.save(s)
        let before = try Data(contentsOf: real.saveURL)

        let dev = SaveStore.standard(development: true, base: base)
        #expect(dev.directory != real.directory)
        #expect(try dev.load()?.get().depth == 40, "starts from the real game")
        s.depth = 7
        try dev.save(s)
        try dev.backup(s, reason: "test")
        #expect(try Data(contentsOf: real.saveURL) == before)
        #expect(!FileManager.default.fileExists(atPath: real.backupDirectory.path))
        #expect(try SaveStore.standard(development: true, base: base).load()?.get().depth == 7, "copied only once")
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

    /// Greedy player who also trains dwarves, inlays gems, rebirths and spends shards: the Rebirth loop must speed up later runs.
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
            if e.spendGreedily(tavern: true, forge: true) > 0 { lastBuy = t }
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
        #expect((9 * 3600...3 * 86400).contains(reach500[0]), "first run reaches 500 m in about half a day (Tavern and Forge)")
        if reach500.count > 1 { #expect(reach500[1] <= reach500[0] / 2, "the second run is much faster") }
    }
}

extension GameEngine {
    /// The idle player of the simulations: "Spend best" without claiming contracts (the loops claim them).
    /// The Round of ale is never drunk (it needs the popover open). Returns the purchases made.
    @discardableResult
    func spendGreedily(tavern: Bool, forge: Bool = false) -> Int {
        spendBest(tavern: tavern, forge: forge, claimContracts: false).purchases
    }
}

@Suite("Tavern") @MainActor
struct TavernTests {
    func engine(squad: Int = 12, pixels: Double = 1e9) -> GameEngine {
        var s = GameState(seed: 21)
        s.levels = [.squad: squad, .pickaxe: 10]
        s.pixels = Big(pixels)
        return GameEngine(state: s)
    }

    @Test func trainingFollowsTheCurveAndStopsAtTheCap() {
        let e = engine(pixels: 1e30)
        let brunilda = Dwarf.crew[0]
        let swings = e.swingsPerSecond
        #expect(e.trainingCost(brunilda) == Big(500))
        #expect(e.train(brunilda))
        #expect(abs((e.swingsPerSecond / swings).doubleValue - 1.03) < 1e-9, "level 1 adds 12% of the +25% cap")
        while e.train(brunilda) {}
        #expect(e.dwarfLevel(0) == Tavern.maxLevel(dwarf: 0))
        let ratio = (e.swingsPerSecond / swings).doubleValue
        #expect(ratio > 1.22 && ratio < 1.25, "close to the cap at the last level")
        #expect(e.trainingScore(brunilda) == nil)
    }

    @Test func onlyDwarvesWhoJoinedCanTrain() {
        let e = engine(squad: 1, pixels: 1e12)
        #expect(e.canTrain(Dwarf.crew[1]))
        #expect(!e.canTrain(Dwarf.crew[2]), "Ilsa joins at Crew Lv 4")
    }

    @Test func dwarfAbilitiesApply() {
        let e = engine(pixels: 1e30)
        let dmg = e.damagePerSwing, gem = e.gemValueMultiplier, cap = e.offlineCap
        for _ in 0..<5 { e.train(Dwarf.crew[1]); e.train(Dwarf.crew[2]); e.train(Dwarf.crew[3]) }
        #expect(e.damagePerSwing > dmg)
        #expect(e.gemValueMultiplier > gem)
        #expect(e.rarityLevel == 2, "half of Ilsa's levels count as Geologist levels for rarity")
        #expect(e.offlineCap == cap + 5 * 3600)
        #expect(abs(e.offlineYield - 1.25) < 1e-9)
    }

    @Test func lamplighterNeedsDepthAndSurvivesTheRebirth() {
        var s = GameState(seed: 22)
        s.depth = 520; s.maxDepth = 520
        s.levels = [.squad: 12, .pickaxe: 80]
        s.pixels = Hire.lamplighter.cost
        let e = GameEngine(state: s)
        let chance = e.baseGemChance
        #expect(e.hire(.lamplighter))
        #expect(abs(e.baseGemChance - chance - 0.02) < 1e-12)
        e.train(Dwarf.crew[0])
        e.rebirth()
        #expect(e.isHired(.lamplighter), "hires are kept")
        #expect(e.state.dwarfLevels.isEmpty, "training levels reset")

        let shallow = engine(pixels: 1e30)
        #expect(!shallow.canHire(.lamplighter), "hired from 300 m")
    }

    @Test func roundOfAleDoublesPixelsForHalfAnHour() {
        let e = engine()
        let rate = e.pixelsPerSecond
        let price = e.aleCost
        #expect(price.isApproximately(rate * Tavern.aleCostSeconds))
        let before = e.state.pixels
        #expect(e.drinkAle())
        #expect(e.state.pixels.isApproximately(before - price))
        #expect(e.pixelsPerSecond.isApproximately(rate * 2))
        #expect(!e.canDrinkAle, "one round at a time")
        e.tick(Tavern.aleDuration + 1)
        #expect(!e.isAleActive)
        #expect(e.pixelsPerSecond.isApproximately(rate))
        #expect(!e.canDrinkAle, "cooldown")
        e.tick(Tavern.aleCooldown)
        #expect(e.canDrinkAle)
    }

    @Test func aleDoesNotCountOffline() {
        let a = engine(), b = engine()
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        a.markSaved(t0); b.markSaved(t0)
        b.drinkAle()
        let spent = a.state.pixels - b.state.pixels
        a.applyOffline(now: t0 + 3600); b.applyOffline(now: t0 + 3600)
        #expect((a.state.pixels - b.state.pixels).isApproximately(spent), "same offline income with or without ale")
        #expect(!b.isAleActive)
    }

    @Test func tavernStateSurvivesSaving() throws {
        var s = GameState(seed: 23)
        s.dwarfLevels = [0: 4, 3: 2]
        s.hires = [.lamplighter]
        s.aleRemaining = 120; s.aleCooldown = 900
        let st = try SaveCodec.decode(SaveCodec.encode(s)).get().state
        #expect(st.dwarfLevels == s.dwarfLevels && st.hires == s.hires)
        #expect(st.aleRemaining == 120 && st.aleCooldown == 900)
    }

    /// v4 files have no Tavern fields: they load with their checksum intact.
    @Test func loadsVersion4Saves() throws {
        var s = GameState(seed: 24)
        s.depth = 60; s.maxDepth = 60; s.shards = 3; s.lifetimeShards = 3
        let json = try #require(String(data: try SaveCodec.encode(s), encoding: .utf8))
        for key in ["\"dwarfLevels\"", "\"hires\"", "\"aleRemaining\"", "\"aleCooldown\""] {
            #expect(!json.contains(key), "\(key) with its initial value must not be written")
        }
        let v4 = json.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 4")
        let st = try SaveCodec.decode(Data(v4.utf8)).get().state
        #expect(st.shards == 3 && st.depth == 60 && st.dwarfLevels.isEmpty)
    }

    /// The idle player with the Tavern: faster than without it, but the first Rebirth still takes most of a day.
    @Test func tavernPacing() {
        func run(tavern: Bool) -> (reach500: Double, depthAt1d: Int, trained: [Int: Int], hiredAt: Double) {
            let e = GameEngine(state: GameState(seed: 11))
            var t = 0.0, reach = -1.0, depth1d = 0, hiredAt = -1.0
            while t < 2 * 86400, reach < 0 || t < 86400 {
                let dt = t < 1800 ? 1.0 : (t < 7200 ? 5 : 30)
                e.tick(dt); t += dt
                for c in e.state.contracts where c.isComplete(e.state) { e.claimContract(c.id) }
                e.spendGreedily(tavern: tavern)
                if hiredAt < 0, e.isHired(.lamplighter) { hiredAt = t }
                if reach < 0, e.state.maxDepth >= Rebirth.minDepth { reach = t }
                if depth1d == 0, t >= 86400 { depth1d = e.state.depth }
            }
            return (reach, depth1d, e.state.dwarfLevels, hiredAt)
        }
        let base = run(tavern: false), tav = run(tavern: true)
        print("TAVERN 500 m after \(NumberFormat.duration(tav.reach500)) (without: \(NumberFormat.duration(base.reach500))) · depth at 1 d \(tav.depthAt1d) m (without: \(base.depthAt1d) m) · levels \(tav.trained.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")) · Odo hired at \(NumberFormat.duration(tav.hiredAt))")
        #expect(tav.reach500 < base.reach500, "the Tavern speeds the run up")
        #expect((12 * 3600...24 * 3600).contains(tav.reach500), "first 500 m still takes most of a day")
        #expect(tav.depthAt1d <= base.depthAt1d + 90, "a bonus, not a new curve")
    }
}

@Suite("Forge") @MainActor
struct ForgeTests {
    func engine(pickaxe: Int = 30, found: [GemType: Int] = [:], gems: Double = 1e6, smith: Bool = true) -> GameEngine {
        var s = GameState(seed: 31)
        s.levels = [.pickaxe: pickaxe, .squad: 12]
        s.gems = Big(gems)
        s.gemsFound = found
        if smith { s.hires = [.smith] }
        return GameEngine(state: s)
    }

    @Test func socketsFollowTheBestPickaxeTierEver() {
        #expect(engine(pickaxe: 0).socketCount == 1)
        #expect(engine(pickaxe: 24).socketCount == 1)
        #expect(engine(pickaxe: 25).socketCount == 2, "Stone pickaxe")
        #expect(engine(pickaxe: 200).socketCount == Forge.maxSockets)
        var s = GameState(seed: 32)
        s.depth = 510; s.maxDepth = 510; s.levels = [.pickaxe: 60]
        let e = GameEngine(state: s)
        e.rebirth()
        #expect(e.level(.pickaxe) == 0)
        #expect(e.socketCount == 3, "the best tier is remembered across the Rebirth")
    }

    @Test func forgeNeedsGrenna() {
        let e = engine(found: [.quartz: 10], smith: false)
        #expect(!e.isForgeOpen)
        #expect(!e.canInlay(.quartz, socket: 0))
        #expect(Hire.smith.depth == 150)
    }

    @Test func collectionLimitsTotalGradesOfAType() {
        let e = engine(found: [.quartz: 14, .ruby: 5])
        #expect(Forge.cost(.quartz, grade: 1) == Big(10))
        #expect(Forge.cost(.ruby, grade: 2) == Big(60))
        #expect(e.supportedGrades(.quartz) == 1, "15 finds are needed for two grades")
        #expect(e.inlay(.quartz, socket: 0))
        #expect(!e.canInlay(.quartz, socket: 0), "grade 2 needs 15 quartz found")
        #expect(!e.canInlay(.quartz, socket: 1), "and so does a second quartz socket")
        #expect(e.findsMissing(.quartz, socket: 1) == 1)
        #expect(e.inlay(.ruby, socket: 1))
        #expect(e.state.gems.isApproximately(Big(1e6 - 10 - 20)))
    }

    @Test func bonusesApply() {
        let e = engine(found: [.quartz: 100, .ruby: 100, .sapphire: 100, .emerald: 100, .amethyst: 100, .diamond: 100], gems: 1e9)
        let swings = e.swingsPerSecond, dmg = e.damagePerSwing, chance = e.baseGemChance, value = e.gemValueMultiplier
        e.inlay(.quartz, socket: 0); e.inlay(.quartz, socket: 0)                  // grade 2
        #expect(abs((e.swingsPerSecond / swings).doubleValue - 1.08) < 1e-9)
        e.inlay(.ruby, socket: 1)
        #expect(abs((e.damagePerSwing / dmg).doubleValue - 1.05) < 1e-9)
        e.emptySocket(1); e.inlay(.sapphire, socket: 1); e.inlay(.sapphire, socket: 1)
        #expect(abs(e.critChance - 0.02) < 1e-12)
        #expect(abs((e.damagePerSwing / dmg).doubleValue - 1.08) < 1e-9, "2% crits at ×5 average +8%")
        e.emptySocket(1); e.inlay(.emerald, socket: 1)
        #expect(abs(e.baseGemChance - chance - 0.004) < 1e-12)
        e.emptySocket(1); e.inlay(.amethyst, socket: 1)
        #expect(abs((e.gemValueMultiplier / value).doubleValue - 1.08) < 1e-9)
        e.emptySocket(1); e.inlay(.diamond, socket: 1)
        #expect(abs((e.damagePerSwing / dmg).doubleValue - 1.04) < 1e-9)
        #expect(abs((e.gemValueMultiplier / value).doubleValue - 1.04) < 1e-9)
    }

    @Test func emptyingAndSwappingGiveHalfBack() {
        let e = engine(found: [.ruby: 50, .quartz: 50], gems: 1000)
        e.inlay(.ruby, socket: 0); e.inlay(.ruby, socket: 0)                      // 20 + 60
        #expect(e.state.gems == Big(920))
        #expect(e.emptySocket(0))
        #expect(e.state.gems == Big(960), "half of 80 back")
        e.inlay(.ruby, socket: 0)                                                  // −20
        #expect(e.inlay(.quartz, socket: 0), "a swap empties the socket first")  // +10, −10
        #expect(e.state.gems == Big(940))
        #expect(e.inlay(at: 0) == Inlay(gem: .quartz, grade: 1))
    }

    @Test func inlaysSurviveRebirthAndSaving() throws {
        var s = GameState(seed: 33)
        s.depth = 505; s.maxDepth = 505; s.levels = [.pickaxe: 30]
        s.hires = [.smith]; s.gems = Big(500); s.gemsFound = [.ruby: 20]
        let e = GameEngine(state: s)
        #expect(e.inlay(.ruby, socket: 1))
        e.rebirth()
        #expect(e.inlay(at: 1) == Inlay(gem: .ruby, grade: 1))
        let st = try SaveCodec.decode(SaveCodec.encode(e.state)).get().state
        #expect(st.sockets == [1: Inlay(gem: .ruby, grade: 1)])
        #expect(st.bestPickaxeLevel == 30)
    }

    /// v5 files have no Forge fields: they load with their checksum intact.
    @Test func loadsVersion5Saves() throws {
        var s = GameState(seed: 34)
        s.depth = 80; s.maxDepth = 80; s.dwarfLevels = [0: 2]
        let json = try #require(String(data: try SaveCodec.encode(s), encoding: .utf8))
        #expect(!json.contains("\"sockets\"") && !json.contains("\"bestPickaxeLevel\""))
        let v5 = json.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 5")
        let st = try SaveCodec.decode(Data(v5.utf8)).get().state
        #expect(st.dwarfLevels == [0: 2] && st.sockets.isEmpty)
    }

    /// Layers broken in bulk (offline, very high DPS) grow the collection by type, not only Quartz.
    @Test func bulkFindsGrowTheWholeCollection() {
        var s = GameState(seed: 35)
        s.depth = 300; s.maxDepth = 300
        s.levels = [.pickaxe: 120, .squad: 100, .lantern: 20, .dynamite: 5]
        let e = GameEngine(state: s)
        e.markSaved(Date(timeIntervalSince1970: 0))
        e.applyOffline(now: Date(timeIntervalSince1970: 8 * 3600))
        #expect(e.state.gemsFound[.ruby, default: 0] > 0)
        #expect(e.state.gemsFound[.emerald, default: 0] > 0)
    }

    /// The idle player with Tavern and Forge: the first 500 m comes in about half a day.
    @Test func forgePacing() {
        func reach500(forge: Bool) -> (time: Double, sockets: [Int: Inlay]) {
            let e = GameEngine(state: GameState(seed: 11))
            var t = 0.0
            while t < 2 * 86400, e.state.maxDepth < Rebirth.minDepth {
                let dt = t < 1800 ? 1.0 : (t < 7200 ? 5 : 30)
                e.tick(dt); t += dt
                for c in e.state.contracts where c.isComplete(e.state) { e.claimContract(c.id) }
                e.spendGreedily(tavern: true, forge: forge)
            }
            return (t, e.state.sockets)
        }
        let tavern = reach500(forge: false), forge = reach500(forge: true)
        print("FORGE 500 m after \(NumberFormat.duration(forge.time)) (Tavern only: \(NumberFormat.duration(tavern.time))) · sockets \(forge.sockets.sorted { $0.key < $1.key }.map { "\($0.value.gem.name) \($0.value.grade)" }.joined(separator: ", "))")
        #expect(forge.time < tavern.time, "the Forge speeds the run up")
        #expect((9 * 3600...18 * 3600).contains(forge.time), "about half a day")
        #expect(!forge.sockets.isEmpty)
    }
}

@Suite("Companion") @MainActor
struct CompanionTests {
    @Test func spendBestClaimsAndBuysWhatTheGreedyPlayerWould() {
        var s = GameState(seed: 41)
        s.pixels = Big(5000); s.gems = Big(30)
        let e = GameEngine(state: s)
        let preview = e.spendPreview()
        #expect(e.state.pixels == Big(5000), "the preview buys nothing")
        let r = e.spendBest()
        #expect(r == preview)
        #expect(r.purchases > 0)
        #expect(r.savingFor != nil, "it stops when the best buy is out of reach")
        #expect(e.spendBest().purchases == 0, "nothing left to buy right after")
    }

    @Test func attentionWhenSomethingIsWaiting() {
        var s = GameState(seed: 42)
        let quiet = GameEngine(state: s)
        #expect(!quiet.needsAttention)
        s.depth = 505; s.maxDepth = 505
        #expect(GameEngine(state: s).needsAttention, "Rebirth ready")
    }

    /// A companion game is opened every couple of hours: each opening spends with "Spend best", drinks a round
    /// and sends Maggra on a short scout once she is hired.
    /// Several purchases must be waiting each time, and the ale must be ready again.
    @Test func companionPacing() {
        let e = GameEngine(state: GameState(seed: 11))
        var t = 0.0
        var openings: [(time: Double, purchases: Int, contracts: Int)] = []
        let gap: Double = 7200
        while t < 4.0 * 86400.0 {
            var w = 0.0
            while w < gap { let dt = t + w < 1800 ? 1.0 : 10; e.tick(dt); w += dt }
            t += gap
            #expect(!e.isAleActive && e.state.aleCooldown == 0, "the ale is ready again at every opening")
            let r = e.spendBest()
            openings.append((t, r.purchases, r.contractsClaimed))
            if e.canRebirth, e.shardsOnOffer >= max(1, 2 * e.state.lifetimeShards) { e.rebirth(); e.spendBest() }
            e.drinkAle()
            if e.canStartExpedition { e.startExpedition(.short) }
        }
        /// Median purchases waiting over the openings around `day`.
        func at(_ day: Double) -> (purchases: Int, contracts: Int) {
            let o = openings.filter { $0.time > (day - 0.25) * 86400 && $0.time <= (day + 0.25) * 86400 }
            let sorted = o.map(\.purchases).sorted()
            return (sorted.isEmpty ? 0 : sorted[sorted.count / 2], o.map(\.contracts).reduce(0, +))
        }
        print("COMPANION purchases waiting after 2 h, by opening: \(openings.map { "\($0.purchases)" }.joined(separator: " "))")
        print("COMPANION contracts claimed per opening: \(openings.map { "\($0.contracts)" }.joined(separator: " ")) · rebirths \(e.state.rebirths)")
        print("COMPANION collection after 4 days: \(GemType.allCases.map { "\($0.name) \(e.state.gemsFound[$0, default: 0])" }.joined(separator: ", ")) · expeditions \(e.state.expeditionSerial) · sockets \(e.state.sockets.sorted { $0.key < $1.key }.map { "\($0.value.gem.name) \($0.value.grade)" }.joined(separator: ", "))")
        for day in [1.0, 2, 3] {
            #expect(at(day).purchases >= 3, "a typical opening after 2 h finds at least 3 purchases on day \(Int(day))")
        }
    }
}

@Suite("Auto Spend best") @MainActor
struct AutoSpendTests {
    @Test func runsTheWholeVillage() {
        var s = GameState(seed: 61)
        s.depth = 520; s.maxDepth = 520
        s.levels = [.pickaxe: 110, .squad: 90, .cart: 70, .lantern: 12, .geologist: 8]
        s.dwarfLevels = [0: 3]
        s.pixels = Hire.allCases.reduce(Big.zero) { $0 + $1.cost } * Big(4)
        s.gems = Big(5000); s.shards = 5; s.lifetimeShards = 5
        s.gemsFound = [.quartz: 100, .ruby: 50]
        let e = GameEngine(state: s)
        var r = SpendReport()
        for _ in 0..<400 { e.tick(AutoSpend.interval); r.merge(e.autoSpend()) }
        #expect(e.state.hires == Set(Hire.allCases))
        #expect(!e.state.sockets.isEmpty, "gems are inlaid")
        #expect(e.level(.elevator) > 0)
        #expect(e.dwarfLevel(3) > 0, "Bofrik trains when it is small change")
        #expect(!e.state.shardTree.isEmpty && !ShardNode.allCases.contains { e.canBuy($0) })
        #expect(r.rounds > 0 && r.expeditionsSent > 1 && r.contractsClaimed > 0)
        #expect(r.expedition != nil, "the pack was opened")
        #expect(e.state.rebirths == 0 && e.canRebirth, "the Rebirth stays a choice of the player")
    }

    @Test func pausedDoesNothing() {
        var s = GameState(seed: 62)
        s.pixels = Big(1e6)
        let e = GameEngine(state: s)
        e.isPaused = true
        #expect(e.autoSpend() == SpendReport())
        #expect(e.state.pixels == Big(1e6))
    }

    /// First run with everything automatic, against the greedy player who only presses "Spend best".
    @Test func autoPacing() {
        func run(auto: Bool) -> (reach: Double, hires: [String], report: SpendReport) {
            let e = GameEngine(state: GameState(seed: 11))
            var t = 0.0, hires: [String] = [], r = SpendReport()
            while t < 2 * 86400, e.state.maxDepth < Rebirth.minDepth {
                e.tick(AutoSpend.interval); t += AutoSpend.interval
                let n = e.state.hires.count
                r.merge(auto ? e.autoSpend() : e.spendBest())
                if e.state.hires.count > n { hires.append(NumberFormat.duration(t)) }
            }
            return (t, hires, r)
        }
        let hand = run(auto: false), auto = run(auto: true)
        print("AUTO 500 m after \(NumberFormat.duration(auto.reach)) (Spend best only: \(NumberFormat.duration(hand.reach))) · hires \(auto.hires) vs \(hand.hires) · rounds \(auto.report.rounds) · expeditions \(auto.report.expeditionsSent)")
        #expect(auto.reach < hand.reach, "never worse than pressing Spend best all the time")
        #expect(auto.reach > 7 * 3600, "still a slow game: the first Rebirth takes most of a working day")
    }
}

@Suite("Guardians") @MainActor
struct GuardianTests {
    func engine(depth: Int, best: Int = 0) -> GameEngine {
        var s = GameState(seed: 81)
        s.depth = depth; s.maxDepth = depth; s.bestDepth = best
        return GameEngine(state: s)
    }

    @Test func oneEveryHundredMeters() {
        #expect(Guardian.at(0) == nil && Guardian.at(99) == nil && Guardian.at(150) == nil)
        #expect(Guardian.at(100) == .troll && Guardian.at(200) == .golem && Guardian.at(500) == .wyrm && Guardian.at(1000) == .warden)
        #expect(Guardian.next(from: 0) == 100 && Guardian.next(from: 100) == 100 && Guardian.next(from: 101) == 200)
        let e = engine(depth: 100)
        #expect((e.currentHP / Balance.hp(depth: 100)).doubleValue.rounded() == Guardian.toughness)
    }

    @Test func fallsOnceForTheRelicAndAlwaysForTheGems() {
        let e = engine(depth: 100)
        var felled: [(Int, Relic?)] = []
        e.addListener { if case let .guardianFelled(_, depth, relic, loot) = $0 { felled.append((depth, relic)); #expect(loot.found.values.reduce(0, +) == Guardian.finds) } }
        #expect(!e.has(.knuckle))
        e.applyDamage(e.currentHP * 1.0001)
        #expect(e.state.depth == 101 && e.has(.knuckle) && e.relicsFound == 1)
        let again = engine(depth: 100, best: 300)
        again.addListener { if case let .guardianFelled(_, depth, relic, _) = $0 { felled.append((depth, relic)) } }
        #expect(again.relicsFound == 2, "the one at the deepest point still stands")
        again.applyDamage(again.currentHP * 1.0001)
        #expect(felled.map(\.0) == [100, 100] && felled.map(\.1) == [.knuckle, nil])
    }

    @Test func clicksCountTwiceAndDoNotSpill() {
        let e = engine(depth: 100)
        e.manualHit()
        #expect(e.state.layerDamage.isApproximately(e.manualHitDamage * 2))
        let f = engine(depth: 100)
        let left = f.currentHP * 0.001
        f.applyDamage(f.currentHP - left)
        f.applyDamage(left * 3, guardianFactor: 2)
        #expect(f.state.depth == 101)
        #expect(f.state.layerDamage.isApproximately(left * 2.5, tolerance: 1e-3), "half of the first layer went to the guardian")
    }

    /// Breaking in bulk (time away, huge explosions) meets the same guardians as breaking one by one.
    @Test func bulkStopsAtGuardians() {
        let e = engine(depth: 95)
        let toGuardian = Balance.hpSum(from: 95, count: 5)
        #expect(e.breakable(toGuardian * 1.001).layers == 5)
        #expect(e.breakable(toGuardian + e.layerHP(100) * 0.99).guardians.isEmpty)
        let past = e.breakable(toGuardian + e.layerHP(100) + Balance.hp(depth: 101) * 1.5)
        #expect(past.layers == 7 && past.guardians == [100])
        let far = e.breakable(Balance.hpSum(from: 95, count: 400) * 40)
        #expect(far.guardians == [100, 200, 300, 400, 500])
        #expect(far.hp.isApproximately((95..<(95 + far.layers)).reduce(Big.zero) { $0 + e.layerHP($1) }))
        let g = engine(depth: 95)
        g.markSaved(Date().addingTimeInterval(-8 * 3600))
        g.applyOffline()
        #expect(g.state.depth >= 95)
    }

    @Test func relicsChangeTheirRule() {
        let none = engine(depth: 10), all = engine(depth: 10, best: 1001)
        #expect(none.relicsFound == 0 && all.relicsFound == 10)
        #expect((all.manualHitDamage / none.manualHitDamage).doubleValue == 2)
        #expect(all.finds(of: Expedition.short) == 4 && none.finds(of: Expedition.short) == 3)
        #expect(all.finds(of: WorkShift.short) == 3 && none.finds(of: WorkShift.short) == 2)
        #expect(all.refundShare == 1 && none.refundShare == 0.5)

        var s = GameState(seed: 82)
        s.depth = 600; s.maxDepth = 600; s.gems = Big(101); s.dwarfLevels = [0: 9, 1: 1]
        let plain = GameEngine(state: s)
        plain.rebirth()
        #expect(plain.state.gems.isZero && plain.state.dwarfLevels.isEmpty && plain.isAleActive, "600 m holds the horn only")
        s.bestDepth = 1001
        let rich = GameEngine(state: s)
        rich.rebirth()
        #expect(rich.state.gems.doubleValue == 50 && rich.state.dwarfLevels == [0: 4])

        // Long Fuse: the explosion counts as a hit.
        var d = GameState(seed: 83)
        d.bestDepth = 401; d.maxDepth = 200; d.depth = 200; d.levels[.dynamite] = 1
        let boom = GameEngine(state: d)
        for _ in 0..<31 { boom.tick(1) }
        #expect(boom.state.manualHits == 1)
    }

    /// How long the crew takes on each guardian, playing "Spend best" all the time.
    @Test func guardianPacing() {
        let e = GameEngine(state: GameState(seed: 11))
        var t = 0.0, met: [Int: Double] = [:], fights: [String] = [], longest = 0.0, ancient = 0.0
        while t < 86400, e.state.maxDepth <= 500 {
            if e.guardian != nil, met[e.state.depth] == nil { met[e.state.depth] = t }
            let d = e.state.depth
            e.tick(10); t += 10
            e.spendBest()
            if let start = met[d], e.state.depth != d {
                fights.append("\(d) m \(NumberFormat.duration(t - start))")
                if Ancient.isAt(d) { ancient = t - start } else { longest = max(longest, t - start) }
            }
        }
        print("GUARDIANS \(fights.joined(separator: " · "))")
        #expect(e.relicsFound == 5)
        #expect(longest < 2 * 3600, "an event, not a wall")
        #expect(ancient > longest && ancient < 5 * 3600, "an ancient one is a bigger event, unprepared too")
    }
}

@Suite("Work shifts") @MainActor
struct ShiftTests {
    func engine() -> GameEngine {
        var s = GameState(seed: 71)
        s.depth = 100; s.maxDepth = 100; s.bestDepth = 600
        return GameEngine(state: s)
    }

    @Test func aFullShiftPaysRareGems() {
        let e = engine()
        #expect(WorkShift.short.finds == 2 && WorkShift.long.finds == 4)
        #expect(e.startShift(.short))
        #expect(!e.startShift(.long), "one shift at a time")
        for _ in 0..<149 { e.tick(10) }
        #expect(e.isOnShift && !e.isShiftOver)
        e.tick(10)
        #expect(e.isShiftOver && e.needsAttention && e.shiftProgress == 1)
        let before = e.state.gems, found = e.state.gemsFound
        let loot = e.endShift()
        #expect(loot?.found.values.reduce(0, +) == 2)
        #expect(loot?.found[.quartz] == nil && loot?.found[.ruby] == nil, "rare gems only")
        #expect(e.state.gems.isApproximately(before + (loot?.gems ?? .zero)))
        #expect(e.state.gemsFound != found)
        #expect(e.state.shiftsDone == 1 && e.state.shiftSeconds == 1500 && e.currentShift == nil)
    }

    @Test func endingEarlyKeepsWhatWasEarned() {
        let e = engine()
        e.startShift(.long)
        e.tick(700)
        #expect(e.endShift() == nil && e.currentShift == nil, "too early for a gem, but no penalty")
        e.startShift(.long)
        for _ in 0..<80 { e.tick(10) }
        #expect(e.endShift()?.found.values.reduce(0, +) == 1)
        #expect(e.state.shiftsDone == 0 && e.state.shiftSeconds == 1500)
    }

    @Test func pausesWithTheGameAndCountsWhileAway() {
        let e = engine()
        e.startShift(.short)
        e.isPaused = true
        e.tick(600)
        #expect(e.state.shiftRemaining == 1500)
        e.isPaused = false
        let now = Date()
        e.markSaved(now.addingTimeInterval(-3600))
        e.applyOffline(now: now)
        #expect(e.isShiftOver)
    }

    /// The button plays the same round as the automatic player, also with the game paused.
    @Test func theButtonPlaysTheAutomaticRound() {
        var s = GameState(seed: 74)
        s.depth = 480; s.maxDepth = 480; s.bestDepth = 480
        s.pixels = Big(1e15); s.gems = Big(1e6); s.shards = 10; s.lifetimeShards = 10
        s.hires = Set(Hire.allCases)
        let hand = GameEngine(state: s), auto = GameEngine(state: s)
        // The journal writes down the second: the same one for both.
        let clock = Date()
        (hand.now, auto.now) = ({ clock }, { clock })
        let r = hand.autoSpend(byHand: true)
        #expect(r == auto.autoSpend() && hand.state == auto.state)
        #expect(r.expeditionsSent == 1 && hand.state.shards < 10 && hand.level(.elevator) == auto.level(.elevator))
        let paused = GameEngine(state: s)
        paused.isPaused = true
        #expect(paused.autoSpend().purchases == 0 && paused.autoSpend(byHand: true).purchases > 0)
    }

    @Test func spendBestCollectsAndAutoLeavesTheSignal() {
        let e = engine()
        e.startShift(.short)
        for _ in 0..<150 { e.tick(10) }
        #expect(e.autoSpend().shift == nil && e.isShiftOver)
        #expect(e.autoSpend(byHand: true).shift != nil && e.currentShift == nil)
    }

    @Test func survivesRebirthSavingAndV7Loads() throws {
        var s = GameState(seed: 72)
        s.depth = 600; s.maxDepth = 600
        let e = GameEngine(state: s)
        e.startShift(.long)
        e.tick(60)
        e.rebirth()
        let st = try SaveCodec.decode(SaveCodec.encode(e.state)).get().state
        #expect(st.shiftLength == 3000 && st.shiftRemaining == 2940 && st.shiftSerial == 1)

        var old = GameState(seed: 73)
        old.expeditionSerial = 3
        let json = try #require(String(data: try SaveCodec.encode(old), encoding: .utf8))
        #expect(!json.contains("\"shift"))
        let v7 = json.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 7")
        #expect(try SaveCodec.decode(Data(v7.utf8)).get().state.expeditionSerial == 3)
    }

    /// Eight long shifts every day must not turn into a second income: at most a little faster than without.
    @Test func shiftPacing() {
        func run(shifts: Bool) -> (reach: Double, finds: Int, shifts: Int) {
            let e = GameEngine(state: GameState(seed: 11))
            var t = 0.0
            while t < 2 * 86400, e.state.maxDepth < Rebirth.minDepth {
                e.tick(10); t += 10
                e.spendBest()
                if shifts, t < 8 * 3600, e.currentShift == nil { e.startShift(.long) }
            }
            return (t, e.state.gemFinds, e.state.shiftsDone)
        }
        let without = run(shifts: false), with = run(shifts: true)
        print("SHIFTS 500 m after \(NumberFormat.duration(with.reach)) (without: \(NumberFormat.duration(without.reach))) · shifts \(with.shifts) · finds \(with.finds) vs \(without.finds)")
        #expect(with.reach > without.reach * 0.85, "a treat, not a second income")
    }
}

@Suite("Expeditions") @MainActor
struct ExpeditionTests {
    func engine(deepest: Int = 600, scout: Bool = true) -> GameEngine {
        var s = GameState(seed: 51)
        s.depth = 100; s.maxDepth = 100; s.bestDepth = deepest
        if scout { s.hires = [.scout] }
        return GameEngine(state: s)
    }

    @Test func needsMaggra() {
        let e = engine(scout: false)
        #expect(!e.startExpedition(.short))
        #expect(Hire.scout.depth == 450)
    }

    @Test func oneAtATimeAndThePackWaits() {
        let e = engine()
        e.choose(Tunnel.mainShaft)
        #expect(e.startExpedition(.deep))
        #expect(!e.startExpedition(.short), "one expedition at a time")
        #expect(e.claimExpedition() == nil, "not back yet")
        #expect(!e.needsAttention)
        for _ in 0..<(4 * 3600 / 10) { e.tick(10) }
        #expect(e.isExpeditionBack)
        #expect(e.needsAttention, "the menu bar dot lights up")
        e.tick(3600)
        #expect(e.isExpeditionBack, "the pack waits")
        let before = e.state.gems
        let loot = try! #require(e.claimExpedition())
        #expect(loot.found.values.reduce(0, +) == Expedition.deep.finds)
        #expect(e.state.gems.isApproximately(before + loot.gems))
        #expect(e.canStartExpedition)
    }

    @Test func onlyRareGemsValuedAtTheDeepestPoint() {
        let e = engine(deepest: 800)
        e.startExpedition(.night)
        let loot = try! #require(e.expeditionLoot())
        #expect(loot.found[.quartz] == nil && loot.found[.ruby] == nil)
        let expected = loot.found.reduce(Big.zero) { $0 + e.gemValue($1.key, depth: 800) * Big(Double($1.value)) }
        #expect(loot.gems.isApproximately(expected))
        #expect(e.expeditionLoot() == loot, "deterministic")
        let shallow = engine(deepest: 0)
        shallow.startExpedition(.night)
        #expect(shallow.expeditionLoot()!.gems < loot.gems, "deeper records, richer packs")
    }

    @Test func expeditionsCountRealTimeWithoutTheOfflineCap() {
        let e = engine()
        e.startExpedition(.night)
        let t0 = Date(timeIntervalSince1970: 1_000_000)
        e.markSaved(t0)
        e.applyOffline(now: t0 + 30 * 3600)
        #expect(e.offlineCap < 30 * 3600)
        #expect(e.isExpeditionBack)
    }

    @Test func spendBestOpensThePack() {
        let e = engine()
        e.startExpedition(.short)
        e.tick(3601)
        let r = e.spendBest()
        #expect(r.expedition != nil)
        #expect(!e.isExpeditionBack)
        #expect(e.state.gemsFound.values.reduce(0, +) >= Expedition.short.finds)
    }

    @Test func expeditionSurvivesSavingAndV6Loads() throws {
        let e = engine()
        e.startExpedition(.deep)
        e.tick(600)
        let st = try SaveCodec.decode(SaveCodec.encode(e.state)).get().state
        #expect(st.expeditionLength == Expedition.deep.length && st.expeditionSerial == 1)
        #expect(abs(st.expeditionRemaining - (Expedition.deep.length - 600)) < 1e-6)

        var old = GameState(seed: 52)
        old.sockets = [0: Inlay(gem: .ruby, grade: 1)]
        let json = try #require(String(data: try SaveCodec.encode(old), encoding: .utf8))
        #expect(!json.contains("\"expedition"))
        let v6 = json.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 6")
        #expect(try SaveCodec.decode(Data(v6.utf8)).get().state.sockets == old.sockets)
    }
}
