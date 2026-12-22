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
        #expect((Big(5) - Big(9)).isZero, "la sottrazione satura a zero")
        #expect((Big(3) * Big(4)).doubleValue == 12)
        #expect((Big(1) / Big(4)).doubleValue == 0.25)
        #expect((Big(log10: 400) + Big(1)) == Big(log10: 400), "differenze enormi: vince il maggiore")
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

@Suite("Formattazione")
struct FormatTests {
    @Test func shortNumbers() {
        #expect(NumberFormat.short(Big(0)) == "0")
        #expect(NumberFormat.short(Big(999)) == "999")
        #expect(NumberFormat.short(Big(1234)) == "1,23K")
        #expect(NumberFormat.short(Big(12_345_678)) == "12,3M")
        #expect(NumberFormat.short(Big(999_999)) == "999K", "si tronca, mai 1000K")
        #expect(NumberFormat.short(Big(log10: 15)) == "1,00aa")
        #expect(NumberFormat.short(Big(log10: 18.5)) == "3,16ab")
        #expect(NumberFormat.short(Big(log10: 5000)).contains("e5000"))
    }

    @Test func rates() {
        #expect(NumberFormat.rate(Big(105)) == "105")
        #expect(NumberFormat.rate(Big(1234)) == "1,23K")
        #expect(NumberFormat.rate(Big(12.34)) == "12,3")
        #expect(NumberFormat.rate(Big(1.234)) == "1,23")
        #expect(NumberFormat.rate(Big(0.01234)) == "0,0123")
        #expect(NumberFormat.rate(Big(0)) == "0")
    }

    @Test func durations() {
        #expect(NumberFormat.duration(42) == "42 s")
        #expect(NumberFormat.duration(3 * 3600 + 5 * 60) == "3 h 05 min")
    }
}

@Suite("Bilanciamento")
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

    @Test func costsInflateWithEveryPurchase() {
        let pick = UpgradeSpec.spec(.pickaxe)
        let a = pick.cost(level: 0, purchases: 0)
        let b = pick.cost(level: 0, purchases: 1)
        #expect(b > a)
        #expect(pick.cost(level: 3, purchases: 0, count: 2) == pick.cost(level: 3, purchases: 0) + pick.cost(level: 4, purchases: 1))
    }

    /// Bug segnalato: con 4,3 gemme il saldo mostrava "4" e il Piccone (4,68) mostrava "4", ma non si poteva comprare.
    @Test func displayedPriceMatchesAffordability() {
        for id in UpgradeID.allCases {
            let spec = UpgradeSpec.spec(id)
            for level in 0..<30 {
                for purchases in [0, 1, 2, 7, 40, 200] {
                    let c = spec.cost(level: level, purchases: purchases)
                    #expect(abs(c.doubleValue - c.doubleValue.rounded()) <= c.doubleValue * 1e-12, "costo intero")
                    // Saldo appena sotto il prezzo: a schermo deve risultare minore del prezzo.
                    let almost = c - Big(0.3)
                    #expect(NumberFormat.short(almost) != NumberFormat.short(c) || c.exponent >= 3)
                }
            }
        }
        #expect(UpgradeSpec.spec(.pickaxe).cost(level: 0, purchases: 0) == Big(3))
        #expect(UpgradeSpec.spec(.pickaxe).cost(level: 1, purchases: 2) == Big(5))
    }

    @Test func lanternChanceIsBounded() {
        #expect(Balance.gemChance(lanternLevel: 0) == 0.02)
        #expect(Balance.gemChance(lanternLevel: 10_000) <= 0.2 + 1e-9)
    }

    @Test func biomesAreEndless() {
        #expect(Biome.at(depth: 0).name == "Terriccio")
        #expect(Biome.at(depth: 199).name == "Roccia")
        #expect(Biome.at(depth: 200).name == "Caverne di cristallo")
        #expect(Biome.at(depth: 1500).name == "Nucleo antico")
        #expect(Biome.at(depth: 2000).name == "Roccia II")
        #expect(Biome.at(depth: 3260).name == "Caverne di cristallo III")
    }
}

@Suite("Motore")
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

    @Test func buyingSpendsGemsAndRaisesLevel() {
        var s = GameState(seed: 1)
        s.gems = 100
        let e = GameEngine(state: s)
        let price = e.cost(.pickaxe)
        #expect(e.buy(.pickaxe))
        #expect(e.level(.pickaxe) == 1)
        #expect(e.state.gems.isApproximately(Big(100) - price))
        #expect(!e.buy(.drill), "la trivella si sblocca a 100 m")
        let n = e.maxAffordable(.squad)
        #expect(n > 0)
        #expect(e.buy(.squad, count: n))
        #expect(!e.buy(.squad), "dopo MAX non resta abbastanza")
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

    /// Bug segnalato: dopo vari acquisti i px/s restavano "1" (1,05^n troncato all'intero).
    /// Ogni livello di un potenziamento di reddito deve cambiare i valori al secondo mostrati.
    @Test func everyPurchaseIsVisible() {
        var s = GameState(seed: 8)
        s.maxDepth = 1000
        s.gems = Big(log10: 30)
        let e = GameEngine(state: s)
        #expect(NumberFormat.rate(e.pixelsPerSecond) == "100")
        for id: UpgradeID in [.pickaxe, .squad, .cart, .drill, .dynamite, .pickaxe, .squad, .cart] {
            for _ in 0..<5 {
                let px = NumberFormat.rate(e.pixelsPerSecond)
                let gems = NumberFormat.rate(e.expectedGemsPerSecond)
                #expect(e.buy(id))
                #expect(NumberFormat.rate(e.pixelsPerSecond) != px, "px/s invariati dopo \(id)")
                #expect(NumberFormat.rate(e.expectedGemsPerSecond) != gems, "gemme/s invariate dopo \(id)")
            }
        }
        for id: UpgradeID in [.lantern, .geologist] {
            let gems = NumberFormat.rate(e.expectedGemsPerSecond)
            #expect(e.buy(id))
            #expect(NumberFormat.rate(e.expectedGemsPerSecond) != gems, "gemme/s invariate dopo \(id)")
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

    /// Ritmo endless: giocatore "greedy" che compra il miglior rapporto guadagno/costo.
    /// La progressione non deve né esplodere né bloccarsi.
    @Test func endlessPacing() {
        let e = GameEngine(state: GameState(seed: 11))
        var t = 0.0
        var checkpoints: [Double: Int] = [:]
        let marks: [Double] = [3600, 86400, 7 * 86400]
        var mi = 0
        while t < 7 * 86400 {
            let dt = t < 3600 ? 1.0 : 30.0
            e.tick(dt)
            t += dt
            greedyBuy(e)
            if mi < marks.count, t >= marks[mi] {
                checkpoints[marks[mi]] = e.state.depth
                mi += 1
            }
        }
        let h1 = checkpoints[3600] ?? 0, d1 = checkpoints[86400] ?? 0, w1 = checkpoints[7 * 86400] ?? 0
        print("RITMO 1h=\(h1) 1g=\(d1) 7g=\(w1) acquisti=\(e.state.purchases) livelli=\(e.state.levels)")
        #expect((15...200).contains(h1), "1 h: \(h1) m")
        #expect((150...900).contains(d1), "1 g: \(d1) m")
        #expect((700...4000).contains(w1), "7 g: \(w1) m")
    }

    private func greedyBuy(_ e: GameEngine) {
        while true {
            var best: (UpgradeID, Double)?
            for id in UpgradeID.allCases where e.isUnlocked(id) && id != .elevator {
                let c = e.cost(id)
                guard c <= e.state.gems else { continue }
                let gain: Double = id == .lantern
                    ? log(Balance.gemChance(lanternLevel: e.level(id) + 1) / Balance.gemChance(lanternLevel: e.level(id)))
                    : log(Balance.costInflation)
                let score = gain / (c / e.state.gems).doubleValue
                if best == nil || score > best!.1 { best = (id, score) }
            }
            guard let (id, _) = best else { return }
            e.buy(id)
        }
    }
}

@Suite("Salvataggi")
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

    /// v1 → v2: danno e HP ×100, quindi lo strato a metà resta a metà e i pixel crescono ×100.
    @Test func migratesV1() throws {
        var s = GameState(seed: 5)
        s.depth = 40; s.maxDepth = 40
        s.layerDamage = Big(12)
        s.totalPixels = Big(3000)
        s.gems = Big(77)
        let v2 = try #require(String(data: try SaveCodec.encode(s), encoding: .utf8))
        let v1 = v2.replacingOccurrences(of: "\"version\" : 2", with: "\"version\" : 1")
        let file = try SaveCodec.decode(Data(v1.utf8)).get()
        #expect(file.version == 2)
        #expect(file.state.layerDamage.isApproximately(Big(1200)))
        #expect(file.state.totalPixels.isApproximately(Big(300_000)))
        #expect(file.state.gems.isApproximately(Big(77)))
        #expect(try SaveCodec.decode(Data(v2.utf8)).get().state.layerDamage.isApproximately(Big(12)), "v2 non si migra")
    }

    @Test func rejectsBadFiles() throws {
        let good = try SaveCodec.encode(GameState(seed: 1))
        var json = try #require(String(data: good, encoding: .utf8))
        json = json.replacingOccurrences(of: "\"depth\" : 0", with: "\"depth\" : 5")
        #expect(throws: SaveError.tampered) { try SaveCodec.decode(Data(json.utf8)).get() }
        #expect(throws: SaveError.notJSON) { try SaveCodec.decode(Data("ciao".utf8)).get() }
        #expect(throws: SaveError.notMacMiner) { try SaveCodec.decode(Data("{\"app\":\"Altro\"}".utf8)).get() }
        let future = String(data: good, encoding: .utf8)!.replacingOccurrences(of: "\"version\" : 2", with: "\"version\" : 9")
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
