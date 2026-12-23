import AppKit
import MacMinerCore

/// A little scene around the closed notch. The camera is a tunnel: whoever goes in on one side comes out on the other.
enum NotchAct: String, CaseIterable, Sendable {
    case maggraLeaves, maggraReturns, cart, lantern, lunch, mole, stretch

    /// Points beside the camera, over the sprite's own, that it needs.
    var room: CGFloat {
        switch self {
        case .cart: 20
        case .lantern: 40
        default: 0
        }
    }
    /// Told by something that just happened, and only then.
    var isNews: Bool { self == .maggraReturns || self == .stretch }
}

/// Decides when: a few times a day, and never twice in a row. Missing one costs nothing.
struct Playbill {
    /// Seconds between two scenes, between two of Maggra's, and the wait for the next one nobody asked for.
    static let gap = 480.0, tripGap = 10_800.0, wait: ClosedRange<Double> = 4_200...7_800
    /// Something that happened stays worth showing for this long.
    static let fresh = 120.0

    private var waiting: [(act: NotchAct, until: Date)] = []
    private var last = Date.distantPast, lastTrip = Date.distantPast
    private var next: Date
    private var lunchDay = 0
    private var turn: Int

    init(now: Date, turn: Int = .random(in: 0...1), first: Double = .random(in: 900...1_800)) {
        next = now.addingTimeInterval(first)
        self.turn = turn
    }

    mutating func happened(_ act: NotchAct, at now: Date) {
        let trip = act == .maggraLeaves || act == .maggraReturns
        if trip, now.timeIntervalSince(lastTrip) < Self.tripGap { return }
        if trip { lastTrip = now }
        waiting.append((act, now.addingTimeInterval(Self.fresh)))
    }

    /// The scene to play now, if any. `fits`: there is room for it.
    mutating func due(at now: Date, hour: Double, day: Int, wait: Double = .random(in: Playbill.wait), fits: (NotchAct) -> Bool) -> NotchAct? {
        waiting.removeAll { $0.until < now || !fits($0.act) }
        let rested = now.timeIntervalSince(last) >= Self.gap
        if let i = waiting.firstIndex(where: { rested || $0.act.isNews }) {
            last = now
            return waiting.remove(at: i).act
        }
        guard rested else { return nil }
        if Den.isLunch(hour), lunchDay != day {
            (lunchDay, last) = (day, now)
            return .lunch
        }
        guard now >= next else { return nil }
        next = now.addingTimeInterval(wait)
        let own: [NotchAct] = [.cart, .lantern].filter(fits)
        guard !own.isEmpty else { return nil }
        turn += 1
        last = now
        return own[turn % own.count]
    }
}

extension NotchView {
    /// Points a second, about two steps.
    private static let pace = 26.0

    func fits(_ a: NotchAct) -> Bool { extra >= a.room }

    /// Plays it, unless something is on already. `loot`: what Maggra carries is in her pack; `biome`: the rock in the cart.
    func perform(_ a: NotchAct, biome: Biome) {
        guard act == nil, canPlay, !isOpen, !isTucked, fits(a) else { return }
        dwarf.removeAllAnimations(); chips.removeAllAnimations(); lump.removeAllAnimations(); pip.removeAllAnimations()
        act = Task { [weak self] in
            try? await self?.play(a, biome)
            guard !Task.isCancelled else { return }
            self?.curtain()
        }
    }

    /// Everything back in its place, at once.
    func curtain() {
        guard act != nil || !actors.isEmpty else { return }
        act?.cancel()
        act = nil
        still {
            actors.forEach { $0.removeFromSuperlayer() }
            actors = []
            pip.removeAllAnimations()
            pip.transform = CATransform3DIdentity
            dwarf.opacity = 1
            for l in [lamp, glow, cart, dwarf] { l.opacity = 1 }
        }
    }

    // MARK: The company

    /// Somebody on stage, with feet at `x`.
    @MainActor private final class Player {
        let layer = CALayer()
        let who: Int
        var held: MinerArt.Held
        init(_ who: Int, _ held: MinerArt.Held, at x: CGFloat, ground: CGFloat, left: Bool) {
            (self.who, self.held) = (who, held)
            let n = CGFloat(MinerArt.figureSize)
            layer.magnificationFilter = .nearest
            layer.contents = MinerArt.figure(who, holding: held).cgImage()
            layer.frame = CGRect(x: x - n / 2, y: ground - CGFloat(MinerArt.figureFloor), width: n, height: n)
            turn(left: left)
        }
        func turn(left: Bool) { layer.transform = left ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity }
        func pose(_ s: MinerArt.Stance, _ h: MinerArt.Held? = nil) { layer.contents = MinerArt.figure(who, s, holding: h ?? held).cgImage() }
    }

    private var ground: CGFloat { notch.height - 1 }

    private func enter(_ who: Int, _ held: MinerArt.Held = .nothing, at x: CGFloat, left: Bool, over: CALayer? = nil) -> Player {
        let p = Player(who, held, at: x, ground: ground, left: left)
        stage(p.layer, over: over)
        return p
    }
    /// Behind Pip and Brunilda unless told otherwise, and always behind the camera.
    private func stage(_ l: CALayer, over: CALayer? = nil) {
        still { if let over { ears.insertSublayer(l, above: over) } else { ears.insertSublayer(l, below: dwarf) } }
        actors.append(l)
    }

    /// Walks there at the pace of a dwarf; what it pushes or pulls comes along.
    private func walk(_ p: Player, to x: CGFloat, with load: CALayer? = nil) async throws {
        let far = x - p.layer.position.x, seconds = Double(abs(far)) / Self.pace
        guard seconds > 0 else { return }
        let steps = Self.play((0..<MinerArt.steps).map { MinerArt.figure(p.who, .walk($0), holding: p.held).cgImage() }, for: 0.52)
        steps.repeatCount = .infinity
        p.layer.add(steps, forKey: "steps")
        slide([p.layer] + (load.map { [$0] } ?? []), by: far, for: seconds)
        try await Task.sleep(for: .seconds(seconds))
        p.layer.removeAnimation(forKey: "steps")
        still { p.pose(.stand) }
    }
    private func slide(_ layers: [CALayer], by far: CGFloat, for seconds: Double) {
        still {
            for l in layers {
                let a = CABasicAnimation(keyPath: "position.x")
                (a.fromValue, a.duration, a.preferredFrameRateRange) = (l.position.x, seconds, Self.rate)
                l.position.x += far
                l.add(a, forKey: "slide")
            }
        }
    }
    private func fade(_ layers: [CALayer], in entering: Bool) {
        still {
            for l in layers {
                let a = CABasicAnimation(keyPath: "opacity")
                (a.fromValue, a.toValue, a.duration, a.preferredFrameRateRange) = (entering ? 0 : 1, entering ? 1 : 0, 0.7, Self.rate)
                l.opacity = entering ? 1 : 0
                l.add(a, forKey: "fade")
            }
        }
    }
    private func pause(_ seconds: Double) async throws { try await Task.sleep(for: .seconds(seconds)) }

    // MARK: The scenes

    private func play(_ a: NotchAct, _ biome: Biome) async throws {
        let left = camera.frame.minX, right = camera.frame.maxX, end = right + side - 12, start = left - side + 12
        switch a {
        case .maggraLeaves:
            // Out of the camera, past Pip, and off.
            let m = enter(Den.scout, .pack, at: right - 16, left: false)
            let trip = Task { try await self.pause(0.9); self.act([(.sing, 4), (.perch, 2), (.sing, 5)]); self.pop(PipArt.note, for: 1.4) }
            defer { trip.cancel() }
            try await walk(m, to: end)
            fade([m.layer], in: false)
            try await pause(0.8)
        case .maggraReturns:
            let m = enter(Den.scout, .pack, at: end - 12, left: true)
            fade([m.layer], in: true)
            flutter()
            try await pause(0.4)
            try await walk(m, to: right - 20)
        case .cart:
            try await emptyTheCart(biome, start: start, left: left, right: right, end: end)
        case .lantern:
            try await stealTheLantern(left: left)
        case .lunch:
            try await lunch(left: left)
        case .mole:
            let m = CALayer(), image = Ambience.mole(look: 0, lid: false), w = CGFloat(image.width), h = CGFloat(image.height)
            still {
                m.magnificationFilter = .nearest
                m.contents = image.cgImage()
                m.frame = CGRect(x: right - w - 2, y: ground - h, width: w, height: h)
            }
            stage(m, over: item)
            for _ in 0..<6 {                                                    // short legs: it hops along
                slide([m], by: 7, for: 0.26)
                m.add(Self.move("position.y", [0, -2, 0], [0, 0.5, 1], for: 0.26), forKey: "hop")
                try await pause(0.34)
            }
            act([(.back, 5), (.blink, 1), (.back, 5)])
            try await pause(1)
            for lid in [true, false] { still { m.contents = Ambience.mole(look: 0, lid: lid).cgImage() }; try await pause(1.5) }
            still { m.transform = CATransform3DMakeScale(-1, 1, 1) }
            slide([m], by: -44, for: 1.8)
            try await pause(1.8)
        case .stretch:
            // The shift is over: she puts the pickaxe down. An invitation.
            let b = enter(0, at: dwarf.frame.minX + CGFloat(MinerArt.origin), left: false)
            still { dwarf.opacity = 0 }
            try await pause(0.7)
            for _ in 0..<3 {
                still { b.pose(.stretch) }
                b.layer.add(Self.move("position.y", [0, -2, 0], [0, 0.4, 1], for: 1.1), forKey: "hop")
                try await pause(1.3)
                still { b.pose(.stand) }
                try await pause(0.6)
            }
        }
    }

    /// Durgo takes the full cart through the camera and brings it back empty. The cart stays on his left all the way.
    private func emptyTheCart(_ biome: Biome, start: CGFloat, left: CGFloat, right: CGFloat, end: CGFloat) async throws {
        let style = Tiles.style(for: biome), home = cart.frame, gap: CGFloat = 23, c = CALayer()
        still {
            c.magnificationFilter = .nearest
            c.contents = NotchArt.cart(load: NotchArt.cartLoads, style).cgImage()
            c.frame = home
        }
        let d = enter(1, at: left + 14, left: true)
        try await walk(d, to: home.midX + gap)
        stage(c, over: d.layer)
        still { cart.opacity = 0; d.turn(left: false) }
        try await pause(0.4)
        try await walk(d, to: left + 40, with: c)
        // Behind the camera nobody sees how fast he runs.
        still { d.layer.position.x = right - 6; c.position.x = right - 6 - gap }
        try await pause(1)
        let pipHops = Task { try await self.pause(1); self.flutter() }
        defer { pipHops.cancel() }
        try await walk(d, to: end, with: c)
        fade([d.layer], in: false)
        slide([c], by: gap, for: 0.8)
        fade([c], in: false)
        try await pause(4)
        still {
            c.contents = NotchArt.cart(load: 0, style).cgImage()
            d.turn(left: true)
            d.layer.position.x = end
            c.position.x = end - gap
        }
        fade([d.layer, c], in: true)
        try await pause(0.5)
        try await walk(d, to: right - 20, with: c)
        still { d.layer.position.x = left + 38; c.position.x = left + 38 - gap }
        try await pause(1)
        try await walk(d, to: home.midX + gap, with: c)
        try await pause(0.5)
        still { d.turn(left: false) }
        try await walk(d, to: left + 16)
    }

    /// Pip takes the lantern from the prop. Brunilda waits in the dark for it to have enough.
    private func stealTheLantern(left: CGFloat) async throws {
        let home = pip.position, hook = CGPoint(x: lamp.frame.midX, y: lamp.frame.minY + 3), loot = CALayer()
        still {
            loot.magnificationFilter = .nearest
            loot.contents = lamp.contents
            loot.frame = lamp.frame
            loot.opacity = 0
        }
        stage(loot, over: item)
        try await fly(from: home, to: hook, facingLeft: true)
        still { loot.opacity = 1 }
        for l in [lamp, glow] { l.opacity = 0 }
        fade([lamp, glow], in: false)
        dwarf.opacity = 0.3
        let below = lamp.frame.midY - hook.y
        try await fly(from: hook, to: home, facingLeft: false, carrying: loot, below: below)
        still { loot.frame.origin = CGPoint(x: pip.frame.minX + 24, y: notch.height - 7 - loot.frame.height) }
        try await pause(0.6)
        pop(PipArt.unsure, at: dwarf.frame.minX + 30, for: 2)
        try await pause(2.4)
        act([(.sing, 5), (.perch, 2), (.sing, 5)])
        try await pause(2)
        try await fly(from: home, to: hook, facingLeft: true, carrying: loot, below: below)
        still { loot.opacity = 0 }
        for l in [lamp, glow] { l.opacity = 1 }
        fade([lamp, glow], in: true)
        dwarf.opacity = 1
        try await pause(0.3)
        try await fly(from: hook, to: home, facingLeft: false)
    }

    private func fly(from: CGPoint, to: CGPoint, facingLeft: Bool, carrying load: CALayer? = nil, below: CGFloat = 0) async throws {
        let seconds = 1.7, wings = Self.play([poses[.wingsUp]!, poses[.wingsDown]!], for: 0.18)
        wings.repeatCount = .infinity
        still {
            pip.transform = facingLeft ? CATransform3DMakeScale(-1, 1, 1) : CATransform3DIdentity
            pip.add(wings, forKey: "act")
            for (l, dy) in [(pip, 0)] + (load.map { [($0, below)] } ?? []) {
                let path = CGMutablePath()
                path.move(to: CGPoint(x: from.x, y: from.y + dy))
                path.addQuadCurve(to: CGPoint(x: to.x, y: to.y + dy), control: CGPoint(x: (from.x + to.x) / 2, y: min(from.y, to.y) + dy - 8))
                let a = CAKeyframeAnimation(keyPath: "position")
                (a.path, a.duration, a.preferredFrameRateRange) = (path, seconds, Self.rate)
                a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                l.position = CGPoint(x: to.x, y: to.y + dy)
                l.add(a, forKey: "fly")
            }
        }
        try await Task.sleep(for: .seconds(seconds))
        pip.removeAnimation(forKey: "act")
        if !facingLeft { still { pip.transform = CATransform3DIdentity } }
    }

    /// Brunilda sits down with a mug. If there is a prop to lean on, Durgo comes with a sausage.
    private func lunch(left: CGFloat) async throws {
        let b = enter(0, .mug, at: dwarf.frame.minX + CGFloat(MinerArt.origin), left: false)
        still { dwarf.opacity = 0; b.pose(.sit) }
        var d: Player?
        if !prop.isHidden {
            let durgo = enter(1, .sausage, at: left + 14, left: true)
            try await walk(durgo, to: left - 11)
            still { durgo.pose(.sit) }
            d = durgo
        }
        for i in 0..<9 {
            try await pause(2.2)
            if i % 3 == 1, let d { still { d.pose(.sit, .sip) } } else { still { b.pose(.sit, .sip) } }
            try await pause(1)
            still { b.pose(.sit); d?.pose(.sit) }
            if i == 4 { hop(2) }
        }
        if let d {
            still { d.turn(left: false) }
            try await walk(d, to: left + 16)
        }
    }
}
