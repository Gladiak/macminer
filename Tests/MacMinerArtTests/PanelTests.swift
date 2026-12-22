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
            s.lifetimeShards = 90
            s.rebirths = 3
            for g in GemType.allCases { s.gemsFound[g] = 1200 }
            s.shardTree[.fourthContract] = 1
            for d in Dwarf.crew { s.dwarfLevels[d.id] = 7 }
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

    @Test("Every lost page and a full day of the journal fit")
    func journal() {
        let m = model(late: true)
        #expect(height(JournalView(model: m, part: .days), offered: PopoverView.panelHeight - 42) <= PopoverView.panelHeight - 42)
        // The page plate leaves 224 points for title, text and signature, 316 wide.
        for p in LostPage.all {
            let text = Text(p.text(bird: "Bartholomew!")).font(.system(size: 13, design: .serif)).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true).frame(width: 316)
            #expect(height(text) <= 160, "page \(p.number)")
        }
    }

    @Test("Every card fits over the scene")
    func cards() {
        func fits(_ m: AppModel, _ c: SceneCard) -> Bool {
            NSHostingController(rootView: SceneCardView(model: m, card: c)).sizeThatFits(in: MineScene.sceneSize).height <= MineScene.sceneSize.height
        }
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
}
