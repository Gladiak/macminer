import AppKit
import Testing
@testable import MacMiner
@testable import MacMinerCore

@MainActor @Suite("Notch") struct NotchTests {
    private func model() -> AppModel {
        AppModel(store: SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("notch-\(UUID().uuidString)")))
    }

    @Test("The notch borrows the scene and the popover gets it back")
    func oneScene() {
        let m = model()
        let stage = m.makeSceneView()
        let host = m.sceneForNotch()
        #expect(host.superview === stage, "until the notch hangs it")
        let v = NotchView(notch: NSSize(width: 220, height: 38))
        v.host(host)
        m.isNotchOpen = true
        #expect(host.superview === v.shaft && m.isSceneLive)
        #expect(m.makeSceneView().subviews.isEmpty, "the popover doesn't steal it while the notch is open")
        #expect(!m.engine.isWatched, "weak spots belong to the window")
        m.isNotchOpen = false
        m.returnScene()
        #expect(host.superview === stage && host.frame == stage.bounds && !m.isSceneLive)
    }

    @Test("Closed, open and tucked: the black covers the notch and stays inside the view", arguments: [NSSize(width: 185, height: 32), NSSize(width: 220, height: 38)])
    func shapes(notch: NSSize) {
        let v = NotchView(notch: notch)
        for counter in NotchCounter.allCases { for (open, tucked) in [(false, false), (false, true), (true, false)] {
            v.show(counter: counter, depth: 2500, value: 0.5, onShift: true)
            v.setFrameSize(open ? v.openFrameSize : v.closedSize)
            v.setTucked(tucked, animated: false)
            v.setOpen(open, animated: false)
            let black = v.blackPath.boundingBox
            #expect(black.width >= notch.width && black.height >= notch.height)
            #expect(v.bounds.insetBy(dx: -0.01, dy: -0.01).contains(black))
            let camera = v.notchX(in: v.bounds.width)
            #expect(black.minX <= camera && black.maxX >= camera + notch.width, "over the camera")
            #expect(abs(black.midX - v.bounds.midX) < 0.01 && abs(camera + notch.width / 2 - v.bounds.midX) < 0.01, "the same on both sides")
        } }
        for depth in [0, 999, 1000, 9999] {
            let w = ("\(depth) m" as NSString).size(withAttributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)]).width
            #expect(w + 6 <= NotchCounter.depth.width(onShift: false, depth: depth), "\(depth) m")
        }
    }

    @Test("Brunilda keeps the pace of the mine")
    func pace() {
        let lead = MinerArt.stations[0]
        #expect(abs(NotchView.strokeDuration * Double(lead.loops) - MinerArt.sequenceDuration) < 1e-9)
        #expect(NotchView.strokeDuration < 1.5, "a stroke, not slow motion")
        #expect(Double(NotchView.strokeFrames) / NotchView.strokeDuration >= 24, "smooth enough at this size")
    }

    @Test("The line under the crew always fits")
    func captions() {
        let m = model(), e = m.engine
        func fits(_ what: String) {
            let text = NotchCaption.text(e), w = (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .medium)]).width
            #expect(!text.isEmpty && w <= 350, "\(what): \(text)")
        }
        for mine in Mine.allCases {
            for depth in [0, 45, 95, 100, 195, 200, 495, 500, 1000, 1195, 1500, 2495, 2500] {
                var s = GameState(seed: 7)
                (s.depth, s.maxDepth, s.late.mine) = (depth, depth, mine)
                e.replaceState(s)
                fits("\(mine) \(depth)")
                e.isPaused = true
                fits("paused")
                e.isPaused = false
            }
        }
        e.startShift(.long)
        fits("shift")
        #expect(NotchCaption.text(e).hasPrefix("On shift") && NotchNews.now(e) == nil, "nothing interrupts a shift")
        e.tick(3001)
        #expect(NotchNews.now(e) == .shift)
        for news in [NotchNews.shift, .maggra, .question] {
            #expect((news.text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .medium)]).width <= 350)
            #expect(news.image.width == 11, "it fits between Pip and the counter")
        }
    }
}
