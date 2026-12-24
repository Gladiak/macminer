import AppKit
import Foundation
import MacMinerCore
import SwiftUI
import Testing

@testable import MacMiner

/// The popover has a fixed height and nothing scrolls: a panel that needs more room than it has
/// would be cut at the bottom (and used to push the Village switcher up).
@Suite("Popover panels")
@MainActor
struct PanelTests {
    private func model(late: Bool) -> AppModel {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("macminer-panels-\(UUID().uuidString)")
        let model = AppModel(store: SaveStore(directory: folder))
        var s = GameState(seed: 7)
        s.pixels = Big(400_000_000)
        s.gems = Big(9000)
        s.depth = late ? 1240 : 160
        s.maxDepth = s.depth
        if late {
            for u in UpgradeID.allCases { s.levels[u] = 30 }
            s.hires = Set(Hire.allCases)
            s.shards = 12
            s.lifetimeShards = 340
            s.rebirths = 12
            for g in GemType.allCases { s.gemsFound[g] = 1200 }
            s.shardTree[.fourthContract] = 1
            for d in Dwarf.crew { s.dwarfLevels[d.id] = Tavern.maxLevel(dwarf: d.id) }
            // Weeks of play: something in every corner of the Village.
            s.late.trades = [0: .quartermaster, 1: .breaker, 2: .dowser]
            s.late.finds = Dictionary(uniqueKeysWithValues: Find.allCases.dropLast(3).map { ($0, 2) })
            s.late.combos = GiftCombo.allCases.dropLast()
            s.late.trialBest = [.draft: 640, .stair: 1350, .thunder: 310]
            s.late.mineBest = [.frozen: 1240, .sunken: 1240]
            s.late.maps = [.crystalLake, .fossilBed]
            s.late.ancients = 12
            // An oath under way, and a full day in the journal.
            s.oath = .smallCrew
            s.gifts = Array(Gift.allCases.prefix(12))
            s.order = .prospect
            s.journal = (0..<7).map { JournalEntry(at: 1_790_000_000 + $0 * 61, kind: [.shift, .biome, .rebirth, .diamond][$0 % 4], depth: 1240, what: "Emerald Core") }
        }
        model.engine.replaceState(s)
        return model
    }

    /// Height the view takes when it is offered the panel: more than the panel means it overflows.
    private func height(_ view: some View, offered: CGFloat = PopoverView.panelHeight) -> CGFloat {
        NSHostingController(rootView: view)
            .sizeThatFits(in: CGSize(width: MineScene.sceneSize.width, height: offered)).height
    }

    @Test("Every Village building fits below the scene", arguments: VillageView.Page.allCases, [false, true])
    func buildings(page: VillageView.Page, late: Bool) {
        #expect(height(VillageView(model: model(late: late), page: .constant(page))) <= PopoverView.panelHeight)
    }

    @Test("Every part of the Guild Hall, the Core Shards and the Museum fits", arguments: [false, true])
    func parts(late: Bool) {
        let m = model(late: late)
        func check(_ page: VillageView.Page, _ what: String) {
            let size = NSHostingController(rootView: VillageView(model: m, page: .constant(page)))
                .sizeThatFits(in: CGSize(width: MineScene.sceneSize.width, height: PopoverView.panelHeight))
            #expect(size.height <= PopoverView.panelHeight && size.width <= MineScene.sceneSize.width, "\(what)")
        }
        for mine in Mine.allCases {
            for oath in [nil] + Oath.allCases.map(Optional.some) {
                (m.nextMine, m.nextOath) = (mine, oath)
                check(.guildHall, "rebirth, \(mine), \(oath?.name ?? "no oath")")
            }
        }
        for p in HallPart.allCases { m.hallPart = p; check(.guildHall, p.rawValue) }
        for p in MuseumPart.allCases { m.museumPart = p; check(.museum, p.rawValue) }
        m.shardPart = .mastery
        check(.shards, "the choice of a mastery")
        for mastery in Mastery.allCases {
            m.engine.choose(mastery)
            check(.shards, mastery.name)
        }
        guard late else { return }
        m.engine.start(.stair)
        for p in HallPart.allCases { m.hallPart = p; check(.guildHall, "in a special shaft, \(p.rawValue)") }
    }

    @Test("Expeditions fit with a map, a trip under way and a letter to answer")
    func trips() {
        let m = model(late: true)
        #expect(m.engine.canFollowMap)
        #expect(height(VillageView(model: m, page: .constant(.expeditions))) <= PopoverView.panelHeight)
        for l in Letter.all.indices {
            var s = m.engine.state
            (s.expeditionLength, s.expeditionRemaining, s.expeditionSerial) = (Expedition.deep.length, 5000, l)
            m.engine.replaceState(s)
            #expect(height(VillageView(model: m, page: .constant(.expeditions))) <= PopoverView.panelHeight)
            #expect(m.engine.letterToAnswer == Letter.all[l] && fits(m, .letter), "letter \(l)")
        }
    }

    private func fits(_ m: AppModel, _ c: SceneCard) -> Bool {
        let size = NSHostingController(rootView: SceneCardView(model: m, card: c)).sizeThatFits(in: MineScene.sceneSize)
        return size.height <= MineScene.sceneSize.height && size.width <= MineScene.sceneSize.width
    }

    @Test("The cards of the long run fit over the scene")
    func lateCards() {
        let m = model(late: true)
        for d in Dwarf.crew { #expect(fits(m, .trade(d.id)), "\(d.name)") }
        for depth in [500, 990, 1500, 2000, 3500] {
            var s = m.engine.state
            (s.depth, s.maxDepth) = (depth, depth)
            m.engine.replaceState(s)
            #expect(fits(m, .ancient), "\(depth) m")
        }
        for t in Trial.allCases {
            m.engine.start(t)
            #expect(fits(m, .trial), "\(t.name)")
            m.engine.endTrial()
        }
        // With "Old Bones" the shaft forks in three.
        var s = m.engine.state
        for find in FindSet.bedrock.finds { s.late.finds[find] = 1 }
        for seed in UInt64(1)...12 {
            s.seed = seed
            m.engine.replaceState(s)
            #expect(fits(m, .fork), "seed \(seed)")
        }
    }

    @Test("Every lost page and a full day of the journal fit")
    func journal() {
        let m = model(late: true)
        #expect(height(JournalView(model: m, part: .pages), offered: PopoverView.panelHeight - 42) <= PopoverView.panelHeight - 42)
        #expect(height(JournalView(model: m, part: .days), offered: PopoverView.panelHeight - 42) <= PopoverView.panelHeight - 42)
        // A full album, and every part of every story, with somebody waiting to tell the next.
        m.engine.replaceState({ var s = m.engine.state
            s.late.days = (0..<20).map { DayPage(day: 20_000 + $0, depth: 1240, shifts: 3, notes: [.init(kind: .relic, what: "Core Warden"), .init(kind: .gift, what: "Treasure Hunter")]) }
            s.levels[.squad] = 12
            return s }())
        #expect(height(JournalView(model: m, part: .album), offered: PopoverView.panelHeight - 42) <= PopoverView.panelHeight - 42)
        for t in Tale.allCases { for n in 1...Tale.parts {
            m.engine.replaceState({ var s = m.engine.state; s.late.tales = [t: n]; return s }())
            let h = height(JournalView(model: m, part: .tales), offered: PopoverView.panelHeight - 42)
            #expect(h <= PopoverView.panelHeight - 42, "\(t) \(n): \(h)")
        } }
        // The page plate leaves 200 points for title, text and signature under the mountains, 316 wide.
        for p in Mine.allCases.flatMap({ m.engine.pages(in: $0) }) {
            let text = Text(p.text(bird: "Bartholomew!")).font(.system(size: 13, design: .serif)).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true).frame(width: 316)
            #expect(height(text) <= 160, "page \(p.number)")
        }
    }

    @Test("Every card fits over the scene")
    func cards() {
        let m = model(late: true)
        for seed in UInt64(1)...12 {
            var s = m.engine.state
            s.seed = seed
            m.engine.replaceState(s)
            #expect(fits(m, .fork), "seed \(seed)")
        }
        for id in [UpgradeID.pickaxe, .squad, .cart, .drill] { #expect(fits(m, .road(id))) }
        #expect(fits(m, .orders))
        for held in 0..<Gift.allCases.count {
            var s = m.engine.state
            s.gifts = Array(Gift.allCases.shuffled().prefix(held))
            s.depth = 1700
            s.maxDepth = 1700
            m.engine.replaceState(s)
            #expect(m.engine.giftOffer != nil && fits(m, .gift) && fits(m, .gifts), "\(held) held")
        }
        for v in Visit.allCases {
            var s = m.engine.state
            (s.visit, s.visitRemaining) = (v, 100)
            m.engine.replaceState(s)
            #expect(fits(m, .visit))
        }
    }

    @Test("The Shop is never wider than the popover, whatever chips its rows carry", arguments: BuyMode.allCases)
    func shopWidth(mode: BuyMode) {
        let m = model(late: true)
        m.buyMode = mode
        for level in [49, 62, 180] {
            for roads in [[], ToolPath.allCases] as [[ToolPath]] {
                var s = m.engine.state
                for u in UpgradeID.allCases { s.levels[u] = level }
                s.paths = Dictionary(roads.map { ($0.tool, $0) }) { a, b in a.name.count > b.name.count ? a : b }
                s.pixels = Big(1e60)
                s.gems = Big(1e40)
                m.engine.replaceState(s)
                let size = NSHostingController(rootView: ShopView(model: m)).sizeThatFits(in: CGSize(width: MineScene.sceneSize.width, height: PopoverView.panelHeight))
                #expect(size.width <= MineScene.sceneSize.width, "level \(level)")
            }
        }
    }

    @Test("Every tab fits below the scene", arguments: [false, true])
    func tabs(late: Bool) {
        let m = model(late: late)
        #expect(m.engine.state.contracts.count == (late ? 4 : 3))
        #expect(height(ShopView(model: m)) <= PopoverView.panelHeight)
        #expect(height(ContractsView(model: m)) <= PopoverView.panelHeight)
        m.engine.startShift(.short)
        #expect(height(ContractsView(model: m)) <= PopoverView.panelHeight, "on shift")
        #expect(height(VillageView(model: m, page: .constant(nil))) <= PopoverView.panelHeight)
        #expect(height(OptionsView(model: m)) <= PopoverView.panelHeight)
    }

    @Test("The Settings read the login item without asking macOS each time: the scene would wait")
    func loginItemIsKept() {
        let m = model(late: false)
        let time = ContinuousClock().measure { for _ in 0..<2000 { _ = m.launchAtLogin } }
        // One question to macOS takes over a millisecond: two thousand would take seconds.
        #expect(time < .milliseconds(500))
    }

    @Test("In the first shaft every tab fits, and so does everything the crew says over the scene")
    func firstShaft() {
        let m = model(late: false)
        for depth in [0, 45, 90, 130] {
            var s = GameState(seed: 7)
            (s.depth, s.maxDepth) = (depth, depth)
            m.engine.replaceState(s)
            #expect(height(ShopView(model: m)) <= PopoverView.panelHeight)
            #expect(height(VillageView(model: m, page: .constant(nil))) <= PopoverView.panelHeight)
        }
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        for n in Nudge.allCases {
            let width = (n.text as NSString).size(withAttributes: [.font: font]).width + 20
            #expect(width <= MineScene.sceneSize.width - 24, "\(n)")
        }
    }

    @Test("The Welcome back card adds up a night of short wakes, until somebody looks")
    func away() {
        let m = model(late: false)
        m.forgetAway()
        m.wasAway(OfflineReport(elapsed: 900, credited: 900, capped: false, pixels: Big(100), gems: Big(3), layers: 2))
        m.wasAway(OfflineReport(elapsed: 145, credited: 145, capped: false, pixels: .zero, gems: .zero, layers: 0))
        #expect(m.offlineReport?.elapsed == 1045 && m.offlineReport?.pixels == Big(100) && m.offlineReport?.layers == 2)
        m.markLooked()
        #expect(m.offlineReport == nil)
        m.wasAway(OfflineReport(elapsed: 145, credited: 145, capped: false, pixels: .zero, gems: .zero, layers: 0))
        #expect(m.offlineReport == nil, "nothing to tell")
    }
}
