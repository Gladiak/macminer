import AppKit
import MacMinerCore

/// Something that waits for the player: Pip shows it, and the line under the crew says what a click does.
enum NotchNews: Equatable {
    case shift, maggra, question

    /// The first that matters. Nothing during a work shift: that time is for work.
    @MainActor static func now(_ e: GameEngine) -> NotchNews? {
        if e.isOnShift { return nil }
        if e.isShiftOver { return .shift }
        if e.isExpeditionBack { return .maggra }
        return e.hasChoice ? .question : nil
    }
    var text: String {
        switch self {
        case .shift: "The shift is over · open the pack"
        case .maggra: "Maggra is back · open her pack"
        case .question: "The crew has a question · open the mine"
        }
    }
    var image: PixelImage { self == .question ? NotchArt.question : NotchArt.pack }
}

/// The small counter beside Pip.
enum NotchCounter: String, CaseIterable {
    case none, depth, layer, shift
    var name: String {
        switch self {
        case .none: "Nothing"
        case .depth: "Depth"
        case .layer: "Progress of the layer"
        case .shift: "Time of the work shift"
        }
    }
    /// What it adds to both ears: they are always the same. The figure has room for its digits and a margin.
    func width(onShift: Bool, depth: Int) -> CGFloat {
        switch self {
        case .none: 0
        case .depth: depth < 1000 ? 42 : 50
        case .layer: 20
        case .shift: onShift ? 20 : 0
        }
    }
}

/// The mine around the notch. Closed, Brunilda digs on the left and Pip sits on the right with what it has to tell;
/// open, the black is the mouth of the shaft. Plain layers: Core Animation plays the sprites, the app sleeps meanwhile.
@MainActor
final class NotchView: NSView {
    /// Room for a sprite on each side of the camera. The counter widens the right ear, and Brunilda's corner of the mine the left one.
    static let ear: CGFloat = 46
    /// The little curves where the black meets the top edge of the screen.
    static let flare: CGFloat = 7
    static let openSize = NSSize(width: 400, height: 214)
    /// How much of the scene shows, from its top: the crew, without the health bar.
    static let sceneHeight: CGFloat = 166

    /// The notch itself, without ears.
    let notch: NSSize
    var onEnter: (() -> Void)?
    var onExit: (() -> Void)?
    var onClick: (() -> Void)?
    var onCaption: (() -> Void)?
    var onMenu: ((NSEvent) -> Void)?

    private let black = CAShapeLayer()
    /// Everything beside the camera: it goes when the notch opens or the ears are in.
    private let ears = CALayer()
    private let glow = CAGradientLayer()
    private let prop = CALayer(), cart = CALayer(), chips = CALayer(), lump = CALayer()
    private let dwarf = CALayer(), pip = CALayer(), item = CALayer(), sign = CALayer()
    private let number = CATextLayer(), track = CAShapeLayer(), ring = CAShapeLayer()
    /// The scene of the popover moves in here while the notch is open.
    let shaft = NSView()
    private let shade = ShadeView()
    private let caption = NSTextField(labelWithString: "")
    private(set) var isOpen = false
    private(set) var isTucked = false
    private var extra: CGFloat = 0

    init(notch: NSSize) {
        self.notch = notch
        super.init(frame: NSRect(x: 0, y: 0, width: notch.width + 2 * (Self.ear + Self.flare), height: notch.height))
        wantsLayer = true
        layer?.addSublayer(black)
        layer?.addSublayer(ears)
        // The pickaxe goes into the ground, not over the desktop.
        ears.masksToBounds = true
        black.fillColor = .black
        glow.type = .radial
        glow.colors = [NSColor(Theme.bronze).withAlphaComponent(0.34).cgColor, NSColor(Theme.bronze).withAlphaComponent(0).cgColor]
        (glow.startPoint, glow.endPoint) = (CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 1))
        ears.addSublayer(glow)
        prop.contents = NotchArt.prop.cgImage()
        for l in [prop, cart, dwarf, chips, lump, pip, item, sign] {
            l.magnificationFilter = .nearest
            l.contentsGravity = .resizeAspect
            ears.addSublayer(l)
        }
        sign.opacity = 0
        lump.opacity = 0
        number.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        number.fontSize = 11
        number.foregroundColor = NSColor(Theme.muted).cgColor
        number.contentsScale = 2
        number.alignmentMode = .left
        for r in [track, ring] {
            r.fillColor = nil
            r.lineWidth = 2.5
            r.lineCap = .round
        }
        track.strokeColor = NSColor(Theme.raised).cgColor
        for l in [number, track, ring] { ears.addSublayer(l) }

        shaft.wantsLayer = true
        shaft.clipsToBounds = true
        shaft.alphaValue = 0
        shaft.isHidden = true
        addSubview(shaft)
        shade.isHidden = true
        shade.alphaValue = 0
        addSubview(shade)
        caption.font = .systemFont(ofSize: 12, weight: .medium)
        caption.alignment = .center
        caption.lineBreakMode = .byTruncatingTail
        caption.alphaValue = 0
        addSubview(caption)
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel("The mine, around the notch")
        arrange()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: Shape

    private var side: CGFloat { Self.ear + extra }
    var closedSize: NSSize { NSSize(width: notch.width + 2 * (side + Self.flare), height: notch.height) }
    var openFrameSize: NSSize { NSSize(width: Self.openSize.width + 2 * Self.flare, height: Self.openSize.height) }
    /// Where the camera starts, in this view: always in the middle.
    func notchX(in width: CGFloat) -> CGFloat { (width - notch.width) / 2 }

    /// Always the same number of points, so that one shape can turn into the other.
    private static func outline(_ b: NSRect, radius r: CGFloat) -> CGPath {
        let x = b.minX, w = b.width, h = b.height, k = flare, p = CGMutablePath()
        p.move(to: CGPoint(x: x - k, y: 0))
        p.addQuadCurve(to: CGPoint(x: x, y: k), control: CGPoint(x: x, y: 0))
        p.addLine(to: CGPoint(x: x, y: h - r))
        p.addQuadCurve(to: CGPoint(x: x + r, y: h), control: CGPoint(x: x, y: h))
        p.addLine(to: CGPoint(x: x + w - r, y: h))
        p.addQuadCurve(to: CGPoint(x: x + w, y: h - r), control: CGPoint(x: x + w, y: h))
        p.addLine(to: CGPoint(x: x + w, y: k))
        p.addQuadCurve(to: CGPoint(x: x + w + k, y: 0), control: CGPoint(x: x + w, y: 0))
        p.closeSubpath()
        return p
    }

    var blackPath: CGPath {
        let x = notchX(in: bounds.width)
        if isOpen { return Self.outline(NSRect(origin: NSPoint(x: bounds.midX - Self.openSize.width / 2, y: 0), size: Self.openSize), radius: 22) }
        let ear = isTucked ? 0 : side
        return Self.outline(NSRect(x: x - ear, y: 0, width: notch.width + 2 * ear, height: notch.height), radius: 11)
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        arrange()
    }

    /// The floor under Pip and what it brings, from the top.
    private var floor: CGFloat { notch.height - 7 }

    private func arrange() {
        still {
            black.frame = bounds
            black.path = blackPath
            ears.frame = bounds
            let x = notchX(in: bounds.width), right = x + notch.width
            // From the edge: the cart, Brunilda, the prop beside the camera. Each only where there is room.
            let edge = x - side, ground = notch.height - 1, hasCart = extra >= 20, hasProp = extra >= 40
            for l in [cart, chips, lump] { l.isHidden = !hasCart }
            for l in [prop, glow] { l.isHidden = !hasProp }
            cart.frame = CGRect(x: edge + 8, y: ground - 14, width: 18, height: 14)
            prop.frame = CGRect(x: x - 18, y: ground - 34, width: 15, height: 34)
            glow.frame = CGRect(x: prop.frame.minX + CGFloat(NotchArt.flame.x) - 13, y: prop.frame.minY + CGFloat(NotchArt.flame.y) - 13, width: 27, height: 27)
            // The floor of the dwarf's sprite is the bottom of the notch.
            dwarf.frame = CGRect(x: edge - 1 + (hasCart ? 20 : 0), y: notch.height - 1 - CGFloat(MinerArt.floorY), width: CGFloat(MinerArt.width), height: CGFloat(MinerArt.height))
            pip.frame = CGRect(x: right + 5, y: floor - CGFloat(PipArt.feetY), width: CGFloat(PipArt.width), height: CGFloat(PipArt.height))
            // Where the tip of the pickaxe lands, in her sprite.
            let hit = dwarf.frame.minX + CGFloat(MinerArt.origin) + 18
            chips.frame = CGRect(x: hit - 6, y: ground - 7, width: 12, height: 7)
            lump.frame = CGRect(x: hit - 2, y: ground - 5, width: 4, height: 4)
            placeItem()
            number.frame = CGRect(x: right + Self.ear, y: notch.height / 2 - 7, width: 50, height: 14)
            let c = CGPoint(x: right + Self.ear + 7, y: notch.height / 2), circle = CGMutablePath()
            circle.addArc(center: c, radius: 6, startAngle: -.pi / 2, endAngle: 1.5 * .pi, clockwise: false)
            for r in [track, ring] { r.frame = bounds; r.path = circle }
            let scene = MineScene.sceneSize
            shaft.frame = NSRect(x: (bounds.width - scene.width) / 2, y: notch.height - 14, width: scene.width, height: Self.sceneHeight)
            shade.frame = shaft.frame
            caption.frame = NSRect(x: bounds.width / 2 - 180, y: Self.openSize.height - 28, width: 360, height: 16)
        }
    }

    private func placeItem() {
        guard let i = itemImage else { return }
        item.frame = CGRect(x: pip.frame.minX + 23, y: floor - CGFloat(i.height), width: CGFloat(i.width), height: CGFloat(i.height))
    }

    private func still(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }

    /// Black to clear on the four sides of the scene: the rock comes out of the notch.
    private final class ShadeView: NSView {
        private let sides = (0..<4).map { _ in CAGradientLayer() }
        override var isFlipped: Bool { true }
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            wantsLayer = true
            let w = bounds.width, h = bounds.height
            let rects = [CGRect(x: 0, y: 0, width: w, height: 40), CGRect(x: 0, y: 0, width: 46, height: h),
                         CGRect(x: w - 46, y: 0, width: 46, height: h), CGRect(x: 0, y: h - 45, width: w, height: 45)]
            let ends = [(CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 1)), (CGPoint(x: 0, y: 0.5), CGPoint(x: 1, y: 0.5)),
                        (CGPoint(x: 1, y: 0.5), CGPoint(x: 0, y: 0.5)), (CGPoint(x: 0.5, y: 1), CGPoint(x: 0.5, y: 0))]
            for (i, s) in sides.enumerated() {
                if s.superlayer == nil { layer?.addSublayer(s) }
                s.frame = rects[i]
                s.colors = [CGColor.black, CGColor(gray: 0, alpha: 0)]
                (s.startPoint, s.endPoint) = ends[i]
            }
        }
    }

    // MARK: Opening

    /// `animated` false: at once (Reduce Motion, or the popover needs the scene back).
    func setOpen(_ open: Bool, animated: Bool, done: (() -> Void)? = nil) {
        isOpen = open
        if open { shaft.isHidden = false; shade.isHidden = false }
        morph(animated ? (open ? 0.34 : 0.24) : 0)
        NSAnimationContext.runAnimationGroup { c in
            c.duration = animated ? (open ? 0.3 : 0.12) : 0
            for v in [shaft, shade, caption] { v.animator().alphaValue = open ? 1 : 0 }
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                if !self.isOpen { self.shaft.isHidden = true; self.shade.isHidden = true }
            }
        }
        guard let done else { return }
        if animated { DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { MainActor.assumeIsolated { done() } } } else { done() }
    }

    func setTucked(_ tucked: Bool, animated: Bool) {
        guard tucked != isTucked else { return }
        isTucked = tucked
        if !isOpen { morph(animated ? 0.25 : 0) }
    }

    private func morph(_ duration: Double) {
        still {
            if duration > 0 {
                let a = CABasicAnimation(keyPath: "path")
                a.fromValue = black.presentation()?.path ?? black.path
                a.duration = duration
                a.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.3, 1)
                black.add(a, forKey: "path")
                let f = CABasicAnimation(keyPath: "opacity")
                f.fromValue = ears.presentation()?.opacity ?? ears.opacity
                f.duration = duration * 0.6
                ears.add(f, forKey: "opacity")
            }
            black.path = blackPath
            ears.opacity = isOpen || isTucked ? 0 : 1
        }
    }

    // MARK: Content

    /// The line under the crew, in the color of the buttons when a click on it does something now.
    func say(_ text: String, ready: Bool) {
        guard caption.stringValue != text else { return }
        caption.stringValue = text
        caption.textColor = NSColor(ready ? Theme.brass : Theme.text)
        setAccessibilityValue(text)
    }

    /// The sprites of the ears, standing still.
    func dress(tier: PickaxeTier, look: PickaxeLook, plumage: Plumage, asleep: Bool, resting: Bool, calm: Bool) {
        let key = "\(tier) \(look) \(plumage) \(asleep) \(resting) \(calm)"
        guard key != spriteKey else { return }
        spriteKey = key
        stroke = (0..<Self.strokeFrames).map { MinerArt.frame(id: 0, phase: Double($0) / Double(Self.strokeFrames), tier: tier, look: look).cgImage() }
        poses = Dictionary(uniqueKeysWithValues: PipArt.Pose.allCases.map { ($0, PipArt.image(plumage, $0).cgImage()) })
        (canWork, canPlay, isAsleep) = (!calm && !resting, !calm, asleep)
        dwarf.removeAllAnimations()
        pip.removeAllAnimations()
        still {
            dwarf.contents = stroke[0]
            pip.contents = poses[asleep ? .sleep : .perch]!
        }
    }

    /// Brunilda's corner: the cart fills with the layer, in the colors of the rock she is digging.
    /// Always full when layers fly by, like the beard in the menu bar.
    func furnish(_ e: GameEngine) {
        let load = Double(MenuBarIcon.step(progress: e.layerProgress, layersPerSecond: e.layersPerSecond)) / Double(MenuBarIcon.steps)
        let biome = e.biome, style = Tiles.style(for: biome), rock = "\(biome.look) \(biome.cycle)", rows = Int((min(1, max(0, load)) * Double(NotchArt.cartLoads)).rounded())
        guard rock != rockKey || rows != cartRows else { return }
        if rock != rockKey { chipFrames = NotchArt.chips(style).map { $0.cgImage() } }
        (rockKey, cartRows) = (rock, rows)
        still {
            cart.contents = NotchArt.cart(load: rows, style).cgImage()
            lump.contents = NotchArt.lump(style).cgImage()
        }
    }

    /// Pip has something to tell, or not any more. One flutter when it arrives; then it waits, still.
    func show(news: NotchNews?) {
        guard news != self.news else { return }
        self.news = news
        prize = nil
        showItem(news?.image)
    }

    /// A good find or a fallen guardian: Pip cheers and shows the gem for a while, unless it has news.
    func cheer(_ gem: GemType) {
        guard news == nil, !isOpen, !isTucked else { return }
        prize = Date().addingTimeInterval(6)
        showItem(NotchArt.gem(gem))
    }

    private func showItem(_ image: PixelImage?) {
        itemImage = image
        still {
            item.contents = image?.cgImage()
            item.opacity = image == nil ? 0 : 1
            placeItem()
        }
        guard image != nil, canPlay, !isOpen, !isTucked else { return }
        flutter()
        item.add(Self.move("position.y", [-26, 0, -3, 0], [0, 0.6, 0.8, 1], for: 0.45), forKey: "drop")
    }

    /// `value`: the figure for the depth, 0...1 for the rings.
    func show(counter: NotchCounter, depth: Int, value: Double, onShift: Bool) {
        let width = counter.width(onShift: onShift, depth: depth)
        if width != extra { extra = width; arrange() }
        still {
            let isRing = width > 0 && counter != .depth
            number.isHidden = counter != .depth
            (track.isHidden, ring.isHidden) = (!isRing, !isRing)
            if counter == .depth { let text = "\(depth) m"; if number.string as? String != text { number.string = text } }
            ring.strokeColor = NSColor(counter == .shift ? Theme.brass : Theme.gem).cgColor
            // Sixty steps: a redraw a second would be wasted on less.
            let step = (min(1, max(0, value)) * 60).rounded(.down) / 60
            if ring.strokeEnd != step { ring.strokeEnd = step }
        }
    }

    // MARK: Gestures

    /// One stroke of the pickaxe, exactly as in the mine: Brunilda gives several in a sequence.
    /// Every other frame of the mine: at this size the eye doesn't miss the rest, and the screen draws half as often.
    static let strokeFrames = MinerArt.stations[0].frameCount / 2
    static let strokeDuration = MinerArt.sequenceDuration / Double(MinerArt.stations[0].loops)
    /// Strokes in a row before she catches her breath.
    static let strokes = 3
    private var spriteKey = "", rockKey = "", cartRows = -1, chipFrames: [CGImage] = []
    private var stroke: [CGImage] = [], poses: [PipArt.Pose: CGImage] = [:]
    private var canWork = false, canPlay = false, isAsleep = false
    private var nextWork = Date.distantPast, nextPlay = Date.distantPast
    private var news: NotchNews?, prize: Date?, itemImage: PixelImage?

    /// Called once a second. Short gestures at the pace of the game, with real pauses between them: slow motion looks
    /// broken, and something that never stops at the edge of the eye is a nuisance. Between gestures nothing is drawn.
    func live(at now: Date, pace: Double) {
        if let end = prize, now >= end { prize = nil; showItem(nil) }
        guard !isOpen, !isTucked else { return }
        if canWork, now >= nextWork {
            nextWork = now.addingTimeInterval(.random(in: 14...22))
            let seconds = Self.strokeDuration * Double(Self.strokes) / pace
            dwarf.add(Self.play((0..<Self.strokes).flatMap { _ in stroke }, for: seconds), forKey: "work")
            if !chips.isHidden, chipFrames.count == 4 { dig(for: seconds) }
        }
        guard canPlay, now >= nextPlay else { return }
        nextPlay = now.addingTimeInterval(.random(in: 5...11))
        if isAsleep { return pop(PipArt.sleepy, for: 2.4) }
        switch Int.random(in: 0..<10) {
        case 0..<4: act([(.blink, 1)])
        case 4: act([(.blink, 1), (.perch, 2), (.blink, 1)])
        case 5: act([(.back, 18)])
        case 6: act([(.preen, 14)])
        case 7: hop(2)
        case 8: flutter()
        default:
            act([(.sing, 4), (.perch, 2), (.sing, 6)])
            pop(PipArt.note, for: 1.4)
        }
    }

    /// The chips of every stroke, then a lump over her shoulder into the cart.
    private func dig(for seconds: Double) {
        let hit = Self.strokeFrames * 25 / 32
        let one = (0..<Self.strokeFrames).map { chipFrames[$0 < hit ? 3 : min(3, ($0 - hit) / 2)] }
        chips.add(Self.play((0..<Self.strokes).flatMap { _ in one }, for: seconds), forKey: "chips")
        let from = CGPoint(x: lump.frame.midX, y: lump.frame.midY), to = CGPoint(x: cart.frame.midX, y: cart.frame.minY + 5), arc = CGMutablePath()
        arc.move(to: from)
        arc.addQuadCurve(to: to, control: CGPoint(x: (from.x + to.x) / 2, y: -8))
        let fly = CAKeyframeAnimation(keyPath: "position"), show = CABasicAnimation(keyPath: "opacity")
        fly.path = arc
        (show.fromValue, show.toValue) = (1, 1)
        for a in [fly, show] {
            a.beginTime = CACurrentMediaTime() + seconds
            a.duration = 0.55
            a.preferredFrameRateRange = Self.rate
        }
        lump.add(fly, forKey: "fly")
        lump.add(show, forKey: "show")
    }

    /// For the snapshots: one moment of the stroke, 0..<`strokeFrames`.
    func hold(stroke i: Int) {
        let hit = Self.strokeFrames * 25 / 32
        still {
            dwarf.contents = stroke[i]
            chips.contents = i < hit ? nil : chipFrames[min(3, (i - hit) / 2)]
        }
    }

    /// Poses in tenths of a second.
    private func act(_ steps: [(PipArt.Pose, Int)]) {
        let images = steps.flatMap { s in Array(repeating: poses[s.0]!, count: s.1) }
        pip.add(Self.play(images, for: Double(images.count) * 0.1), forKey: "act")
    }

    private func hop(_ times: Int) {
        let ys: [Double] = (0..<times).flatMap { _ -> [Double] in [0, -5] } + [0]
        pip.add(Self.move("position.y", ys, ys.indices.map { Double($0) / Double(ys.count - 1) }, for: 0.26 * Double(times)), forKey: "hop")
    }

    private func flutter() {
        guard !poses.isEmpty else { return }
        let images = (0..<10).map { poses[$0 % 2 == 0 ? .wingsUp : .wingsDown]! }
        pip.add(Self.play(images, for: 0.8), forKey: "act")
        pip.add(Self.move("position.y", [0, -5, -4, -6, 0], [0, 0.25, 0.5, 0.75, 1], for: 0.8), forKey: "hop")
    }

    /// A note or a z that rises from its head and fades.
    private func pop(_ image: PixelImage, for seconds: Double) {
        still {
            sign.contents = image.cgImage()
            sign.frame = CGRect(x: pip.frame.minX + 25, y: 6, width: CGFloat(image.width), height: CGFloat(image.height))
        }
        sign.add(Self.move("position.y", [6, -4], [0, 1], for: seconds), forKey: "rise")
        let o = CAKeyframeAnimation(keyPath: "opacity")
        (o.values, o.keyTimes, o.duration) = ([0, 1, 1, 0], [0, 0.15, 0.6, 1], seconds)
        o.preferredFrameRateRange = Self.rate
        sign.add(o, forKey: "fade")
    }

    /// The images one after the other, once, all for the same time.
    static func play(_ images: [CGImage], for seconds: Double) -> CAKeyframeAnimation {
        let a = CAKeyframeAnimation(keyPath: "contents")
        a.values = images
        a.calculationMode = .discrete
        a.duration = seconds
        a.preferredFrameRateRange = rate
        return a
    }
    /// Small sprites don't need the 120 frames of the screen.
    private static let rate = CAFrameRateRange(minimum: 24, maximum: 30, preferred: 30)

    private static func move(_ key: String, _ values: [Double], _ times: [Double], for seconds: Double) -> CAKeyframeAnimation {
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = values
        a.keyTimes = times.map { NSNumber(value: $0) }
        a.isAdditive = true
        a.duration = seconds
        a.preferredFrameRateRange = rate
        a.timingFunctions = (1..<values.count).map { CAMediaTimingFunction(name: $0 % 2 == 1 ? .easeOut : .easeIn) }
        return a
    }

    // MARK: Mouse

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if isOpen, p.y > shaft.frame.maxY { onCaption?() } else { onClick?() }
    }
    override func rightMouseDown(with event: NSEvent) { onMenu?(event) }
    override func accessibilityPerformPress() -> Bool { onCaption?(); return true }

    /// Labels and empty rock leave the click to this view; the scene takes its own.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let v = super.hitTest(point)
        return v === caption || v === shaft ? self : v
    }

    /// For `--notch open`: a still image where the live scene would be.
    func showStill(_ image: CGImage) {
        let v = NSImageView(frame: NSRect(origin: .zero, size: MineScene.sceneSize))
        v.image = NSImage(cgImage: image, size: MineScene.sceneSize)
        host(v)
    }

    /// Hangs the scene from the top: what doesn't fit is its lower end.
    func host(_ v: NSView) {
        v.removeFromSuperview()
        v.setFrameOrigin(NSPoint(x: 0, y: Self.sceneHeight - MineScene.sceneSize.height))
        shaft.addSubview(v)
    }
}

/// What the notch says under the crew: the one thing worth knowing now.
enum NotchCaption {
    @MainActor static func text(_ e: GameEngine) -> String {
        if e.isPaused { return "Paused at \(e.state.depth) m" }
        if e.isOnShift { return "On shift · \(NumberFormat.duration(e.state.shiftRemaining)) left" }
        if let news = NotchNews.now(e) { return news.text }
        if let g = e.guardianName(at: e.state.depth) {
            let left = e.layerSecondsLeft
            return left < 86_400 ? "\(g) · \(NumberFormat.duration(left)) left" : g
        }
        let next = Guardian.next(from: e.state.depth), meters = next - e.state.depth
        if meters <= 10, let g = e.guardianName(at: next) { return "\(e.state.depth) m · \(g) in \(meters) m" }
        return "\(e.state.depth) m · \(e.biome.name)"
    }
}
