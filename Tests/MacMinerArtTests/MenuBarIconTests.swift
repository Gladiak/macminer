import AppKit
import MacMinerCore
import Testing

@testable import MacMiner

@Suite("Menu bar icon") @MainActor
struct MenuBarIconTests {
    @Test("The beard follows slow layers and stays full on fast ones")
    func beard() {
        #expect(MenuBarIcon.step(progress: 0, layersPerSecond: 0.01) == 0)
        #expect(MenuBarIcon.step(progress: 0.5, layersPerSecond: 0.01) == MenuBarIcon.steps / 2)
        #expect(MenuBarIcon.step(progress: 1, layersPerSecond: 0.01) == MenuBarIcon.steps)
        #expect(MenuBarIcon.step(progress: 0.1, layersPerSecond: 2) == MenuBarIcon.steps, "no flicker")
    }

    @Test("During a work shift the beard is its timer")
    func shift() {
        let e = GameEngine(state: GameState(seed: 2))
        #expect(MenuBarIcon.step(for: e) == MenuBarIcon.steps, "early layers are fast")
        e.startShift(.short)
        #expect(MenuBarIcon.step(for: e) == 0)
        for _ in 0..<75 { e.tick(10) }
        #expect(MenuBarIcon.step(for: e) == MenuBarIcon.steps / 2)
        for _ in 0..<75 { e.tick(10) }
        #expect(e.isShiftOver && MenuBarIcon.step(for: e) == MenuBarIcon.steps)
    }

    @Test("The text shows the chosen stats in order; old settings carry over")
    func title() throws {
        var s = GameState(seed: 1)
        s.depth = 145; s.maxDepth = 145; s.gems = Big(12)
        let e = GameEngine(state: s)
        let rate = NumberFormat.rate(e.pixelsPerSecond) + "/s"
        #expect(BarStat.title([], engine: e).text.isEmpty)
        #expect(BarStat.title([.depth, .pixels], engine: e).text == "\(rate)  145 m")
        #expect(BarStat.title(Set(BarStat.allCases), engine: e).text == "\(rate)  ◆ 12  145 m")

        let name = "MacMinerTests-barStats"
        let d = try #require(UserDefaults(suiteName: name))
        defer { d.removePersistentDomain(forName: name) }
        #expect(BarStat.saved(in: d) == [.pixels])
        d.set("pixelsAndGems", forKey: "barMode")
        #expect(BarStat.saved(in: d) == [.pixels, .gems])
        d.set("icon", forKey: "barMode")
        #expect(BarStat.saved(in: d) == [])
        d.set(["depth"], forKey: "barStats")
        #expect(BarStat.saved(in: d) == [.depth])
    }

    /// Opacity of the icon at a point, in its own coordinates.
    private func alpha(_ image: NSImage, _ x: CGFloat, _ y: CGFloat) throws -> CGFloat {
        let n = Int(MenuBarIcon.size) * 2
        let rep = try #require(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
                                                hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        rep.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSGraphicsContext.restoreGraphicsState()
        return try #require(rep.colorAt(x: Int(x * 2), y: n - 1 - Int(y * 2))).alphaComponent
    }

    @Test("Template image: the beard fills from the bottom, the lamp is a hole for the light")
    func drawing() throws {
        let empty = MenuBarIcon.image(step: 0, lit: false), half = MenuBarIcon.image(step: MenuBarIcon.steps / 2, lit: false)
        let full = MenuBarIcon.image(step: MenuBarIcon.steps, lit: true)
        #expect(empty.isTemplate && full.isTemplate)
        #expect(try alpha(empty, 9, 3) < 0.5)
        #expect(try alpha(half, 9, 3) > 0.9 && alpha(half, 3.6, 7) < 0.5)
        #expect(try alpha(full, 3.6, 7) > 0.9)
        #expect(try alpha(full, 9, 14.5) < 0.1, "the orange light shows through")
    }
}
