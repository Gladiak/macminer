import AppKit
import Testing
@testable import MacMiner
@testable import MacMinerCore

@MainActor @Suite("Notch") struct NotchTests {
    private func model() -> AppModel {
        AppModel(store: SaveStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent("notch-\(UUID().uuidString)")))
    }

    @Test("Closed, open and tucked: the black covers the notch and stays inside the view", arguments: [NSSize(width: 185, height: 32), NSSize(width: 220, height: 38)])
    func shapes(notch: NSSize) {
        let v = NotchView(notch: notch)
        for counter in NotchCounter.allCases { for (open, tucked) in [(false, false), (false, true), (true, false)] {
            v.show(counter: counter, depth: 2500, layer: 0.5, oil: 0.5)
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
        for depth in [0, 999, 1000, 9999, 10_000, 88_888] {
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

    private func width(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .medium)]).width
    }

    @Test("The line under the den always fits, and no news during a shift")
    func captions() {
        let e = model().engine
        for hour in [3.0, 10, 13, 20] {
            #expect(width(NotchCaption.text(e, DenState(e, hour: hour), NotchNews.now(e, lit: hour > 12, inside: true, hour: hour))) <= 360)
        }
        e.startShift(.long)
        #expect(NotchCaption.text(e, DenState(e, hour: 10), nil).hasPrefix("They work") && NotchNews.now(e, lit: true, inside: true) == nil, "nothing interrupts a shift")
        #expect(DenState(e, hour: 10).guests.isEmpty)
        e.tick(3001)
        #expect(NotchNews.now(e, lit: false) == .shift && DenState(e, hour: 10).pack)
        for news in [NotchNews.shift, .maggra, .question, .page] {
            #expect(width(news.text) <= 360)
            #expect(news.image.width == 11, "it fits between Pip and the counter")
        }
        let things: [DenThing] = [.pip, .fire, .shelf, .pack, .sky, .bunk, .door, .mole, .lantern(.short), .lantern(.long)] + (0...4).map { .dwarf($0) } + Find.allCases.map { .find($0) }
            + Keepsake.allCases.map { .keep($0) } + Feast.allCases.map { .feast($0) } + [.page, .sheet]
        for t in things {
            #expect(width(NotchCaption.hint(t, e, hour: 19)) <= 360, "\(t)")
            // Labels take two lines at most; a line breaks before its last word.
            if let words = NotchCaption.words(t, e, hour: 19) { #expect(width(words) <= 640, "\(words)") }
        }
    }

    @Test("The lamp rules what Pip shows; the page waits for the evening; stories fit")
    func quiet() {
        var s = GameState(seed: 7)
        s.levels[.squad] = 12
        s.hires = [.scout]
        (s.expeditionLength, s.expeditionRemaining) = (3600, 0)
        s.late.days = [DayPage(day: 20_000, depth: 100, shifts: 2, notes: [])]
        let e = GameEngine(state: s)
        #expect(e.isExpeditionBack && NotchNews.now(e, lit: true, hour: 10) == .maggra && NotchNews.now(e, lit: false, hour: 10) == nil)
        #expect(NotchNews.now(e, lit: false, hour: 19) == .page && NotchNews.now(e, lit: false, inside: true, hour: 10) == .maggra)
        for t in Tale.allCases { for p in 0..<Tale.parts { for l in t.lines(p, bird: "Bartholomew") { #expect(width("“\(l)” ›") <= 640, "\(l)") } } }
        for t in Tale.allCases { #expect(width("\(Den.name(t.teller)) · listen to the story") <= 360) }
    }

    @Test("The words of a day fit beside the drawing, whatever happened")
    func sheets() {
        func longest(_ names: [String]) -> String { names.max { $0.count < $1.count }! }
        let guardian = longest(Mine.allCases.flatMap { m in Guardian.allCases.map { $0.name(in: m) } })
        let what: [JournalKind: String] = [
            .guardian: guardian, .ancient: "Ancient " + guardian, .relic: longest(Relic.allCases.map(\.name)), .find: longest(Find.allCases.map(\.name)),
            .gift: longest(Gift.allCases.map(\.name)), .tunnel: longest(Tunnel.allCases.map(\.name)), .road: longest(ToolPath.allCases.map(\.name)),
            .oath: longest(Oath.allCases.map(\.name)), .hire: longest(Hire.allCases.map(\.name)), .dwarf: longest(Dwarf.crew.map(\.name)), .firstGem: longest(GemType.allCases.map(\.name)),
            .combo: longest(GiftCombo.allCases.map(\.name)), .trade: longest(Trade.allCases.map(\.name)), .trial: longest(Trial.allCases.map(\.name)), .mine: longest(Mine.allCases.map(\.name)),
            .mole: "3 amethysts", .biome: longest((0..<16).map { Biome.at(depth: $0 * 100).name }), .rank: longest((0..<12).map { GuildRank.allCases[min($0, GuildRank.allCases.count - 1)].title }),
        ]
        for (i, k) in JournalKind.allCases.enumerated() {
            for other in JournalKind.allCases where other != k {
                for day in 0..<2 {
                    let p = DayPage(day: 20_000 + i + day, depth: 1234, shifts: 3, notes: [.init(kind: k, what: what[k], count: 1 + i % 4), .init(kind: other, what: what[other], count: 1 + i % 3)])
                    let h = SheetView.height(of: p, bird: "Bartholomew")
                    #expect(h <= 86, "\(h) \(p.lines(bird: "Bartholomew"))")
                    if other == .gift || k == .gift { #expect(DayArt.drawing(p).width == DayArt.width) }
                }
            }
        }
        let v = DenView()
        v.show(DenState(model().engine))
        v.read(DayPage(day: 20_000, depth: 10, shifts: 1, notes: []), bird: "Pip")
        #expect(v.thing(at: CGPoint(x: 200, y: 60)) == .sheet)
        v.rest()
        #expect(v.thing(at: CGPoint(x: 200, y: 60)) != .sheet, "it isn't there any more the next time")
    }

    @Test("Everything in the den can be clicked, at any hour")
    func den() {
        var s = GameState(seed: 7)
        s.levels[.squad] = 12
        s.hires = [.scout]
        s.late.finds = Dictionary(uniqueKeysWithValues: Find.allCases.prefix(12).map { ($0, 1) })
        s.rebirths = 20
        s.bestDepth = 700
        s.seals = [.oldWay: 1]
        s.late.mineBest = [.frozen: 10, .sunken: 10]
        s.late.tales = Dictionary(uniqueKeysWithValues: Tale.allCases.map { ($0, Tale.parts) })
        s.late.days = [DayPage(day: 20_000, depth: 100, shifts: 2, notes: [])]
        let e = GameEngine(state: s), v = DenView()
        #expect(e.keepsakes.count == Keepsake.allCases.count)
        for hour in [2.0, 10, 13, 19] {
            let d = DenState(e, hour: hour, feasts: [hour < 12 ? .winter : .pumpkins, .birthday])
            v.show(d)
            #expect(d.finds.count == DenArt.places && d.guests.contains { $0.who == Den.scout })
            #expect(Set(d.guests.map { "\($0.spot)" }).count == d.guests.count, "one each")
            var seen: [DenThing] = []
            for x in stride(from: 1.0, to: DenView.size.width, by: 3) {
                for y in stride(from: 1.0, to: DenView.size.height, by: 3) { if let t = v.thing(at: CGPoint(x: x, y: y)), !seen.contains(t) { seen.append(t) } }
            }
            let all: [DenThing] = [.pip, .fire, .sky, .bunk, .door, .lantern(.short), .lantern(.long)] + d.guests.map { .dwarf($0.who) } + d.finds.map { .find($0) }
                + d.keeps.things.map { .keep($0) } + d.keeps.feasts.map { .feast($0) } + [.page]
            for t in all { #expect(seen.contains(t), "\(t) at \(hour)") }
        }
    }

    @Test("A few scenes a day, never close together, lunch once")
    func playbill() {
        for turn in 0...1 {
            let start = Date(timeIntervalSince1970: 1_800_000_000)
            var p = Playbill(now: start, turn: turn, first: 1200), shown: [(NotchAct, Double)] = []
            // From nine to six, with Maggra always on the road and a shift an hour.
            for s in 0..<(9 * 3600) {
                let now = start.addingTimeInterval(Double(s))
                if s % 3600 == 1800 { p.happened(.maggraReturns, at: now); p.happened(.maggraLeaves, at: now) }
                if s % 3600 == 3000 { p.happened(.stretch, at: now) }
                if let a = p.due(at: now, hour: 9 + Double(s) / 3600, day: 1, wait: 6000, fits: { _ in true }) { shown.append((a, Double(s))) }
            }
            #expect(shown.filter { $0.0 == .lunch }.count == 1)
            #expect(shown.filter { $0.0 == .stretch }.count == 9, "one for each shift")
            let others = shown.filter { !$0.0.isNews }
            #expect((4...12).contains(others.count), "\(others.map(\.0))")
            #expect(shown.filter { $0.0 == .maggraReturns }.count <= 3)
            #expect(shown.contains { $0.0 == .cart } && shown.contains { $0.0 == .lantern })
            for (a, b) in zip(shown, shown.dropFirst()) where !b.0.isNews { #expect(b.1 - a.1 >= Playbill.gap) }
        }
    }

    @Test("A scene leaves everything as it was, even when the den opens in the middle of it")
    func curtain() async throws {
        let v = NotchView(notch: NSSize(width: 220, height: 38)), e = model().engine
        v.show(counter: .depth, depth: 340, layer: 0.5, oil: nil)
        v.setFrameSize(v.closedSize)
        v.dress(tier: .wood, look: .plain, plumage: .canary, asleep: false, resting: false, calm: false)
        let home = v.pip.frame
        for a in NotchAct.allCases {
            #expect(v.fits(a))
            v.perform(a, biome: e.biome)
            try await Task.sleep(for: .seconds(0.2))
            #expect(v.act != nil && !v.actors.isEmpty, "\(a)")
            v.setOpen(true, animated: false)
            #expect(v.act == nil && v.actors.isEmpty && [v.lamp, v.glow, v.cart, v.dwarf].allSatisfy { $0.opacity == 1 })
            v.setOpen(false, animated: false)
            v.arrange()
            #expect(v.pip.frame == home)
        }
        v.show(counter: .none, depth: 340, layer: 0.5, oil: nil)
        #expect(!v.fits(.cart) && !v.fits(.lantern) && v.fits(.mole))
    }
}
