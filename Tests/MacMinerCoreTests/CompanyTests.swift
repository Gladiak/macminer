import Foundation
import Observation
import Testing

@testable import MacMinerCore

/// Pip, the journal, the lost pages and the visits.
@Suite("Company") @MainActor
struct CompanyTests {
    func engine(depth: Int = 0, _ change: (inout GameState) -> Void = { _ in }) -> GameEngine {
        var s = GameState(seed: 95)
        s.depth = depth; s.maxDepth = depth
        change(&s)
        return GameEngine(state: s)
    }

    // MARK: Pip

    @Test func friendshipOnlyGrows() {
        let e = engine()
        var day = Date(timeIntervalSince1970: 1_800_000_000)
        e.now = { day }
        e.greetPip(); e.greetPip()
        #expect(e.state.pipBond == 2, "one greeting a day")
        for _ in 0..<10 { e.petPip() }
        #expect(e.state.pipBond == 5 && e.pipLevel == 1, "three caresses a day count")
        #expect(e.state.journal.last?.kind == .pip)
        day += 30 * 86400
        e.greetPip()
        #expect(e.state.pipBond == 7, "a month away takes nothing back")
        e.startShift(.short)
        for _ in 0..<151 { e.tick(10) }
        e.endShift()
        #expect(e.state.pipBond == 9)
    }

    @Test func plumageAndName() {
        let e = engine { $0.pipBond = 12 }
        #expect(e.canWear(.canary) && e.canWear(.moss) && !e.canWear(.robin))
        e.wear(.robin)
        #expect(e.state.plumage == .canary)
        e.wear(.moss)
        #expect(e.state.plumage == .moss)
        e.renamePip("  Bartholomew the Bird  ")
        #expect(e.state.pipName == "Bartholomew ".prefix(12))
        e.renamePip("   ")
        #expect(e.state.pipName == "Pip")
        #expect(Pip.steps == Pip.steps.sorted() && Pip.steps.count == Plumage.allCases.count && Pip.titles.count == Pip.steps.count)
        #expect(engine { $0.pipBond = 9999 }.pipProgress == 1)
    }

    // MARK: Journal

    @Test func theDayKeepsWhatMatters() {
        var list: [JournalEntry] = []
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        func add(_ k: JournalKind, _ day: Int, _ what: String = "x") {
            Journal.add(JournalEntry(at: day * 86400 + 40_000 + list.count, kind: k, depth: 5, what: what, count: 1), to: &list, calendar: cal)
        }
        for _ in 0..<3 { add(.shift, 0) }
        #expect(list.count == 1 && list[0].count == 3, "shifts of a day add up")
        for i in 0..<9 { add(.biome, 0, "b\(i)") }
        #expect(list.count == Journal.perDay && !list.contains { $0.kind == .shift }, "a full day drops the small things")
        for d in 1...200 { add(.diamond, d) }
        #expect(list.count == Journal.limit && list.last?.at ?? 0 > 200 * 86400)
    }

    @Test func eventsBecomeWords() {
        let e = engine(depth: 99)
        e.applyDamage(Balance.hpSum(from: 99, count: 3) * 20)
        let kinds = Set(e.state.journal.map(\.kind))
        #expect(kinds.isSuperset(of: [.guardian, .relic]))
        for k in JournalKind.allCases {
            for minute in 0..<6 {
                for n in [1, 3] {
                    let t = JournalEntry(at: minute * 60, kind: k, depth: 120, what: "Stone Troll", count: n).text(bird: "Pip")
                    #expect(!t.isEmpty && t.count <= 125, "\(t)")
                }
            }
        }
    }

    // MARK: The Ninth Company

    @Test func pagesComeWithTheDepth() {
        #expect(LostPage.all.count == 24)
        #expect(LostPage.all.map(\.depth) == LostPage.all.map(\.depth).sorted())
        #expect(LostPage.all.allSatisfy { $0.text(bird: "Bartholomew").count < 330 })
        #expect(LostPage.all[1].text(bird: "Kiwi").contains("answers to Kiwi"))
        let e = engine(depth: 24)
        #expect(e.pagesFound == 0)
        var pages: [Int] = []
        e.addListener { if case let .pageFound(p) = $0 { pages.append(p.number) } }
        e.applyDamage(Balance.hpSum(from: 24, count: 1) * 1.001)
        #expect(pages == [1] && e.newPages == 1)
        e.readPages()
        #expect(e.newPages == 0)
        #expect(engine(depth: 0) { $0.bestDepth = 640 }.pagesFound == 13, "pages stay found after a Rebirth")
    }

    // MARK: Visits

    @Test func visitorsComeStayAndLeave() {
        let e = engine(depth: 120) { $0.gems = Big(1e9) }
        #expect(e.visit == nil)
        for _ in 0..<541 { e.tick(10) }
        let first = e.visit
        #expect(first == .grotto && !e.needsAttention || e.hasChoice, "a visit does not light the lamp by itself")
        let loot = e.acceptVisit()
        #expect(loot?.found.values.reduce(0, +) == 2 && e.visit == nil)
        #expect(Visit.interval.contains(e.state.nextVisitIn))
        e.tick(e.state.nextVisitIn + 1)
        #expect(e.visit == .mole)
        let offer = e.moleOffer, had = e.state.gemsFound[offer.gem, default: 0], gems = e.state.gems
        e.acceptVisit()
        #expect(e.state.gemsFound[offer.gem, default: 0] == had + offer.count)
        #expect((gems - e.state.gems).isApproximately(offer.price, tolerance: 1e-3))
        e.tick(e.state.nextVisitIn + 1)
        e.tick(8000)
        #expect(e.visit == nil && e.state.visitSerial == 3, "missed, and nothing happened")
        #expect(engine(depth: 240).nextVisitor(serial: 7) == .stranger)
        #expect(engine(depth: 100).nextVisitor(serial: 2) != .stranger, "the light waits for a few pages")
    }

    @Test func aPoorPlayerCannotBuy() {
        let e = engine(depth: 120) { $0.visit = .mole; $0.visitRemaining = 100; $0.visitSerial = 1 }
        #expect(!e.canAcceptVisit && e.acceptVisit() == nil && e.visit == .mole)
        e.dismissVisit()
        #expect(e.visit == nil)
    }

    // MARK: Saves

    @Test func survivesSavingAndV8Loads() throws {
        let e = engine(depth: 120) {
            $0.pipName = "Kiwi"; $0.pipBond = 13; $0.plumage = .moss; $0.pagesRead = 2; $0.visit = .mole; $0.visitRemaining = 50; $0.visitSerial = 1
        }
        e.greetPip()
        e.choose(Tunnel.mainShaft)
        let st = try SaveCodec.decode(SaveCodec.encode(e.state)).get().state
        #expect(st.pipName == "Kiwi" && st.plumage == .moss && st.journal == e.state.journal && st.visit == .mole && st.pipDay == e.state.pipDay)

        // A v8 file has none of the new fields and keeps its checksum.
        var old = GameState(seed: 96)
        old.shiftsDone = 4
        let json = try #require(String(data: try SaveCodec.encode(old), encoding: .utf8))
        for key in ["pip", "journal", "visit", "tunnel", "paths", "oath", "seals", "plumage", "pagesRead", "nextVisitIn"] { #expect(!json.contains("\"\(key)")) }
        let v8 = json.replacingOccurrences(of: "\"version\" : \(SaveFile.currentVersion)", with: "\"version\" : 8")
        #expect(try SaveCodec.decode(Data(v8.utf8)).get().state.shiftsDone == 4)
    }

    /// The window redraws when it is told to, not at every tick: that is what keeps it light.
    @Test func ticksAreQuietAndActionsAreNot() {
        let e = GameEngine(state: { var s = GameState(seed: 5); s.pixels = Big(1e6); return s }())
        final class Flag: @unchecked Sendable { var on = false }
        func heard(_ act: () -> Void) -> Bool {
            let f = Flag()
            withObservationTracking { _ = e.state.pixels } onChange: { f.on = true }
            act()
            return f.on
        }
        #expect(!heard { e.tick(0.1) })
        #expect(heard { e.refresh() })
        #expect(heard { e.buy(.pickaxe) })
        #expect(heard { e.manualHit() })
    }
}
