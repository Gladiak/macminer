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
        }
        model.engine.replaceState(s)
        return model
    }

    /// Height the view takes when it is offered the panel: more than the panel means it overflows.
    private func height(_ view: some View) -> CGFloat {
        NSHostingController(rootView: view)
            .sizeThatFits(in: CGSize(width: MineScene.sceneSize.width, height: PopoverView.panelHeight)).height
    }

    @Test("Every Village building fits below the scene", arguments: VillageView.Page.allCases, [false, true])
    func buildings(page: VillageView.Page, late: Bool) {
        #expect(height(VillageView(model: model(late: late), page: .constant(page))) <= PopoverView.panelHeight)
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
