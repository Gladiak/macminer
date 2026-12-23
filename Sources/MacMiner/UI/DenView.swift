import AppKit
import MacMinerCore

/// Something in the den that answers to the pointer.
enum DenThing: Equatable {
    case dwarf(Int), pip, fire, find(Find), shelf, lantern(WorkShift), pack, sky, bunk, door, mole
    case keep(Keepsake), feast(Feast), page, sheet
}

/// What the den looks like now. Drawn again only when this changes.
struct DenState: Equatable {
    enum Spot: Equatable { case left, right, standing, bunk, door }
    struct Guest: Equatable { let who: Int, spot: Spot, held: MinerArt.Held }

    let biome: Biome, rock: String
    /// In half hours: the sky doesn't change faster.
    let hour: Double
    let finds: [Find], guests: [Guest]
    let asleep: Bool, pipAsleep: Bool, plumage: Plumage
    let shift: WorkShift?, oil: Int
    let pack: Bool, mole: Bool
    let keeps: DenArt.Keeps
    /// The last sheet of the days, and whoever has a story to tell.
    let page: DayPage?, teller: Int?

    static func == (a: DenState, b: DenState) -> Bool {
        a.sameRoom(as: b) && a.guests == b.guests && a.asleep == b.asleep && a.pipAsleep == b.pipAsleep && a.plumage == b.plumage
            && a.shift == b.shift && a.oil == b.oil && a.pack == b.pack && a.mole == b.mole && a.page == b.page && a.teller == b.teller
    }
    func sameRoom(as b: DenState) -> Bool { rock == b.rock && hour == b.hour && finds == b.finds && keeps == b.keeps }

    @MainActor init(_ e: GameEngine, now: Date = Date(), hour h: Double = Ambience.hour, feasts: [Feast]? = nil) {
        biome = e.biome
        rock = "\(biome.look) \(biome.cycle)"
        hour = (h * 2).rounded(.down) / 2
        finds = Find.allCases.filter { e.copies($0) > 0 }.suffix(DenArt.places)
        let who = e.resting(at: now.timeIntervalSince1970, hour: h), mole = e.visit == .mole, scout = who.contains(Den.scout), night = Den.isNight(h)
        var spots: [Spot] = [.left, .right] + (scout ? [] : [.standing]) + [.bunk] + (mole ? [] : [.door])
        var guests: [Guest] = []
        for w in who {
            if w == Den.scout { guests.append(Guest(who: w, spot: .standing, held: e.isExpeditionBack ? .pack : night ? .nothing : .mug)); continue }
            guard !spots.isEmpty else { break }
            let spot = spots.removeFirst(), byFire = spot == .left || spot == .right
            let held: MinerArt.Held = night || spot == .bunk ? .nothing : w == 1 ? (byFire ? .sausage : .mug) : w == 2 ? .gem : w == 3 ? .book : .mug
            guests.append(Guest(who: w, spot: spot, held: held))
        }
        self.guests = guests
        (asleep, self.mole, plumage) = (night, mole, e.state.plumage)
        pipAsleep = night || e.isOnShift || e.isPaused
        shift = e.currentShift
        oil = e.isShiftOver ? 0 : e.isOnShift ? max(1, Int(((1 - e.shiftProgress) * Double(NotchArt.oilSteps)).rounded(.up))) : NotchArt.oilSteps
        pack = e.isShiftOver || e.isExpeditionBack
        keeps = DenArt.Keeps(things: e.keepsakes, rebirths: e.state.rebirths, trophy: e.trophy, feasts: feasts ?? e.feasts, gems: GemType.allCases.filter { e.state.gemsFound[$0, default: 0] > 0 })
        page = e.state.late.days.last
        teller = night ? nil : e.taleWaiting.flatMap { t in guests.contains { $0.who == t.tale.teller } ? t.tale.teller : nil }
    }
}

/// The crew's den, behind the notch: another place than the window, with nothing to manage. One still picture and a
/// few sprites that move only while somebody is looking.
@MainActor
final class DenView: NSView {
    static let scale: CGFloat = 2
    static let size = NSSize(width: CGFloat(DenArt.width) * scale, height: CGFloat(DenArt.height) * scale)

    var onThing: ((DenThing) -> Void)?
    var onHover: ((DenThing?) -> Void)?
    private(set) var state: DenState?
    /// Reduce Motion: everybody sits still.
    var calm = false

    private let room = CALayer(), glow = CAGradientLayer(), fire = CALayer(), pip = CALayer(), pack = CALayer(), mole = CALayer(), sign = CALayer(), note = CALayer(), bubble = CALayer()
    /// The sheet of a day, held up in front of everything.
    private let sheet = SheetView()
    private let lanterns: [WorkShift: CALayer] = [.short: CALayer(), .long: CALayer()]
    private let crowd = CALayer()
    private var people: [Int: CALayer] = [:]
    private var things: [(rect: CGRect, thing: DenThing)] = []
    private var hovered: DenThing?
    private var life: Task<Void, Never>?

    init() {
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        wantsLayer = true
        clipsToBounds = true
        glow.type = .radial
        glow.colors = [NSColor(Theme.bronze).withAlphaComponent(0.24).cgColor, NSColor(Theme.bronze).withAlphaComponent(0).cgColor]
        (glow.startPoint, glow.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
        sign.opacity = 0
        for l in [room, glow, note, pip, mole, lanterns[.short]!, lanterns[.long]!, crowd, fire, pack, bubble, sign] {
            l.magnificationFilter = .nearest
            layer?.addSublayer(l)
        }
        room.frame = bounds
        glow.frame = rect(DenArt.fireX - 62, DenArt.floor - 62, 124, 100)
        put(fire, DenArt.fire(0), x: DenArt.fireX - 13, bottom: DenArt.floor + 4)
        put(note, NotchArt.sheet, x: DenArt.note.x, bottom: DenArt.note.y)
        sheet.isHidden = true
        sheet.frame.origin = CGPoint(x: (Self.size.width - SheetView.size.width) / 2, y: 8)
        addSubview(sheet)
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> CGRect {
        CGRect(x: CGFloat(x) * Self.scale, y: CGFloat(y) * Self.scale, width: CGFloat(w) * Self.scale, height: CGFloat(h) * Self.scale)
    }
    private func put(_ l: CALayer, _ image: PixelImage, x: Int, bottom: Int) {
        l.contents = image.cgImage()
        l.frame = rect(x, bottom - image.height, image.width, image.height)
    }

    // MARK: Content

    func show(_ s: DenState) {
        guard s != state else { return }
        let old = state
        state = s
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if old?.sameRoom(as: s) != true { room.contents = DenArt.room(s.biome, hour: s.hour, finds: s.finds, keeps: s.keeps).cgImage() }
        put(pip, PipArt.image(s.plumage, s.pipAsleep ? .sleep : .perch), x: DenArt.pip.x - PipArt.feetX, bottom: DenArt.pip.y + PipArt.height - PipArt.feetY)
        for (k, l) in lanterns {
            let lit = s.shift == k && s.oil > 0
            put(l, NotchArt.lantern(level: s.shift == k ? s.oil : NotchArt.oilSteps, lit: lit, small: k == .short), x: DenArt.lantern(k).x, bottom: DenArt.lantern(k).y)
        }
        pack.isHidden = !s.pack
        put(pack, NotchArt.pack, x: DenArt.pack.x - 5, bottom: DenArt.pack.y)
        mole.isHidden = !s.mole
        note.isHidden = s.page == nil
        put(mole, Ambience.mole(look: 0, lid: false), x: DenArt.mole.x, bottom: DenArt.mole.y)
        if old?.guests != s.guests || old?.asleep != s.asleep {
            people.values.forEach { $0.removeFromSuperlayer() }
            people = [:]
            for g in s.guests {
                let l = CALayer()
                l.magnificationFilter = .nearest
                l.contents = image(g).cgImage()
                l.frame = frame(g)
                crowd.addSublayer(l)
                people[g.who] = l
            }
        }
        bubble.isHidden = s.teller == nil
        if let who = s.teller, let l = people[who] {
            // Beside the head, on the side of the fire's smoke: never over a neighbor.
            bubble.contents = NotchArt.story.cgImage()
            bubble.frame = CGRect(x: l.frame.midX + 4, y: l.frame.minY + 12, width: 22, height: 18)
        }
        // What is in front answers first.
        things = []
        if s.pack { things.append((pack.frame.insetBy(dx: -6, dy: -6), .pack)) }
        for (k, l) in lanterns { things.append((l.frame.insetBy(dx: -3, dy: -4), .lantern(k))) }
        for g in s.guests { things.append((body(g), .dwarf(g.who))) }
        if s.mole { things.append((mole.frame, .mole)) }
        if s.keeps.feasts.contains(.birthday) { things.append((art(KeepArt.rect(.birthday)), .feast(.birthday))) }
        things.append((pip.frame, .pip))
        if s.page != nil { things.append((note.frame.insetBy(dx: -2, dy: -3), .page)) }
        things.append((rect(DenArt.fireX - 14, 40, 28, 42), .fire))
        for (i, f) in s.finds.enumerated() { let p = DenArt.place(i); things.append((rect(p.x, p.y, 13, 15), .find(f))) }
        if s.finds.isEmpty { things.append((rect(DenArt.shelf.x, 8, DenArt.shelf.w, 32), .shelf)) }
        things.append((rect(DenArt.sky.x - DenArt.sky.r, DenArt.sky.y - DenArt.sky.r, 2 * DenArt.sky.r, 2 * DenArt.sky.r), .sky))
        things.append((rect(DenArt.doorX - 13, 28, 27, 54), .door))
        for f in s.keeps.feasts where f != .birthday { things.append((art(KeepArt.rect(f)), .feast(f))) }
        for k in s.keeps.things where k != .rug { things.append((art(KeepArt.rect(k)), .keep(k))) }
        things.append((rect(37, 36, 32, 38), .bunk))
        if s.keeps.things.contains(.rug) { things.append((art(KeepArt.rect(.rug)), .keep(.rug))) }
    }

    private func art(_ r: (x: Int, y: Int, w: Int, h: Int)) -> CGRect { rect(r.x, r.y, r.w, r.h) }

    // MARK: The sheet of a day

    var isReading: Bool { !sheet.isHidden }
    func read(_ p: DayPage, bird: String) {
        sheet.show(p, bird: bird)
        sheet.isHidden = false
        hovered = .sheet
        onHover?(.sheet)
    }
    func putBack() { sheet.isHidden = true }

    private func stance(_ s: DenState.Spot) -> MinerArt.Stance { s == .left || s == .right ? .sit : .stand }
    private func image(_ g: DenState.Guest, holding: MinerArt.Held? = nil, blink: Bool = false) -> PixelImage {
        let shut = blink || state?.asleep == true
        return g.spot == .bunk ? DenArt.sleeper(g.who) : mirrored(MinerArt.figure(g.who, stance(g.spot), holding: holding ?? g.held, blink: shut), g.spot == .right)
    }
    private func mirrored(_ i: PixelImage, _ flip: Bool) -> PixelImage {
        guard flip else { return i }
        var c = PixelCanvas(width: i.width, height: i.height)
        c.blit(i, 0, 0, flip: true)
        return c.image
    }
    private func frame(_ g: DenState.Guest) -> CGRect {
        let n = MinerArt.figureSize
        func feet(_ x: Int, _ y: Int) -> CGRect { rect(x - MinerArt.figureX, y - MinerArt.figureFloor, n, n) }
        return switch g.spot {
        case .left: feet(DenArt.leftSeat, DenArt.floor + 6)
        case .right: feet(DenArt.rightSeat, DenArt.floor + 6)
        case .standing: feet(DenArt.standing, DenArt.floor + 6)
        case .door: feet(DenArt.doorX + 8, DenArt.floor + 8)
        case .bunk: rect(DenArt.bed.x, DenArt.bed.y, DenArt.bed.w, DenArt.bed.h)
        }
    }
    /// The dwarf without the empty border of the sprite.
    private func body(_ g: DenState.Guest) -> CGRect { g.spot == .bunk ? frame(g) : frame(g).insetBy(dx: 22, dy: 0).offsetBy(dx: 0, dy: 4).insetBy(dx: 0, dy: 12) }

    // MARK: Life

    /// While somebody looks: the fire burns, and now and then somebody blinks or drinks.
    func wake() {
        guard life == nil, !calm else { return }
        burn()
        let flicker = CAKeyframeAnimation(keyPath: "opacity")
        (flicker.values, flicker.duration, flicker.repeatCount) = ([1, 0.82, 0.95, 0.78, 1], 1.7, .infinity)
        flicker.preferredFrameRateRange = NotchView.rate
        glow.add(flicker, forKey: "flicker")
        life = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Double.random(in: 0.7...1.8)))
                guard !Task.isCancelled, let self else { return }
                self.gesture()
            }
        }
    }

    func rest() {
        life?.cancel()
        life = nil
        for l in [fire, glow, pip, sign] { l.removeAllAnimations() }
        hovered = nil
        putBack()
    }

    private func burn(high: Bool = false) {
        let a = NotchView.play((0..<DenArt.flames).map { DenArt.fire($0, high: high).cgImage() }, for: high ? 0.4 : 0.66)
        a.repeatCount = high ? 3 : .infinity
        fire.add(a, forKey: high ? "poked" : "burn")
    }

    private func gesture() {
        guard let s = state else { return }
        if s.asleep {
            if let g = s.guests.randomElement(), let l = people[g.who] { pop(PipArt.sleepy, over: l.frame.midX, l.frame.minY + (g.spot == .bunk ? 0 : 20), for: 2.2) }
            return
        }
        if Int.random(in: 0..<3) == 0 {
            if !s.pipAsleep { pip.add(NotchView.play([PipArt.image(s.plumage, Bool.random() ? .blink : .back).cgImage()], for: Bool.random() ? 0.14 : 0.8), forKey: "act") }
            return
        }
        guard let g = s.guests.filter({ $0.spot != .bunk }).randomElement(), let l = people[g.who] else { return }
        let sips = g.held == .mug && Bool.random()
        l.add(NotchView.play([sips ? image(g, holding: .sip).cgImage() : image(g, blink: true).cgImage()], for: sips ? 1.1 : 0.14), forKey: "act")
    }

    /// The answer to a click.
    func react(to t: DenThing) {
        guard !calm, let s = state else { return }
        switch t {
        case .dwarf(let who): if let l = people[who], s.guests.first(where: { $0.who == who })?.spot != .bunk, !s.asleep { hop(l) }
        case .mole: hop(mole)
        case .pip:
            pop(PipArt.heart, over: pip.frame.midX + 6, pip.frame.minY - 4, for: 1.3)
            if !s.pipAsleep { pip.add(NotchView.play((0..<6).map { PipArt.image(s.plumage, $0 % 2 == 0 ? .wingsUp : .wingsDown).cgImage() }, for: 0.5), forKey: "act") }
        case .fire: burn(high: true)
        default: break
        }
    }

    private func hop(_ l: CALayer) { l.add(NotchView.move("position.y", [0, -8, 0], [0, 0.5, 1], for: 0.28), forKey: "hop") }

    private func pop(_ image: PixelImage, over x: CGFloat, _ y: CGFloat, for seconds: Double) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        sign.contents = image.cgImage()
        sign.frame = CGRect(x: x, y: y, width: CGFloat(image.width) * Self.scale, height: CGFloat(image.height) * Self.scale)
        CATransaction.commit()
        NotchView.rise(sign, for: seconds, by: 14)
    }

    // MARK: Pointer

    func thing(at p: CGPoint) -> DenThing? { isReading ? .sheet : things.first { $0.rect.contains(p) }?.thing }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    override func mouseMoved(with event: NSEvent) { hover(thing(at: convert(event.locationInWindow, from: nil))) }
    override func mouseExited(with event: NSEvent) { hover(nil) }
    private func hover(_ t: DenThing?) {
        guard t != hovered else { return }
        hovered = t
        onHover?(t)
    }
    override func mouseDown(with event: NSEvent) {
        guard let t = thing(at: convert(event.locationInWindow, from: nil)) else { return }
        if t == .sheet { putBack(); return hover(thing(at: convert(event.locationInWindow, from: nil))) }
        react(to: t)
        onThing?(t)
    }
    /// The sheet is only looked at: every click belongs to the den.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
}

extension RGBA {
    var ns: NSColor { NSColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255) }
}

/// A day on paper: the date, a drawing, a few words.
@MainActor
final class SheetView: NSView {
    static let size = NSSize(width: 354, height: 142)
    static let points: CGFloat = 10.5, column: CGFloat = 172
    private let drawing = CALayer(), date = SheetView.label(10, .semibold), words = SheetView.label(SheetView.points, .medium)

    init() {
        super.init(frame: NSRect(origin: .zero, size: Self.size))
        wantsLayer = true
        layer?.backgroundColor = DayArt.paper.ns.cgColor
        layer?.cornerRadius = 3
        drawing.magnificationFilter = .nearest
        drawing.frame = CGRect(x: 14, y: 34, width: DayArt.width * 2, height: DayArt.height * 2)
        layer?.addSublayer(drawing)
        words.maximumNumberOfLines = 8
        for l in [date, words] { l.textColor = DayArt.lead.ns; addSubview(l) }
        date.frame = NSRect(x: 12, y: 12, width: 320, height: 14)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var isFlipped: Bool { true }

    private static func label(_ size: CGFloat, _ weight: NSFont.Weight) -> NSTextField {
        let l = NSTextField(wrappingLabelWithString: "")
        l.font = .systemFont(ofSize: size, weight: weight)
        l.isSelectable = false
        return l
    }

    static func name(_ p: DayPage, short: Bool = false) -> String {
        p.date.formatted(Date.FormatStyle(locale: Locale(identifier: "en_US"), timeZone: .gmt).weekday(short ? .abbreviated : .wide).day().month(.wide))
    }

    /// Height the words need beside the drawing.
    static func height(of p: DayPage, bird: String) -> CGFloat {
        let l = label(points, .medium)
        l.attributedStringValue = text(p, bird)
        return l.sizeThatFits(NSSize(width: column, height: 400)).height
    }
    private static func text(_ p: DayPage, _ bird: String) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 3
        return NSAttributedString(string: p.lines(bird: bird).joined(separator: "\n"),
                                  attributes: [.font: NSFont.systemFont(ofSize: points, weight: .medium), .foregroundColor: DayArt.lead.ns, .paragraphStyle: style])
    }

    func show(_ p: DayPage, bird: String) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        drawing.contents = DayArt.drawing(p).cgImage()
        CATransaction.commit()
        date.stringValue = "\(Self.name(p)) · \(p.depth) m"
        words.attributedStringValue = Self.text(p, bird)
        words.frame = NSRect(x: 170, y: 36, width: Self.column, height: Self.height(of: p, bird: bird))
        setAccessibilityLabel(p.lines(bird: bird).joined(separator: " "))
    }
}
