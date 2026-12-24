import AppKit
import SpriteKit
import MacMinerCore

/// The effects grid is 184×122. Terrain and crew use 368×244 textures
/// without changing camera coordinates, hit testing or popover size.
@MainActor
final class MineScene: SKScene {
    // Scene grid, in art pixels.
    nonisolated static let T = 12, W = 184, H = 122
    nonisolated static let OX = Int((Double(W) / 2 - Double(7 * T + 6)).rounded())
    static let shaft = [6, 7, 8]
    static let pixelScale: CGFloat = 2
    static let sceneSize = CGSize(width: CGFloat(W) * pixelScale, height: CGFloat(H) * pixelScale)
    /// Light map resolution (half the art: the linear filter smooths them).
    static let LW = W / 2, LH = H / 2 + 1

    let engine: GameEngine
    var quality: GraphicsQuality = .high { didSet { applyQuality() } }

    // Software layers
    private let layers = MineLayers()
    let pip = PipActor()
    private let ambience = Ambience()
    /// Multiplies the whole scene by the color of the hour.
    private let daylight = SKSpriteNode(color: .white, size: MineScene.sceneSize)
    /// macOS "Reduce motion": no shakes, no flashes, less in the air.
    private var calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    /// Seconds of slow motion left, and the ring of light of a fallen guardian (0…1).
    private var slow = 0.0
    private var ring: (y: Double, t: Double, col: RGBA)?
    private var mid = PixelCanvas(width: W, height: H)
    private var fg = PixelCanvas(width: fgW, height: fgH)
    private var lightBytes = [UInt8](repeating: 255, count: LW * LH * 4)
    private var glowBytes = [UInt8](repeating: 0, count: LW * LH * 4)
    private var lightProd = [Float](repeating: 1, count: LW * LH)
    private var glowAcc = [Float](repeating: 0, count: LW * LH * 3)

    private let midTex = SKMutableTexture(size: CGSize(width: W, height: H))
    /// The foreground at half size, one row taller for the fraction of the scroll.
    private static let fgW = W / 2, fgH = H / 2 + 1
    private let fgTex = SKMutableTexture(size: CGSize(width: fgW, height: fgH))
    private var fgRow = Int.min
    private let lightTex = SKMutableTexture(size: CGSize(width: LW, height: LH))
    private let glowTex = SKMutableTexture(size: CGSize(width: LW, height: LH))

    // Nodes
    private let tilt = SKEffectNode()
    private let world = SKNode()
    private var lightSprite: SKSpriteNode!
    private var glowSprite: SKSpriteNode!
    private var fgSprite: SKSpriteNode!
    private var gradeSprite: SKSpriteNode!
    private var vignetteSprite: SKSpriteNode!
    private let overlay = SKNode()
    private let depthLine = SKSpriteNode()
    private var dustNodes: [SKSpriteNode] = []

    // Visual state
    private struct Particle { var x, y, vx, vy, life: Double; var col: RGBA; var g: Double }
    private struct Chunk { var img: PixelImage; var sx, sy: Int; var x, y, vx, vy, life: Double; var s: Int }
    private struct Light { var x, y, r: Double; var col: RGBA; var i: Double }
    private struct Dust { var x, y, vx, vy, s, ph: Double }

    private var camY: Double = 0
    private var minerY: Double = 0
    private var minerVY: Double = 0
    private var crewSequence: Double = 0
    private var particles: [Particle] = []
    private var chunks: [Chunk] = []
    private var lights: [Light] = []
    private var dust: [Dust] = []
    /// The dynamite's fire: round puffs that swell, cool down into smoke and fall apart. `age` is negative until they start.
    private struct Puff { var x, y, r, age, life: Double }
    private var puffs: [Puff] = []
    private var spark: (x: Double, y: Double, t: Double)?
    private var shake: Double = 0
    private var flash: Double = 0
    private var hitFlash: Double = 0
    private var lastTime: TimeInterval = 0
    private var clock: Double = 0
    private var crackCache: [Int: [(Int, Int)]] = [:]
    private var lastSay: Double = -10
    private struct Rewards {
        var pixels = Big.zero
        var gems = Big.zero
        var best: GemType?
        var layers = 0
    }
    private var pending = Rewards()
    private var lastFloat: Double = -10
    private var dwarfSpots: [Int: CGPoint] = [:]
    private var engineListener: UUID?
    private var shownDepth = -1
    private var useTilt = true, useDust = true, useFg = true

    init(engine: GameEngine) {
        self.engine = engine
        super.init(size: Self.sceneSize)
        scaleMode = .aspectFill
        backgroundColor = NSColor(srgbRed: 0.05, green: 0.035, blue: 0.07, alpha: 1)
        anchorPoint = .zero
        buildNodes()
        snapCamera()
        applyQuality()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    // MARK: Setup

    private func sprite(_ tex: SKTexture, linear: Bool = false) -> SKSpriteNode {
        tex.filteringMode = linear ? .linear : .nearest
        let s = SKSpriteNode(texture: tex, size: Self.sceneSize)
        s.anchorPoint = .zero
        return s
    }

    private func buildNodes() {
        tilt.shouldEnableEffects = false
        addChild(tilt)
        tilt.addChild(world)

        layers.attach(to: world)

        pip.attach(to: world)
        let midSprite = sprite(midTex)
        midSprite.zPosition = 1
        world.addChild(midSprite)

        lightSprite = sprite(lightTex, linear: true)
        lightSprite.size = CGSize(width: CGFloat(Self.LW) * 4, height: CGFloat(Self.LH) * 4)
        lightSprite.position = CGPoint(x: 0, y: Self.sceneSize.height - lightSprite.size.height)
        lightSprite.blendMode = .multiply
        lightSprite.zPosition = 2
        world.addChild(lightSprite)

        glowSprite = sprite(glowTex, linear: true)
        glowSprite.size = lightSprite.size
        glowSprite.position = lightSprite.position
        glowSprite.blendMode = .add
        glowSprite.zPosition = 3
        world.addChild(glowSprite)

        dust = (0..<46).map { _ in
            Dust(x: .random(in: 0..<Double(Self.W)), y: .random(in: 0..<Double(Self.H)), vx: .random(in: -1...1),
                 vy: -1 - .random(in: 0...2), s: 0.5 + .random(in: 0...1.1), ph: .random(in: 0...6))
        }
        for d in dust {
            let n = SKSpriteNode(texture: EffectTextures.dot)
            n.size = CGSize(width: d.s * 2.4, height: d.s * 2.4)
            n.blendMode = .add
            n.zPosition = 4
            dustNodes.append(n)
            world.addChild(n)
        }

        fgSprite = sprite(fgTex, linear: true)
        fgSprite.size = CGSize(width: CGFloat(Self.fgW) * Self.pixelScale * 2, height: CGFloat(Self.fgH) * Self.pixelScale * 2)
        fgSprite.alpha = 0.38
        fgSprite.zPosition = 5
        world.addChild(fgSprite)

        gradeSprite = SKSpriteNode(texture: EffectTextures.grade, size: Self.sceneSize)
        gradeSprite.anchorPoint = .zero
        gradeSprite.blendMode = .multiplyX2
        gradeSprite.alpha = 0.35
        gradeSprite.zPosition = 6
        addChild(gradeSprite)

        // A soft warm brightness gain, strongest in the middle and fading out towards the edges.
        // It multiplies the colors (`.multiplyX2`, 50% gray = unchanged) instead of adding light,
        // so blacks stay black and the pixel art keeps its contrast and saturation.
        let lift = SKSpriteNode(texture: EffectTextures.centerGain(size: Self.sceneSize), size: Self.sceneSize)
        lift.anchorPoint = .zero
        lift.blendMode = .multiplyX2
        lift.zPosition = 6.5
        addChild(lift)

        vignetteSprite = SKSpriteNode(texture: EffectTextures.vignette(size: Self.sceneSize), size: Self.sceneSize)
        vignetteSprite.anchorPoint = .zero
        vignetteSprite.alpha = 0.24
        vignetteSprite.zPosition = 7
        addChild(vignetteSprite)

        daylight.anchorPoint = .zero
        daylight.blendMode = .multiply
        daylight.zPosition = 6.2
        addChild(daylight)

        overlay.zPosition = 10
        addChild(overlay)
        depthLine.anchorPoint = CGPoint(x: 0, y: 1)
        depthLine.alpha = 0.6
        overlay.addChild(depthLine)
    }

    private func applyQuality() {
        switch quality {
        case .high: (useTilt, useDust, useFg) = (true, true, true)
        case .balanced: (useTilt, useDust, useFg) = (false, true, true)
        case .saver: (useTilt, useDust, useFg) = (false, false, false)
        }
        if useTilt {
            if tilt.shader == nil { tilt.shader = TiltShift.shader() }
            tilt.shouldEnableEffects = true
        } else {
            tilt.shouldEnableEffects = false
        }
        fgSprite.isHidden = !useFg
        for n in dustNodes { n.isHidden = !useDust }
        view?.preferredFramesPerSecond = quality.framesPerSecond
    }

    override func didMove(to view: SKView) {
        let scale = view.window?.backingScaleFactor ?? 2
        tilt.shader?.uniformNamed("u_height")?.floatValue = Float(Self.sceneSize.height * scale)
        view.preferredFramesPerSecond = quality.framesPerSecond
        if engineListener == nil {
            engineListener = engine.addListener { [weak self] e in self?.handle(e) }
        }
    }

    override func willMove(from view: SKView) {
        if let engineListener { engine.removeListener(engineListener) }
        engineListener = nil
    }

    /// Snaps camera and dwarf back to the current layer (after import, offline, reopening).
    func snapCamera() {
        calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        slow = 0
        ring = nil
        let d = engine.state.depth
        camY = cameraTarget
        minerY = Double(d * Self.T - 12)
        minerVY = 0
        particles.removeAll()
        chunks.removeAll()
        puffs.removeAll()
        pending = Rewards()
        lastFloat = -10
        lastTime = 0
    }

    /// The view sinks together with the layer being dug, so it scrolls all the time instead of
    /// jumping when the layer breaks: at that moment only the dwarves drop.
    private var cameraTarget: Double {
        (Double(engine.state.depth) + min(1, max(0, engine.layerProgress)) - 1) * Double(Self.T) - Double(MineArt.floor)
    }

    /// What whole art pixels leave out of the scroll, in half points.
    private var scrollRest: Double { ((camY - camY.rounded()) * Double(Self.pixelScale) * 2).rounded() / 2 }

    // MARK: Coordinates

    /// From art pixels (y down) to scene points (y up).
    private func scenePoint(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: x * Self.pixelScale, y: Self.sceneSize.height - y * Self.pixelScale)
    }

    private func h(_ a: Int, _ b: Int, _ s: Int) -> Double { Tiles.h(a, b, s) }

    private func biome(_ r: Int) -> Biome { Biome.at(depth: max(0, r), mine: engine.mine) }

    // MARK: Engine events

    private func handle(_ e: GameEvent) {
        let T = Self.T, cx = Double(Self.OX + 7 * T + 6)
        switch e {
        case let .layerBroken(depth, finds, pixels):
            pip.nudge()
            if finds.contains(where: { $0.type.isRare }) { pip.cheer() }
            let pal = Tiles.style(for: biome(depth)).palette
            // The crew takes its terraces down one row too: a little rubble, none in a rush.
            if chunks.count < 12 {
                for c in [4, 5, 9, 10] {
                    if let up = MineArt.rowsUp(column: c) { shatter(depth - up, c, pieces: 2) }
                }
            }
            if chunks.count < 90 {
                for c in Self.shaft { shatter(depth, c) }
            }
            burst(cx, Double(depth * T + 6), particles.count > 200 ? 6 : 22, Array(pal[1...]), 1.4)
            burst(cx, Double(depth * T + 4), 10, [RGBA(r: 200, g: 190, b: 210, a: 150), RGBA(r: 160, g: 150, b: 170, a: 120)], 0.5)
            pending.layers += 1
            pending.pixels += pixels
            if !calm { finds.prefix(3).forEach { fly($0, from: depth) } }
            for find in finds {
                pending.gems += find.value
                if pending.best.map({ $0.rawValue < find.type.rawValue }) ?? true {
                    pending.best = find.type
                }
                let (main, dark) = Pal.gem(find.type)
                let x = Double(Self.OX + (Self.shaft[0] + find.column) * T + 6)
                burst(x, Double(depth * T + 6), 14, [main, RGBA(0xFFFFFF), dark], 1.2)
            }
        case let .bulkLayers(count, _, _):
            burst(cx, Double(engine.state.depth * T), 40, [RGBA(0xFFD36B), RGBA(0xFFFFFF), RGBA(0xB9C2CF)], 2)
            floatText("+\(count) layers", color: RGBA(0xFFD36B), at: cx, Double(engine.state.depth * T - 22))
        case .explosion:
            pip.startle()
            flash = 1
            shake = 5
            blast(cx, Double(engine.state.depth * T + 2))
        case let .guardianFelled(g, depth, _, _):
            let glow = GuardianArt.glow(g, in: engine.mine)
            pip.cheer()
            flash = 1
            shake = 4
            crumble(g, depth: depth)
            slow = calm ? 0 : 0.7
            ring = (Double(depth * T + 18), 0, glow)
            for r in 0..<3 { burst(cx, Double((depth + r) * T + 6), 26, [glow, RGBA(0xFFFFFF), RGBA(0x8D9494), RGBA(0x515862)], 1.8) }
        case let .weakSpotStruck(column, streak, _, find):
            let x = Double(Self.OX + (Self.shaft[0] + column) * T + 6), y = Double(engine.state.depth * T + 4)
            burst(x, y, 24, [RGBA(0xFFD36B), RGBA(0xFFFFFF), RGBA(0xFFF3C4)], 1.5)
            floatText(streak == 1 ? "CRACK!" : "CRACK ×\(streak)", color: RGBA(0xFFD36B), at: x, y - 14)
            spark = (x, y, 1)
            hitFlash = 1
            shake = max(shake, 2)
            if let find {
                pip.cheer()
                if !calm { fly(find, from: engine.state.depth) }
            }
        case .pipPetted: pip.petted()
        case .shiftClaimed, .expeditionClaimed, .contractClaimed, .oathKept, .stakeDriven, .visitAccepted, .reborn: pip.cheer()
        case let .biomeEntered(b):
            announce(b)
        case let .dwarfJoined(d):
            say(d, "Here I am! Let's dig!")
        default:
            break
        }
    }

    // MARK: Clicks

    override func mouseDown(with event: NSEvent) {
        let p = event.location(in: self)
        if pip.contains(CGPoint(x: p.x, y: Self.sceneSize.height - p.y)) {
            engine.petPip()
            return
        }
        // The weak spot is generous: a finger's width around the ring.
        if !engine.isPaused, let at = weakSpotCenter,
           hypot(Double(p.x / Self.pixelScale) - Double(at.x), Double((Self.sceneSize.height - p.y) / Self.pixelScale) + camY - Double(at.y)) < 11 {
            engine.strikeWeakSpot()
            return
        }
        engine.manualHit()
        let T = Self.T
        let x = min(max(Double(p.x / Self.pixelScale), Double(Self.OX + 6 * T + 2)), Double(Self.OX + 9 * T - 2))
        let y = Double(engine.state.depth * T)
        let pal = Tiles.style(for: biome(engine.state.depth)).palette
        burst(x, y, 7, [pal[2], pal[3], pal[4], RGBA(0xFFF3C4)], 1)
        spark = (x, y, 1)
        hitFlash = 1
        shake = max(shake, 0.8)
    }

    // MARK: Effects

    private func burst(_ x: Double, _ y: Double, _ n: Int, _ cols: [RGBA], _ sp: Double = 1) {
        guard !cols.isEmpty else { return }
        for _ in 0..<n where particles.count < 320 {
            let a = Double.random(in: 0..<(2 * .pi)), v = (0.4 + .random(in: 0...1.6)) * sp
            particles.append(Particle(x: x, y: y, vx: cos(a) * v, vy: sin(a) * v - 1.2 * sp,
                                      life: 30 + .random(in: 0...30), col: cols.randomElement()!, g: 1))
        }
    }

    /// Each block shatters into chunks (9 of 4×4, or 4 of 6×6) that fly off and fall back.
    private func shatter(_ r: Int, _ c: Int, pieces: Int = 3) {
        let slab = MineArt.slab(MineLayers.biome(row: r, column: c, mine: engine.mine), variant: Int(h(r, c, 1) * 16), surface: true,
                                meadow: r == MineLayers.top(column: c, depth: 0))
        var img = PixelImage(width: Self.T, height: Self.T)
        for y in 0..<Self.T {
            for x in 0..<Self.T { img[x, y] = slab[x * 2, y * 2] }
        }
        let T = Self.T, s = T / pieces
        // Terrace rubble falls into the shaft with less force.
        let push = pieces == 3 ? Double(c - 7) * 0.5 : Double(7 - c) * 0.12, lift = pieces == 3 ? 1.0 : 0.45
        for i in 0..<pieces {
            for j in 0..<pieces {
                chunks.append(Chunk(img: img, sx: i * s, sy: j * s, x: Double(Self.OX + c * T + i * s), y: Double(r * T + j * s),
                                    vx: (Double(i - 1) * 0.7 + .random(in: -0.4...0.4)) * lift + push,
                                    vy: (-1.4 - .random(in: 0...1.6) + Double(j - 1) * 0.3) * lift, life: 45 + .random(in: 0...25), s: s))
            }
        }
    }

    /// A charge of dynamite: fire and smoke, a ring of light, rock thrown out of the shaft and embers falling back.
    private func blast(_ x: Double, _ y: Double) {
        puffs.removeAll()
        puffs.append(Puff(x: x, y: y, r: calm ? 12 : 17, age: 0, life: 0.9))
        guard !calm else { return }
        for i in 0..<8 {
            let a = -.pi * (0.04 + 0.92 * Double(i) / 7), far = Double.random(in: 11...21)
            puffs.append(Puff(x: x + cos(a) * far, y: y + sin(a) * far * 0.8, r: .random(in: 7...12),
                              age: -.random(in: 0.03...0.2), life: .random(in: 0.9...1.4)))
        }
        ring = (y, 0, RGBA(0xFFB347))
        let d = engine.state.depth
        if chunks.count < 90 {
            for c in Self.shaft { shatter(d, c) }
            for c in [4, 5, 9, 10] { if let up = MineArt.rowsUp(column: c) { shatter(d - up, c, pieces: 2) } }
        }
        burst(x, y, 60, [RGBA(0xFFFDE8), RGBA(0xFFD36B), RGBA(0xFF9A3A), RGBA(0xFF6A20), RGBA(0xB0301A)], 2.4)
        burst(x, y, 16, [RGBA(0xE23B3B), RGBA(0x9C2A24), RGBA(0x4A2F22)], 1.7)
    }

    private static let fire = [RGBA(0xFFFDE8), RGBA(0xFFE08A), RGBA(0xFFB347), RGBA(0xFF6A20), RGBA(0xB0301A), RGBA(0x5A3A38), RGBA(0x362B33)]

    private func drawPuffs(cy: Int) {
        for p in puffs where p.age > 0 {
            let t = p.age / p.life, r = p.r * (1 - pow(1 - min(1, t * 1.6), 3))
            // Smoke rises.
            let x0 = Int(p.x.rounded()), y0 = Int((p.y - t * t * 9).rounded()) - cy, n = Int(r.rounded(.up))
            for dy in -n...n {
                for dx in -n...n {
                    let d = Double(dx * dx + dy * dy).squareRoot() / max(1, r)
                    // The edge is ragged; then holes open in the smoke.
                    let grain = h((dx + n) / 2, (dy + n) / 2 &+ Int(p.r * 10), 77)
                    if d > 1 - 0.22 * grain || t > 0.58 && grain < (t - 0.58) * 2.4 { continue }
                    let heat = t * 1.2 + d * 0.28 + (grain - 0.5) * 0.18
                    mid.plot(x0 + dx, y0 + dy, Self.fire[max(0, min(Self.fire.count - 1, Int(heat * Double(Self.fire.count))))])
                }
            }
            if t < 0.6 { lights.append(Light(x: p.x, y: Double(y0), r: p.r * 3, col: RGBA(0xFF9A3A), i: (0.6 - t) * 1.4)) }
        }
    }

    /// A guardian breaks into pieces of its own face, thrown away from the middle.
    private func crumble(_ g: Guardian, depth: Int) {
        let face = GuardianArt.draw(g, eyes: .shut, mine: engine.mine, phases: Ancient.isAt(depth) ? 0 : nil), side = GuardianArt.size / 2, s = 4
        var img = PixelImage(width: side, height: side)
        for y in 0..<side { for x in 0..<side { img[x, y] = face[x * 2, y * 2] } }
        let left = Double(Self.OX + Self.shaft[0] * Self.T), top = Double(depth * Self.T)
        for i in 0..<(side / s) {
            for j in 0..<(side / s) {
                let dx = Double(i * s + 2 - side / 2) / Double(side / 2), dy = Double(j * s + 2 - side / 2) / Double(side / 2)
                chunks.append(Chunk(img: img, sx: i * s, sy: j * s, x: left + Double(i * s), y: top + Double(j * s),
                                    vx: dx * 2.1 + .random(in: -0.4...0.4), vy: dy * 1.2 - 2.4 - .random(in: 0...1.2),
                                    life: 80 + .random(in: 0...40), s: s))
            }
        }
    }

    /// Cracks: deterministic branches per block, revealed as damage grows.
    private func crackPoints(_ r: Int, _ c: Int) -> [(Int, Int)] {
        let key = r &* 64 &+ c
        if let p = crackCache[key] { return p }
        if crackCache.count > 200 { crackCache.removeAll() }
        var pts: [(Int, Int)] = []
        let cx = 4 + Int(h(r, c, 21) * 4), cy = 4 + Int(h(c, r, 22) * 4)
        for b in 0..<5 {
            var x = Double(cx), y = Double(cy)
            let ang = h(r * 7 + b, c, 23) * .pi * 2 + Double(b) * 1.3
            let dx = cos(ang), dy = sin(ang)
            for s in 0..<8 {
                x += dx + (h(b, s, r + c) - 0.5) * 0.9
                y += dy + (h(s, b, r - c) - 0.5) * 0.9
                let px = Int(x.rounded()), py = Int(y.rounded())
                if px < 0 || py < 0 || px >= Self.T || py >= Self.T { break }
                pts.append((px, py))
            }
        }
        crackCache[key] = pts
        return pts
    }

    /// Group rapid breaks on the side wall so overlapping payouts never hide the crew.
    private func showRewards() {
        let elapsed = clock - lastFloat
        guard pending.layers > 0, elapsed >= 0.95 else { return }
        let rapid = pending.layers > 1 || elapsed < 1.2
        let x = rapid ? 31.0 : Double(Self.W / 2)
        let y = rapid ? camY + 79 : Double(engine.state.depth * Self.T - Self.T - 16)
        floatText("+" + NumberFormat.short(pending.pixels), color: RGBA(0xFFF3D6), at: x, y)
        if let best = pending.best {
            floatText("+" + NumberFormat.short(pending.gems) + " $", color: Pal.gem(best).main, at: x, y - 14, gem: best)
            dwarfSay()
        }
        pending = Rewards()
        lastFloat = clock
    }

    private func floatText(_ text: String, color: RGBA, at x: Double, _ y: Double, gem: GemType? = nil) {
        let img = PixelFont.render(text, color: color, gem: gem)
        let tex = SKTexture(cgImage: img.cgImage())
        tex.filteringMode = .nearest
        let n = SKSpriteNode(texture: tex, size: CGSize(width: CGFloat(img.width) * Self.pixelScale, height: CGFloat(img.height) * Self.pixelScale))
        n.position = scenePoint(x, y - camY)
        overlay.addChild(n)
        n.run(.sequence([.group([.moveBy(x: 0, y: 30, duration: 1.2), .sequence([.wait(forDuration: 0.7), .fadeOut(withDuration: 0.5)])]),
                         .removeFromParent()]))
    }

    /// Called when gems leave the scene towards the counter above it.
    var onGemsLanded: (() -> Void)?

    /// A gem flies from its block to the counter: the "Gems" column starts a little after a third of the width.
    private func fly(_ find: GemFind, from depth: Int) {
        guard overlay.children.filter({ $0.name == "gem" }).count < 6 else { return }
        let img = Sprites.gemIcon(find.type)
        let tex = SKTexture(cgImage: img.cgImage())
        tex.filteringMode = .nearest
        let n = SKSpriteNode(texture: tex, size: CGSize(width: Double(img.width) * 1.6, height: Double(img.height) * 1.6))
        n.name = "gem"
        let from = scenePoint(Double(Self.OX + (Self.shaft[0] + find.column) * Self.T + 6), Double(depth * Self.T + 6) - camY)
        let to = CGPoint(x: 126, y: Self.sceneSize.height + 6)
        n.position = from
        overlay.addChild(n)
        let path = CGMutablePath()
        path.move(to: from)
        path.addQuadCurve(to: to, control: CGPoint(x: from.x - 70 + CGFloat(find.column) * 24, y: from.y + 20))
        let fly = SKAction.follow(path, asOffset: false, orientToPath: false, duration: 0.75)
        fly.timingMode = .easeIn
        n.run(.sequence([.wait(forDuration: Double(find.column) * 0.07), fly, .run { [weak self] in MainActor.assumeIsolated { self?.onGemsLanded?() } }, .removeFromParent()]))
    }

    /// Name of the biome the crew has just reached.
    private func announce(_ b: Biome) {
        overlay.childNode(withName: "biome")?.removeFromParent()
        let img = PixelFont.render(b.name, color: Tiles.style(for: b).ore)
        let tex = SKTexture(cgImage: img.cgImage())
        tex.filteringMode = .nearest
        let n = SKSpriteNode(texture: tex, size: CGSize(width: CGFloat(img.width) * Self.pixelScale, height: CGFloat(img.height) * Self.pixelScale))
        n.name = "biome"
        n.position = scenePoint(Double(Self.W) / 2, 30)
        n.alpha = 0
        overlay.addChild(n)
        n.run(.sequence([.fadeIn(withDuration: 0.3), .wait(forDuration: 2.6), .fadeOut(withDuration: 0.6), .removeFromParent()]))
    }

    private func dwarfSay() {
        guard clock - lastSay > 2.5 else { return }
        let crew = engine.crew
        guard let d = crew.randomElement(), let line = d.lines.randomElement() else { return }
        say(d, line)
    }

    private func say(_ d: Dwarf, _ line: String) {
        guard let spot = dwarfSpots[d.id] else { return }
        lastSay = clock
        let label = SKLabelNode(text: line)
        label.fontName = NSFont.boldSystemFont(ofSize: 10).fontName
        label.fontSize = 10
        label.fontColor = NSColor(srgbRed: 0.16, green: 0.1, blue: 0.08, alpha: 1)
        label.verticalAlignmentMode = .center
        let w = label.frame.width + 12
        let bubble = SKShapeNode(rect: CGRect(x: -w / 2, y: -8, width: w, height: 16), cornerRadius: 5)
        bubble.fillColor = NSColor(srgbRed: 1, green: 0.97, blue: 0.9, alpha: 0.95)
        bubble.strokeColor = NSColor(srgbRed: 0.1, green: 0.08, blue: 0.12, alpha: 1)
        bubble.lineWidth = 1.5
        let tail = SKShapeNode(rect: CGRect(x: -2, y: -12, width: 4, height: 5))
        tail.fillColor = bubble.fillColor
        tail.strokeColor = .clear
        let node = SKNode()
        node.addChild(bubble)
        node.addChild(tail)
        node.addChild(label)
        var p = scenePoint(spot.x, spot.y - camY - 8)
        p.x = min(max(p.x, w / 2 + 4), Self.sceneSize.width - w / 2 - 4)
        // Leave room above the top ledge for the bubble and its upward drift.
        p.y = min(p.y, Self.sceneSize.height - 18)
        node.position = p
        node.alpha = 0
        overlay.addChild(node)
        node.run(.sequence([.fadeIn(withDuration: 0.15), .moveBy(x: 0, y: 8, duration: 2.0), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    // MARK: Update

    /// Frames drawn so far: `AppModel` checks that they go on while the popover is open.
    private(set) var framesDrawn = 0

    override func update(_ currentTime: TimeInterval) {
        framesDrawn &+= 1
        let dt = lastTime == 0 ? 1.0 / 60 : min(0.05, currentTime - lastTime)
        lastTime = currentTime
        clock += dt
        // A guardian falls in slow motion, then the time catches up.
        slow = max(0, slow - dt)
        let camera = camY
        step(slow > 0 ? dt * 0.3 : dt)
        ambience.step(dt, look: biome(engine.state.depth).look, tide: engine.mine == .sunken && engine.isHighTide, tunnel: engine.tunnel, scroll: camY - camera, visit: engine.visit, calm: calm)
        lights.removeAll(keepingCapacity: true)
        drawMid()
        showRewards()
        if useFg { drawForeground() }
        // Lights are soft and slow: at 60 frames a second every other one is enough. A flash can't wait.
        let lit = framesDrawn & 1 == 0 || quality != .high || flash > 0
        if lit { computeLights() }
        upload(lights: lit)
        updateDust(dt)
        updatePip(dt)
        updateOverlay()
        // The canvases are drawn at whole art pixels: the rest of the scroll moves the world.
        if calm { shake = 0; flash = min(flash, 0.25) }
        let sx = (Double.random(in: -0.5...0.5) * shake * 2).rounded() * 2
        let sy = (Double.random(in: -0.5...0.5) * shake * 2).rounded() * 2
        world.position = CGPoint(x: sx, y: sy + scrollRest)
    }

    private func step(_ dt: Double) {
        let T = Self.T, d = engine.state.depth
        // Keep the five, four, eight and three hits of the 6.4-second reference
        // cycle. Extra crew speed shortens it modestly without skipping the wind-up.
        let rate = MinerArt.pace(swings: engine.swingsPerSecond.doubleValue)
        let lead = MinerArt.stations[0]
        let previous = crewSequence * Double(lead.loops) + lead.offset
        if !engine.isPaused { crewSequence += dt * rate / MinerArt.sequenceDuration }
        let current = crewSequence * Double(lead.loops) + lead.offset
        if floor(previous - 25.0 / 32) < floor(current - 25.0 / 32), minerY >= Double(d * T - 12) {
            let pal = Tiles.style(for: biome(d)).palette
            let x = Double(lead.impactX), y = Double(d * T)
            burst(x, y, 4, [pal[2], pal[3], pal[4], RGBA(0xFFF3C4)])
            spark = (x, y, 1)
            hitFlash = 1
        }
        crewSequence.formTruncatingRemainder(dividingBy: 1)
        if engine.level(.drill) > 0, Double.random(in: 0...1) < dt * 8 {
            burst(Double(Self.OX + 7 * T + 6), Double(d * T), 1, [RGBA(0xFFD36B), RGBA(0xFFFFFF)])
        }

        // The dwarf drops to the new layer; the camera follows.
        let target = Double(d * T - 12)
        if target - minerY > Double(T * 8) { minerY = target - Double(T * 3) }
        if minerY < target {
            minerVY += 420 * dt
            minerY += minerVY * dt
            if minerY >= target {
                minerY = target
                minerVY = 0
                burst(Double(Self.OX + 7 * T + 6), Double(d * T), 5, [RGBA(0x8A8090), RGBA(0x5A5060)])
            }
        } else {
            minerY = target
            minerVY = 0
        }
        let camTarget = cameraTarget, before = camY
        // Keep the working face on screen even when multiple layers break in one tick.
        camY = max(camY, camTarget - Double(T * 3))
        camY += (camTarget - camY) * min(1, dt * 5)
        for i in dust.indices { dust[i].y -= camY - before }

        let f = dt * 60
        var i = chunks.count - 1
        while i >= 0 {
            chunks[i].vy += 0.13 * f
            chunks[i].x += chunks[i].vx * f
            chunks[i].y += chunks[i].vy * f
            chunks[i].life -= f
            if chunks[i].life < 20 && chunks[i].s > 2 { chunks[i].s = chunks[i].life < 10 ? 2 : 3 }
            if chunks[i].life <= 0 { chunks.remove(at: i) }
            i -= 1
        }
        i = particles.count - 1
        while i >= 0 {
            particles[i].vy += 0.12 * particles[i].g * f
            particles[i].x += particles[i].vx * f
            particles[i].y += particles[i].vy * f
            particles[i].life -= f
            if particles[i].life <= 0 { particles.remove(at: i) }
            i -= 1
        }
        for k in puffs.indices { puffs[k].age += dt }
        puffs.removeAll { $0.age >= $0.life }
        shake = max(0, shake - dt * 8)
        flash = max(0, flash - dt * 1.8)
        if let r = ring { ring = r.t + dt * 1.4 < 1 ? (r.y, r.t + dt * 1.4, r.col) : nil }
        hitFlash = max(0, hitFlash - dt * 8)
        if let s = spark { spark = s.t - dt * 6 > 0 ? (s.x, s.y, s.t - dt * 6) : nil }
    }

    // MARK: Drawing: animated details, damage and crew

    private func drawMid() {
        let T = Self.T, OX = Self.OX
        let t = clock
        mid.clear()
        let cy = Int(camY.rounded())
        let D = engine.state.depth
        layers.updateTerrain(engine: engine, cy: cy, impact: hitFlash > 0.55)
        layers.updateBackdrop(camera: camY, shift: scrollRest)
        layers.glints(depth: D, cy: cy) { look, index, x, y in
            let style = look % 5
            MineArt.glint(&mid, look: look, index: index, x, y, clock: t)
            // Treasures in the walls breathe light: lanterns, crystals, lava, gold.
            guard style > 0 else { return }
            let slowBreath = 0.5 + 0.5 * sin(t * 1.1 + Double(index) * 2.1)
            let color = RGBA([0, 0xFFB550, index % 2 == 0 ? 0x2FD6E8 : 0xB46CFF, 0xFF7A20, 0xFFDA62][style])
            lights.append(Light(x: Double(x), y: Double(y), r: [0, 30, 26, 30, 24][style],
                                col: look < 5 ? color : Grade.of(look).apply(color), i: 0.35 + 0.35 * slowBreath))
        }
        let lamp = { (x: Double, y: Double, r: Double, col: RGBA, i: Double) in self.lights.append(Light(x: x, y: y, r: r, col: col, i: i)) }
        if engine.tunnel == .cellar { ambience.mushrooms(&mid, amount: 1, clock: t, light: lamp) }
        ambience.visitor(&mid, clock: t, light: lamp)
        if let g = ring {
            let r = 8 + g.t * 110
            lights.append(Light(x: Double(Self.W / 2), y: g.y - Double(cy), r: 60 + g.t * 90, col: g.col, i: (1 - g.t) * 1.2))
            for k in 0..<140 {
                let a = Double(k) * .pi / 70
                mid.plot(Int(Double(Self.W / 2) + cos(a) * r), Int(g.y - Double(cy) + sin(a) * r * 0.6), g.col.alpha((1 - g.t) * 0.8))
            }
        }
        // The crew hangs torches on the walls as it goes down; they stay there and scroll away.
        for torch in MineArt.torches(from: max(MineArt.surfaceRow + 1, MineLayers.floorDiv(cy, T) - 1), to: D - 2) {
            let y = torch.row * T + 9 - cy
            MineArt.torch(&mid, torch.x, y, clock: t)
            lights.append(Light(x: Double(torch.x), y: Double(y - 7), r: 40, col: RGBA(0xFF9A40), i: 0.75 + 0.1 * sin(t * 9 + Double(torch.row))))
        }

        if let g = layers.updateGuardian(depth: D, cy: cy, hit: hitFlash, clock: t, phase: engine.ancientPhase), g.awake {
            let look = GuardianArt.look(g.kind)
            lights.append(Light(x: Double(Self.W / 2), y: Double(g.y + 17), r: 30, col: RGBA(0xFFD89A), i: 0.4))
            for e in look.eyes {
                lights.append(Light(x: Double(OX + Self.shaft[0] * T + e.x / 2), y: Double(g.y + e.y / 2), r: 13, col: GuardianArt.glow(g.kind, in: engine.mine),
                                    i: 0.55 + 0.15 * sin(t * 2.2) + hitFlash * 0.4))
            }
        }
        let covered = MineLayers.guardianRows(depth: D)
        for r in D...(D + 4) where !covered.contains(r) {
            let y = r * T - cy
            for c in Self.shaft {
                guard let g = engine.gem(atDepth: r, column: c - Self.shaft[0]) else { continue }
                let x = OX + c * T + 6
                if sin(t * 3 + h(r, c, 8) * 40) > 0.92 {
                    mid.sparkle(x + 2, y + 3, RGBA(0xFFFFFF), 1)
                }
                lights.append(Light(x: Double(x), y: Double(y + 6), r: 12, col: Pal.gem(g).main,
                                    i: 0.7 + 0.25 * sin(t * 4 + Double(r))))
            }
        }

        // Cracks on the target layer
        let dmg = engine.layerProgress
        let styleD = Tiles.style(for: biome(D))
        let hot = styleD.glow ?? RGBA(0xFFCF8A)
        let fighting = engine.guardian != nil
        // A guardian cracks all over, three layers tall.
        for c in Self.shaft { for row in D...(fighting ? D + 2 : D) {
            let x = OX + c * T, y = row * T - cy + (hitFlash > 0.55 ? 1 : 0)
            let pts = crackPoints(row, c)
            let n = Int(pow(dmg, fighting ? 1.3 : 0.8) * Double(pts.count))
            if hitFlash > 0, !fighting { mid.fill(x, y, T, T, RGBA(r: 255, g: 245, b: 220, a: UInt8(hitFlash * 0.22 * 255))) }
            for (px, py) in pts.prefix(n) where px + 1 < T && py + 1 < T { mid.plot(x + px + 1, y + py + 1, styleD.palette[4]) }
            for (px, py) in pts.prefix(n) { mid.plot(x + px, y + py, RGBA(0x07050B)) }
            if dmg > 0.7 {
                let a = (dmg - 0.7) / 0.3 * (0.55 + 0.45 * sin(t * 14 + Double(c)))
                for k in stride(from: 0, to: n, by: 3) { mid.plot(x + pts[k].0, y + pts[k].1, hot.alpha(a)) }
                if c == 7, row == D { lights.append(Light(x: Double(x + 6), y: Double(y + 6), r: 10 + 8 * dmg, col: hot, i: a * 0.6)) }
            }
            if dmg > 0.85, Double.random(in: 0...1) < 0.08 {
                burst(Double(x) + 2 + .random(in: 0...8), Double(y + cy + 2), 1, [styleD.palette[3], styleD.palette[2]], 0.3)
            }
        } }

        drawWeakSpot(clock: t)

        let crew = engine.crew
        let leadY = Int(minerY.rounded()) - cy + T
        layers.updateCrew(crew, tier: PickaxeTier.at(level: engine.level(.pickaxe)), look: engine.state.late.look,
                          sequence: crewSequence, leadY: leadY)
        dwarfSpots.removeAll(keepingCapacity: true)
        for dwarf in crew where MinerArt.stations.indices.contains(dwarf.id) {
            let station = MinerArt.stations[dwarf.id]
            let y = leadY - station.rowsUp * T
            let x = station.x
            dwarfSpots[dwarf.id] = CGPoint(x: x, y: y + cy - T)
            mid.fill(x - 3, y, 7, 1, RGBA(0x1B1120, alpha: 180))
            let radius = dwarf.id == 0 ? 32 + min(engine.level(.lantern), 20) * 3 : 18
            lights.append(Light(x: Double(x), y: Double(y - 8), r: Double(radius), col: RGBA(0xFFD89A), i: 0.6))
            if dwarf.id == 0 && flash > 0 {
                lights.append(Light(x: Double(x), y: Double(y), r: 140, col: RGBA(0xFFF0C0), i: flash))
            }
        }
        if let s = spark { lights.append(Light(x: s.x, y: s.y - Double(cy), r: 14, col: RGBA(0xFFF3C4), i: s.t)) }

        for p in chunks {
            let a = min(1, p.life / 18)
            mid.blit(p.img, Int(p.x.rounded()), Int((p.y - Double(cy)).rounded()), alpha: a, sx: p.sx, sy: p.sy, sw: p.s, sh: p.s)
        }
        drawPuffs(cy: cy)
        ambience.draw(&mid, clock: t, light: lamp)
        for p in particles {
            mid.plot(Int(p.x.rounded()), Int((p.y - Double(cy)).rounded()), p.col.alpha(min(1, p.life / 15)))
        }
    }

    /// Where the weak spot is, in scene art pixels: on the working layer, or on the face of a guardian.
    private var weakSpotCenter: (x: Int, y: Int)? {
        guard let spot = engine.weakSpot else { return nil }
        let left = Self.OX + Self.shaft[0] * Self.T, top = engine.state.depth * Self.T
        guard let g = engine.guardian else { return (left + spot.column * Self.T + 6, top + 6) }
        // An eye, or the middle of the forehead.
        let eyes = GuardianArt.look(g).eyes
        return spot.column == 1 ? (left + 18, top + 8) : (left + eyes[spot.column / 2].x / 2, top + eyes[0].y / 2)
    }

    /// A star of light in the rock, inside a ring that burns down with the time left.
    private func drawWeakSpot(clock t: Double) {
        guard let spot = engine.weakSpot, let at = weakSpotCenter else { return }
        let x = at.x, y = at.y - Int(camY.rounded()), beat = calm ? 0.8 : 0.65 + 0.35 * sin(t * 7)
        let gold = RGBA(0xFFD36B), left = min(1, max(0, spot.remaining / WeakSpot.stay))
        for k in 0..<Int(32 * left) {
            let a = Double(k) * .pi / 16 - .pi / 2
            mid.plot(x + Int((cos(a) * 7).rounded()), y + Int((sin(a) * 7).rounded()), k == 0 ? RGBA(0xFFFFFF) : gold)
        }
        mid.fill(x - 2, y - 2, 5, 5, gold.alpha(0.35 * beat))
        mid.sparkle(x, y, gold, 3)
        mid.sparkle(x, y, RGBA(0xFFFFFF), beat > 0.7 ? 2 : 1)
        lights.append(Light(x: Double(x), y: Double(y), r: 26, col: gold, i: 0.55 + 0.4 * beat))
    }

    // MARK: Drawing: foreground

    /// Dark rocks out of focus at the edges, closer than the shaft and faster. A quarter of the pixels, enlarged
    /// smoothly: it looks blurred and needs no filter. Redrawn only when it moves on by a row.
    private func drawForeground() {
        let W = Self.fgW, H = Self.fgH
        let fy = camY * 1.35 / 2, whole = Int(fy.rounded(.down)), seg = 32
        fgSprite.position.y = Self.sceneSize.height - fgSprite.size.height + CGFloat(fy - Double(whole)) * Self.pixelScale * 2
        guard whole != fgRow else { return }
        fgRow = whole
        fg.clear()
        let k0 = MineLayers.floorDiv(whole, seg) - 1
        for k in k0...(k0 + 3) {
            let baseY = k * seg - whole, left = (k & 1) == 0
            let len = 13 + h(k, 3, 9) * 15, wid = 7 + h(k, 4, 9) * 8
            for yy in 0..<Int(len) {
                let y = baseY + yy
                if y < 0 || y >= H { continue }
                let w = max(0, Int((wid * sin(.pi * min(1, Double(yy) / len * 1.05 + 0.03)) * (0.82 + 0.18 * h(k, yy, 5))).rounded()))
                fg.fill(left ? 0 : W - w, y, w, 1, RGBA(0x0A0710))
                fg.plot(left ? w : W - w - 1, y, RGBA(0x0A0710).alpha(0.45))
            }
        }
        let f = fg
        fgTex.modifyPixelData { ptr, len in if let ptr { f.writeTexture(into: ptr, length: len) } }
    }

    // MARK: Lights

    private func computeLights() {
        let LW = Self.LW, LH = Self.LH
        for i in 0..<(LW * LH) { lightProd[i] = 1 }
        for i in 0..<(LW * LH * 3) { glowAcc[i] = 0 }
        for L in lights where L.i > 0.01 {
            let li = Float(min(1, L.i)), gi = Float(min(1.2, L.i))
            // In texels: 1 texel = 2 art pixels.
            let cx = L.x / 2, cy = L.y / 2, R = L.r / 2, Rg = R * 0.8
            let x0 = max(0, Int(cx - R)), x1 = min(LW - 1, Int(cx + R) + 1)
            let y0 = max(0, Int(cy - R)), y1 = min(LH - 1, Int(cy + R) + 1)
            if x0 > x1 || y0 > y1 { continue }
            let cr = Float(L.col.r) / 255, cg = Float(L.col.g) / 255, cb = Float(L.col.b) / 255
            for ty in y0...y1 {
                let dy = Double(ty) + 0.5 - cy
                for tx in x0...x1 {
                    let dx = Double(tx) + 0.5 - cx
                    let dist = (dx * dx + dy * dy).squareRoot()
                    if dist >= R { continue }
                    let d = dist / R
                    let f = Float(d < 0.4 ? 1 - 0.25 * d / 0.4 : 0.75 * (1 - (d - 0.4) / 0.6))
                    let idx = ty * LW + tx
                    lightProd[idx] *= 1 - f * li
                    if dist < Rg {
                        let g = Float(1 - dist / Rg) * 0.2 * gi
                        glowAcc[idx * 3] += cr * g
                        glowAcc[idx * 3 + 1] += cg * g
                        glowAcc[idx * 3 + 2] += cb * g
                    }
                }
            }
        }
        for i in 0..<(LW * LH) {
            let p = lightProd[i]
            lightBytes[i * 4] = UInt8(max(0, min(255, (1 - 0.07 * p) * 255)))
            lightBytes[i * 4 + 1] = UInt8(max(0, min(255, (1 - 0.08 * p) * 255)))
            lightBytes[i * 4 + 2] = UInt8(max(0, min(255, (1 - 0.06 * p) * 255)))
            lightBytes[i * 4 + 3] = 255
            glowBytes[i * 4] = UInt8(min(255, glowAcc[i * 3] * 255))
            glowBytes[i * 4 + 1] = UInt8(min(255, glowAcc[i * 3 + 1] * 255))
            glowBytes[i * 4 + 2] = UInt8(min(255, glowAcc[i * 3 + 2] * 255))
            glowBytes[i * 4 + 3] = 255
        }
    }

    private func upload(lights: Bool) {
        let m = mid
        midTex.modifyPixelData { ptr, len in if let ptr { m.writeTexture(into: ptr, length: len) } }
        guard lights else { return }
        let lb = lightBytes, gb = glowBytes, LW = Self.LW, LH = Self.LH
        lightTex.modifyPixelData { ptr, len in if let ptr { Self.copyFlipped(lb, LW, LH, ptr, len) } }
        glowTex.modifyPixelData { ptr, len in if let ptr { Self.copyFlipped(gb, LW, LH, ptr, len) } }
    }

    nonisolated private static func copyFlipped(_ src: [UInt8], _ w: Int, _ h: Int, _ ptr: UnsafeMutableRawPointer, _ len: Int) {
        let out = ptr.bindMemory(to: UInt8.self, capacity: len)
        let row = w * 4
        src.withUnsafeBufferPointer { s in
            for y in 0..<h {
                let dst = y * row, from = (h - 1 - y) * row
                guard dst + row <= len else { return }
                for i in 0..<row { out[dst + i] = s[from + i] }
            }
        }
    }

    private var shownTint = RGBA.clear

    /// Tops of the helmets, where Pip likes to sit (scene points from the top left).
    private func updatePip(_ dt: Double) {
        let scale = Self.pixelScale
        let helmets = dwarfSpots.mapValues { CGPoint(x: $0.x * scale, y: ($0.y + Double(Self.T) - camY.rounded()) * scale - 36) }
        let hour = Ambience.hour
        let tint = Ambience.tint(hour)
        if tint != shownTint {
            shownTint = tint
            daylight.color = tint.nsColor
        }
        layers.updateCamp(engine: engine, night: Ambience.night(hour), clock: clock)
        pip.calm = calm
        pip.update(dt, plumage: engine.state.plumage, helmets: helmets,
                   drowsy: engine.isOnShift || engine.isPaused || hour >= 23 || hour < 6, clock: clock)
    }

    private func updateDust(_ dt: Double) {
        guard useDust else { return }
        let W = Double(Self.W), H = Double(Self.H)
        for i in dust.indices {
            var d = dust[i]
            d.x += (d.vx + sin(d.ph + clock / 1.5)) * dt
            d.y += d.vy * dt
            if d.y < -2 { d.y += H + 4; d.x = .random(in: 0..<W) }
            if d.x < 0 { d.x += W }
            if d.x > W { d.x -= W }
            dust[i] = d
            var b = 0.0
            for L in lights {
                let dd = ((d.x - L.x) * (d.x - L.x) + (d.y - L.y) * (d.y - L.y)).squareRoot()
                if dd < L.r { b += (1 - dd / L.r) * L.i }
            }
            let n = dustNodes[i]
            n.position = scenePoint(d.x, d.y)
            n.alpha = b < 0.05 ? 0 : min(0.9, b * 0.8) * (0.6 + 0.4 * sin(clock * 2 + d.ph))
        }
    }

    /// The depth: a thin dashed line across the scene with small figures at its right end.
    /// It stays still on the screen, exactly where the dig has got to within the layer, while the rock scrolls behind it.
    private func updateOverlay() {
        let depth = engine.state.depth
        guard depth != shownDepth else { return }
        shownDepth = depth
        let img = Self.depthLineImage(depth)
        let tex = SKTexture(cgImage: img.cgImage())
        tex.filteringMode = .nearest
        depthLine.texture = tex
        // One image pixel is one point: half the size of the rest of the pixel art.
        depthLine.size = CGSize(width: img.width, height: img.height)
        depthLine.position = scenePoint(0, Double(MineArt.floor + Self.T))
        depthLine.position.y += CGFloat(Self.depthLineRow)
    }

    /// Row of the dashes in the image: halfway up the figures.
    private static let depthLineRow = 4

    private static func depthLineImage(_ depth: Int) -> PixelImage {
        let color = RGBA(0xFFF3D6), margin = 6, gap = 5
        let label = PixelFont.render("\(depth) m", color: color)
        var img = PixelImage(width: Int(sceneSize.width), height: label.height)
        let left = img.width - margin - label.width
        for y in 0..<label.height {
            for x in 0..<label.width { img[left + x, y] = label[x, y] }
        }
        for x in 0..<(left - gap) where x % 6 < 3 {
            img[x, depthLineRow] = RGBA(r: color.r, g: color.g, b: color.b, a: 130)
        }
        return img
    }
}
