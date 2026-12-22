import AppKit
import SpriteKit
import MacMinerCore

/// La miniera HD-2D: pixel art a bassa risoluzione (184×122) disegnata in software su tre piani
/// (sfondo, scena, primo piano), più luci morbide, bagliori, sfocature e polvere sopra.
@MainActor
final class MineScene: SKScene {
    // Griglia della scena, in pixel dell'arte.
    static let T = 12, W = 184, H = 122
    static let OX = Int((Double(W) / 2 - Double(7 * T + 6)).rounded())
    static let shaft = [6, 7, 8]
    static let halfWidths = [0, 1, 1, 2, 3, 5]
    static let pixelScale: CGFloat = 2
    static let sceneSize = CGSize(width: CGFloat(W) * pixelScale, height: CGFloat(H) * pixelScale)
    /// Risoluzione delle mappe di luce (metà dell'arte: vengono sfumate dal filtro lineare).
    static let LW = W / 2, LH = H / 2 + 1

    let engine: GameEngine
    var quality: GraphicsQuality = .high { didSet { applyQuality() } }

    // Piani in software
    private var bg = PixelCanvas(width: W, height: H)
    private var mid = PixelCanvas(width: W, height: H)
    private var fg = PixelCanvas(width: W, height: H)
    private var lightBytes = [UInt8](repeating: 255, count: LW * LH * 4)
    private var glowBytes = [UInt8](repeating: 0, count: LW * LH * 4)
    private var lightProd = [Float](repeating: 1, count: LW * LH)
    private var glowAcc = [Float](repeating: 0, count: LW * LH * 3)

    private let bgTex = SKMutableTexture(size: CGSize(width: W, height: H))
    private let midTex = SKMutableTexture(size: CGSize(width: W, height: H))
    private let fgTex = SKMutableTexture(size: CGSize(width: W, height: H))
    private let lightTex = SKMutableTexture(size: CGSize(width: LW, height: LH))
    private let glowTex = SKMutableTexture(size: CGSize(width: LW, height: LH))

    // Nodi
    private let tilt = SKEffectNode()
    private let world = SKNode()
    private let bgBlur = SKEffectNode()
    private let fgBlur = SKEffectNode()
    private var lightSprite: SKSpriteNode!
    private var glowSprite: SKSpriteNode!
    private var fgSprite: SKSpriteNode!
    private var gradeSprite: SKSpriteNode!
    private var vignetteSprite: SKSpriteNode!
    private let overlay = SKNode()
    private let depthTag = SKSpriteNode()
    private let biomeTag = SKSpriteNode()
    private var dustNodes: [SKSpriteNode] = []

    // Stato visivo
    private struct Particle { var x, y, vx, vy, life: Double; var col: RGBA; var g: Double }
    private struct Chunk { var img: PixelImage; var sx, sy: Int; var x, y, vx, vy, life: Double; var s: Int }
    private struct Light { var x, y, r: Double; var col: RGBA; var i: Double }
    private struct Dust { var x, y, vx, vy, s, ph: Double }

    private var camY: Double = 0
    private var minerY: Double = 0
    private var minerVY: Double = 0
    private var swing: Double = 0
    private var particles: [Particle] = []
    private var chunks: [Chunk] = []
    private var lights: [Light] = []
    private var dust: [Dust] = []
    private var spark: (x: Double, y: Double, t: Double)?
    private var shake: Double = 0
    private var flash: Double = 0
    private var hitFlash: Double = 0
    private var lastTime: TimeInterval = 0
    private var clock: Double = 0
    private var crackCache: [Int: [(Int, Int)]] = [:]
    private var lastSay: Double = -10
    private var lastFloat: Double = -10
    private var dwarfSpots: [Int: CGPoint] = [:]
    private var engineListener: UUID?
    private var shownDepthTag = ""
    private var shownBiomeTag = ""
    private var useTilt = true, useBlur = true, useDust = true, useFg = true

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
    required init?(coder: NSCoder) { fatalError("init(coder:) non supportato") }

    // MARK: Costruzione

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

        bgBlur.addChild(sprite(bgTex))
        bgBlur.filter = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: 1.6])
        bgBlur.shouldEnableEffects = true
        bgBlur.zPosition = 0
        world.addChild(bgBlur)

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

        fgSprite = sprite(fgTex)
        fgBlur.addChild(fgSprite)
        fgBlur.filter = CIFilter(name: "CIGaussianBlur", parameters: [kCIInputRadiusKey: 2.4])
        fgBlur.zPosition = 5
        world.addChild(fgBlur)

        gradeSprite = SKSpriteNode(texture: EffectTextures.grade, size: Self.sceneSize)
        gradeSprite.anchorPoint = .zero
        gradeSprite.blendMode = .multiplyX2
        gradeSprite.zPosition = 6
        addChild(gradeSprite)

        vignetteSprite = SKSpriteNode(texture: EffectTextures.vignette(size: Self.sceneSize), size: Self.sceneSize)
        vignetteSprite.anchorPoint = .zero
        vignetteSprite.zPosition = 7
        addChild(vignetteSprite)

        overlay.zPosition = 10
        addChild(overlay)
        depthTag.anchorPoint = CGPoint(x: 1, y: 0.5)
        biomeTag.anchorPoint = CGPoint(x: 0, y: 0)
        overlay.addChild(depthTag)
        overlay.addChild(biomeTag)
    }

    private func applyQuality() {
        switch quality {
        case .high: (useTilt, useBlur, useDust, useFg) = (true, true, true, true)
        case .balanced: (useTilt, useBlur, useDust, useFg) = (false, true, true, true)
        case .saver: (useTilt, useBlur, useDust, useFg) = (false, false, false, false)
        }
        if useTilt {
            let f = TiltShiftFilter()
            tilt.filter = f
            tilt.shouldEnableEffects = true
        } else {
            tilt.filter = nil
            tilt.shouldEnableEffects = false
        }
        bgBlur.shouldEnableEffects = useBlur
        fgBlur.shouldEnableEffects = useBlur
        fgBlur.isHidden = !useFg
        for n in dustNodes { n.isHidden = !useDust }
        view?.preferredFramesPerSecond = quality.framesPerSecond
    }

    override func didMove(to view: SKView) {
        view.preferredFramesPerSecond = quality.framesPerSecond
        if engineListener == nil {
            engineListener = engine.addListener { [weak self] e in self?.handle(e) }
        }
    }

    override func willMove(from view: SKView) {
        if let engineListener { engine.removeListener(engineListener) }
        engineListener = nil
    }

    /// Riallinea camera e nano allo strato corrente (dopo import, offline, riapertura).
    func snapCamera() {
        let d = engine.state.depth
        camY = Double((d - 6) * Self.T + 2)
        minerY = Double(d * Self.T - 12)
        minerVY = 0
        particles.removeAll()
        chunks.removeAll()
        lastTime = 0
    }

    // MARK: Coordinate

    /// Da pixel dell'arte (y in basso) a punti della scena (y in alto).
    private func scenePoint(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: x * Self.pixelScale, y: Self.sceneSize.height - y * Self.pixelScale)
    }

    private func h(_ a: Int, _ b: Int, _ s: Int) -> Double { Tiles.h(a, b, s) }

    private func isOpen(_ r: Int, _ c: Int) -> Bool {
        let d = engine.state.depth
        if r < 0 { return true }
        if r >= d { return false }
        let k = d - r
        let hw = k < Self.halfWidths.count ? Self.halfWidths[k] : 9
        return abs(c - 7) <= hw
    }

    private func biome(_ r: Int) -> Biome { Biome.at(depth: max(0, r)) }

    // MARK: Eventi del motore

    private func handle(_ e: GameEvent) {
        let T = Self.T, cx = Double(Self.OX + 7 * T + 6)
        switch e {
        case let .layerBroken(depth, finds, pixels):
            let pal = Tiles.style(for: biome(depth)).palette
            if chunks.count < 90 {
                for c in Self.shaft { shatter(depth, c) }
            }
            burst(cx, Double(depth * T + 6), particles.count > 200 ? 6 : 22, Array(pal[1...]), 1.4)
            burst(cx, Double(depth * T + 4), 10, [RGBA(r: 200, g: 190, b: 210, a: 150), RGBA(r: 160, g: 150, b: 170, a: 120)], 0.5)
            shake = max(shake, 1.6)
            if clock - lastFloat > 0.3 {
                lastFloat = clock
                floatText("+" + NumberFormat.short(pixels), color: RGBA(0xFFF3D6), at: cx, Double(depth * T - 16))
            }
            if !finds.isEmpty {
                var total = Big.zero
                for f in finds {
                    total += f.value
                    let (m, d) = Pal.gem(f.type)
                    burst(Double(Self.OX + (6 + f.column) * T + 6), Double(depth * T + 6), 14, [m, RGBA(0xFFFFFF), d], 1.2)
                }
                let best = finds.max { $0.type.rawValue < $1.type.rawValue }!.type
                floatText("+" + NumberFormat.short(total) + " $", color: Pal.gem(best).main, at: cx, Double(depth * T - 30), gem: best)
                dwarfSay()
            }
        case let .bulkLayers(count, _, _):
            burst(cx, Double(engine.state.depth * T), 40, [RGBA(0xFFD36B), RGBA(0xFFFFFF), RGBA(0xB9C2CF)], 2)
            floatText("+\(count) strati", color: RGBA(0xFFD36B), at: cx, Double(engine.state.depth * T - 22))
        case .explosion:
            flash = 1
            shake = 5
            burst(cx, Double(engine.state.depth * T + 6), 40, [RGBA(0xFFB347), RGBA(0xFF6A20), RGBA(0xFFF3C4), RGBA(0x4A2F22)], 2)
            floatText("BOOM!", color: RGBA(0xFF9A3A), at: cx, Double(engine.state.depth * T - 20))
        case let .dwarfJoined(d):
            say(d, "Eccomi! Si scava!")
        default:
            break
        }
    }

    // MARK: Clic

    override func mouseDown(with event: NSEvent) {
        engine.manualHit()
        let p = event.location(in: self)
        let T = Self.T
        let x = min(max(Double(p.x / Self.pixelScale), Double(Self.OX + 6 * T + 2)), Double(Self.OX + 9 * T - 2))
        let y = Double(engine.state.depth * T)
        let pal = Tiles.style(for: biome(engine.state.depth)).palette
        burst(x, y, 7, [pal[2], pal[3], pal[4], RGBA(0xFFF3C4)], 1)
        spark = (x, y, 1)
        hitFlash = 1
        shake = max(shake, 0.8)
    }

    // MARK: Effetti

    private func burst(_ x: Double, _ y: Double, _ n: Int, _ cols: [RGBA], _ sp: Double = 1) {
        guard !cols.isEmpty else { return }
        for _ in 0..<n where particles.count < 320 {
            let a = Double.random(in: 0..<(2 * .pi)), v = (0.4 + .random(in: 0...1.6)) * sp
            particles.append(Particle(x: x, y: y, vx: cos(a) * v, vy: sin(a) * v - 1.2 * sp,
                                      life: 30 + .random(in: 0...30), col: cols.randomElement()!, g: 1))
        }
    }

    /// Ogni blocco si spezza in 9 frammenti 4×4 che volano e ricadono.
    private func shatter(_ r: Int, _ c: Int) {
        let img = Tiles.tile(biome(r), variant: Int(h(r, c, 1) * 4))
        let T = Self.T
        for i in 0..<3 {
            for j in 0..<3 {
                chunks.append(Chunk(img: img, sx: i * 4, sy: j * 4, x: Double(Self.OX + c * T + i * 4), y: Double(r * T + j * 4),
                                    vx: Double(i - 1) * 0.7 + Double(c - 7) * 0.5 + .random(in: -0.4...0.4),
                                    vy: -1.4 - .random(in: 0...1.6) + Double(j - 1) * 0.3, life: 45 + .random(in: 0...25), s: 4))
            }
        }
    }

    /// Crepe: rami deterministici per ogni blocco, rivelati man mano che il danno sale.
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
        node.position = p
        node.alpha = 0
        overlay.addChild(node)
        node.run(.sequence([.fadeIn(withDuration: 0.15), .moveBy(x: 0, y: 8, duration: 2.0), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    // MARK: Aggiornamento

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime == 0 ? 1.0 / 60 : min(0.05, currentTime - lastTime)
        lastTime = currentTime
        clock += dt
        step(dt)
        lights.removeAll(keepingCapacity: true)
        drawBackground()
        drawMid()
        if useFg { drawForeground() }
        computeLights()
        upload()
        updateDust(dt)
        updateOverlay()
        let sx = (Double.random(in: -0.5...0.5) * shake * 2).rounded() * 2
        let sy = (Double.random(in: -0.5...0.5) * shake * 2).rounded() * 2
        world.position = CGPoint(x: sx, y: sy)
    }

    private func step(_ dt: Double) {
        let T = Self.T, d = engine.state.depth
        let rate = min(3, max(0.8, engine.swingsPerSecond.doubleValue))
        let prev = swing
        if !engine.isPaused { swing += dt * rate }
        if prev < 0.78 && swing >= 0.78 {
            let pal = Tiles.style(for: biome(d)).palette
            let x = Double(Self.OX + 7 * T + 6) + .random(in: -5...5), y = Double(d * T)
            burst(x, y, 4, [pal[2], pal[3], pal[4], RGBA(0xFFF3C4)])
            spark = (x, y, 1)
            hitFlash = 1
        }
        if swing >= 1 { swing -= 1 }
        if engine.level(.drill) > 0, Double.random(in: 0...1) < dt * 8 {
            burst(Double(Self.OX + 7 * T + 6), Double(d * T), 1, [RGBA(0xFFD36B), RGBA(0xFFFFFF)])
        }

        // Il nano cade fino al nuovo strato; la camera lo segue.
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
        let camTarget = Double((d - 6) * T + 2)
        if abs(camTarget - camY) > Double(Self.H * 2) { camY = camTarget - Double(T * 3) }
        camY += (camTarget - camY) * min(1, dt * 5)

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
        shake = max(0, shake - dt * 8)
        flash = max(0, flash - dt * 1.8)
        hitFlash = max(0, hitFlash - dt * 8)
        if let s = spark { spark = s.t - dt * 6 > 0 ? (s.x, s.y, s.t - dt * 6) : nil }
    }

    // MARK: Disegno: sfondo

    private func drawBackground() {
        let T = Self.T, W = Self.W, H = Self.H
        bg.clear(RGBA(0x0A0810))
        let by = camY * 0.55
        let r0 = Int((by / Double(T)).rounded(.down)) - 1
        let b = biome(Int((camY / Double(T)).rounded(.down)) + 5)
        for r in r0...(r0 + 12) {
            for c in -1...16 {
                bg.blit(Tiles.tile(b, variant: Int(h(r, c, 2) * 4)), c * T - 4, Int((Double(r * T) - by).rounded()))
            }
        }
        let posts = [Self.OX + 2 * T + 4, Self.OX + 12 * T + 2]
        for x in posts {
            bg.fill(x, 0, 4, H, RGBA(0x3E2612))
            bg.fill(x, 0, 1, H, RGBA(0x6B4423))
        }
        let b0 = Int((by / Double(6 * T)).rounded(.down)) - 1
        for k in b0...(b0 + 3) {
            let y = Int((Double(k * 6 * T) - by).rounded())
            if y < -8 || y > H + 8 { continue }
            bg.fill(posts[0], y, posts[1] - posts[0] + 4, 4, RGBA(0x3E2612))
            bg.fill(posts[0], y, posts[1] - posts[0] + 4, 1, RGBA(0x6B4423))
            let lx = W / 2 + ((k & 1) != 0 ? -34 : 34)
            bg.fill(lx, y + 4, 1, 5, RGBA(0x2A1A10))
            bg.fill(lx - 1, y + 9, 3, 3, RGBA(0xFFD27A))
            bg.plot(lx, y + 10, RGBA(0xFFF6C2))
            if useBlur { lights.append(Light(x: Double(lx), y: Double(y + 10), r: 26, col: RGBA(0xFFB060), i: 0.55)) }
        }
        // Lo sfondo è lontano: più scuro e meno saturo (come brightness .55 / saturate .9 nell'anteprima).
        let k = useBlur ? 0.55 : 0.45
        for i in bg.pixels.indices {
            let p = bg.pixels[i]
            let l = (Double(p.r) * 0.3 + Double(p.g) * 0.59 + Double(p.b) * 0.11)
            func ch(_ c: UInt8) -> UInt8 { UInt8(clamping: Int(((Double(c) * 0.9 + l * 0.1) * k).rounded())) }
            bg.pixels[i] = RGBA(r: ch(p.r), g: ch(p.g), b: ch(p.b), a: p.a)
        }
    }

    // MARK: Disegno: miniera, nani, crepe

    private func plotF(_ x: Double, _ y: Double, _ c: RGBA) { mid.plot(Int(x.rounded()), Int(y.rounded()), c) }

    private static func swingAngle(_ p: Double) -> Double {
        func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
        if p < 0.62 { let q = p / 0.62; return lerp(0.9, -2.3, 1 - pow(1 - q, 2)) }
        if p < 0.78 { let q = (p - 0.62) / 0.16; return lerp(-2.3, 1.05, q * q) }
        return lerp(1.05, 0.9, (p - 0.78) / 0.22)
    }

    private func drawPick(_ px: Double, _ py: Double, _ a: Double, _ tier: PickaxeTier) {
        let dx = cos(a), dy = sin(a)
        for i in 0...7 { plotF(px + dx * Double(i), py + dy * Double(i), i < 2 ? RGBA(0x3A2412) : RGBA(0x7A4A26)) }
        let ex = px + dx * 7, ey = py + dy * 7, nx = -dy, ny = dx, col = Pal.pickaxe(tier)
        for j in -4...4 {
            let back = Double(j * j) / 9
            plotF(ex + nx * Double(j) - dx * back, ey + ny * Double(j) - dy * back, abs(j) == 4 ? RGBA(0x241C2E) : col)
        }
        plotF(ex + dx, ey + dy, col)
    }

    private func drawOre(_ x: Int, _ y: Int, _ col: RGBA, _ r: Int, _ c: Int) {
        let ox = 2 + Int(h(r, c, 12) * 6), oy = 2 + Int(h(c, r, 13) * 6)
        mid.fill(x + ox, y + oy, 2, 1, col)
        mid.fill(x + ox + 1, y + oy + 1, 2, 1, col)
        mid.plot(x + ox + 3, y + oy + 2, col)
        mid.plot(x + ox, y + oy, RGBA(r: 255, g: 255, b: 255, a: 180))
    }

    private func drawMid() {
        let T = Self.T, W = Self.W, OX = Self.OX
        let t = clock
        mid.clear()
        let cy = Int(camY.rounded())
        let r0 = Int((Double(cy) / Double(T)).rounded(.down)) - 1
        let D = engine.state.depth
        var glowOre = 0

        for r in r0...(r0 + 12) where r >= 0 {
            let bm = biome(r)
            let style = Tiles.style(for: bm)
            let pal = style.palette
            let y = r * T - cy
            for c in -1...15 {
                if isOpen(r, c) { continue }
                let x = OX + c * T
                let wob = (r == D && (6...8).contains(c) && hitFlash > 0.55) ? 1 : 0
                mid.blit(Tiles.tile(bm, variant: Int(h(r, c, 1) * 4)), x, y + wob)
                if isOpen(r - 1, c) {
                    mid.fill(x, y, T, 1, pal[4])
                    mid.fill(x, y, T, 1, RGBA(r: 255, g: 235, b: 200, a: 90))
                }
                if isOpen(r, c - 1) { mid.fill(x, y, 1, T, RGBA(r: 255, g: 235, b: 200, a: 30)) }
                if isOpen(r, c + 1) { mid.fill(x + T - 1, y, 1, T, pal[0]) }
                if (6...8).contains(c), let g = engine.gem(atDepth: r, column: c - 6) {
                    let gx = x + 3 + Int(h(r, c, 5) * 3), gy = y + 3 + Int(h(c, r, 6) * 4)
                    mid.blit(Sprites.embeddedGem(g), gx, gy)
                    if sin(t * 3 + h(r, c, 8) * 40) > 0.94 {
                        let w = RGBA(0xFFFFFF)
                        mid.plot(gx + 2, gy - 2, w); mid.plot(gx + 2, gy + 5, w); mid.plot(gx - 1, gy + 1, w); mid.plot(gx + 5, gy + 1, w)
                    }
                    lights.append(Light(x: Double(gx + 2), y: Double(gy + 2), r: 11, col: Pal.gem(g).main, i: 0.75 + 0.25 * sin(t * 4 + Double(r))))
                    continue
                }
                if h(r, c, 11) < 0.13 {
                    drawOre(x, y, style.ore, r, c)
                    if let glow = style.glow, glowOre < 24 {
                        glowOre += 1
                        lights.append(Light(x: Double(x + 6), y: Double(y + 6), r: 9, col: glow, i: 0.45))
                    }
                }
            }
            if r == bm.startDepth && r > 0 {
                var x = 0
                while x < W {
                    let col = Int((Double(x - OX) / Double(T)).rounded(.down))
                    if !isOpen(r, col) { mid.plot(x + (r & 1), y, style.ore) }
                    x += 2
                }
            }
        }

        // Crepe sullo strato bersaglio
        let dmg = engine.layerProgress
        let styleD = Tiles.style(for: biome(D))
        let hot = styleD.glow ?? RGBA(0xFFCF8A)
        for c in Self.shaft {
            let x = OX + c * T, y = D * T - cy + (hitFlash > 0.55 ? 1 : 0)
            let pts = crackPoints(D, c)
            let n = Int(pow(dmg, 0.8) * Double(pts.count))
            if hitFlash > 0 { mid.fill(x, y, T, T, RGBA(r: 255, g: 245, b: 220, a: UInt8(hitFlash * 0.22 * 255))) }
            for (px, py) in pts.prefix(n) where px + 1 < T && py + 1 < T { mid.plot(x + px + 1, y + py + 1, styleD.palette[4]) }
            for (px, py) in pts.prefix(n) { mid.plot(x + px, y + py, RGBA(0x07050B)) }
            if dmg > 0.7 {
                let a = (dmg - 0.7) / 0.3 * (0.55 + 0.45 * sin(t * 14 + Double(c)))
                for k in stride(from: 0, to: n, by: 3) { mid.plot(x + pts[k].0, y + pts[k].1, hot.alpha(a)) }
                if c == 7 { lights.append(Light(x: Double(x + 6), y: Double(y + 6), r: 10 + 8 * dmg, col: hot, i: a * 0.6)) }
            }
            if dmg > 0.85, Double.random(in: 0...1) < 0.08 {
                burst(Double(x) + 2 + .random(in: 0...8), Double(y + cy + 2), 1, [styleD.palette[3], styleD.palette[2]], 0.3)
            }
        }

        // Torce sui gradoni
        for c in [3, 11] {
            var rt = D - 12
            while rt < D && isOpen(rt, c) { rt += 1 }
            let x = OX + c * T + (c < 7 ? 8 : 3), y = rt * T - cy - 7
            mid.fill(x, y + 3, 1, 4, RGBA(0x6B4423))
            let fl = sin(t * 17 + Double(c)) > 0
            mid.plot(x, y + 2, RGBA(0xFFD36B))
            mid.plot(x + (fl ? 1 : -1), y + 1, RGBA(0xFF9A3A))
            mid.plot(x, y + 1, RGBA(0xFFF3C4))
            if sin(t * 11 + Double(c * 3)) > 0.2 { mid.plot(x, y, RGBA(0xFF5A1A)) }
            lights.append(Light(x: Double(x), y: Double(y + 1), r: 44 * (1 + 0.06 * sin(t * 13 + Double(c))), col: RGBA(0xFF9A40), i: 1))
        }

        // La squadra di nani
        let tier = PickaxeTier.at(level: engine.level(.pickaxe))
        let crew = engine.crew
        let spots: [(c: Int, row: Int, flip: Bool, ph: Double)] = [(7, 0, false, 0), (9, 2, false, 0.37), (5, 2, true, 0.71), (12, 4, false, 0.12)]
        dwarfSpots.removeAll(keepingCapacity: true)
        for d in crew.reversed() {
            let i = d.id
            guard i < spots.count else { continue }
            let s = spots[i]
            let sprite = Sprites.dwarves[i]
            if i == 0 {
                let bob = engine.isPaused ? 0 : abs(sin(swing * .pi)) * 0.6
                let mx = OX + 7 * T + 1, my = Int((minerY - Double(cy) + bob).rounded())
                mid.blit(sprite, mx, my)
                drawPick(Double(mx + 8), Double(my + 7), Self.swingAngle(swing), tier)
                dwarfSpots[d.id] = CGPoint(x: mx + 5, y: my + cy)
                let lr = (44 + Double(min(engine.level(.lantern), 20)) * 3) * (1 + 0.03 * sin(t * 9) + 0.02 * sin(t * 23))
                lights.append(Light(x: Double(mx + 7), y: Double(my + 1), r: lr, col: RGBA(0xFFD89A), i: 1))
                if flash > 0 { lights.append(Light(x: Double(mx + 5), y: Double(my + 8), r: 140, col: RGBA(0xFFF0C0), i: flash)) }
            } else {
                let hx = OX + s.c * T + 1, hy = (D - s.row) * T - 12 - cy
                let ph = (swing * 0.8 + s.ph).truncatingRemainder(dividingBy: 1)
                mid.blit(sprite, hx, hy, flip: s.flip)
                let a = Self.swingAngle(ph)
                drawPick(Double(hx + (s.flip ? 1 : 8)), Double(hy + 7), s.flip ? .pi - a : a, tier)
                dwarfSpots[d.id] = CGPoint(x: hx + 5, y: hy + cy)
                lights.append(Light(x: Double(hx + (s.flip ? 2 : 7)), y: Double(hy + 1), r: 18, col: RGBA(0xFFE0A0), i: 0.55))
            }
        }
        if let s = spark { lights.append(Light(x: s.x, y: s.y - Double(cy), r: 14, col: RGBA(0xFFF3C4), i: s.t)) }

        for p in chunks {
            let a = min(1, p.life / 18)
            mid.blit(p.img, Int(p.x.rounded()), Int((p.y - Double(cy)).rounded()), alpha: a, sx: p.sx, sy: p.sy, sw: p.s, sh: p.s)
        }
        for p in particles {
            mid.plot(Int(p.x.rounded()), Int((p.y - Double(cy)).rounded()), p.col.alpha(min(1, p.life / 15)))
        }
    }

    // MARK: Disegno: primo piano

    private func drawForeground() {
        let W = Self.W, H = Self.H
        fg.clear()
        let fy = camY * 1.35, seg = 64.0
        let k0 = Int((fy / seg).rounded(.down)) - 1
        for k in k0...(k0 + 3) {
            let baseY = Double(k) * seg - fy, left = (k & 1) == 0
            let len = 26 + h(k, 3, 9) * 30, wid = 14 + h(k, 4, 9) * 16
            for yy in 0..<Int(len) {
                let y = Int((baseY + Double(yy)).rounded())
                if y < 0 || y >= H { continue }
                let w = max(0, Int((wid * sin(.pi * min(1, Double(yy) / len * 1.05 + 0.03)) * (0.82 + 0.18 * h(k, yy >> 1, 5))).rounded()))
                if left {
                    fg.fill(0, y, w, 1, RGBA(0x0A0710))
                    fg.plot(w - 1, y, RGBA(r: 255, g: 170, b: 90, a: 115))
                } else {
                    fg.fill(W - w, y, w, 1, RGBA(0x0A0710))
                    fg.plot(W - w, y, RGBA(r: 255, g: 170, b: 90, a: 115))
                }
            }
        }
    }

    // MARK: Luci

    private func computeLights() {
        let LW = Self.LW, LH = Self.LH
        for i in 0..<(LW * LH) { lightProd[i] = 1 }
        for i in 0..<(LW * LH * 3) { glowAcc[i] = 0 }
        for L in lights where L.i > 0.01 {
            let li = Float(min(1, L.i)), gi = Float(min(1.2, L.i))
            // In texel: 1 texel = 2 pixel dell'arte.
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
                        let g = Float(1 - dist / Rg) * 0.32 * gi
                        glowAcc[idx * 3] += cr * g
                        glowAcc[idx * 3 + 1] += cg * g
                        glowAcc[idx * 3 + 2] += cb * g
                    }
                }
            }
        }
        for i in 0..<(LW * LH) {
            let p = lightProd[i]
            lightBytes[i * 4] = UInt8(max(0, min(255, (1 - 0.8 * p) * 255)))
            lightBytes[i * 4 + 1] = UInt8(max(0, min(255, (1 - 0.81 * p) * 255)))
            lightBytes[i * 4 + 2] = UInt8(max(0, min(255, (1 - 0.74 * p) * 255)))
            lightBytes[i * 4 + 3] = 255
            glowBytes[i * 4] = UInt8(min(255, glowAcc[i * 3] * 255))
            glowBytes[i * 4 + 1] = UInt8(min(255, glowAcc[i * 3 + 1] * 255))
            glowBytes[i * 4 + 2] = UInt8(min(255, glowAcc[i * 3 + 2] * 255))
            glowBytes[i * 4 + 3] = 255
        }
    }

    private func upload() {
        let b = bg, m = mid, f = fg
        bgTex.modifyPixelData { ptr, len in if let ptr { b.writeTexture(into: ptr, length: len) } }
        midTex.modifyPixelData { ptr, len in if let ptr { m.writeTexture(into: ptr, length: len) } }
        if useFg { fgTex.modifyPixelData { ptr, len in if let ptr { f.writeTexture(into: ptr, length: len) } } }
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

    private func updateDust(_ dt: Double) {
        guard useDust else { return }
        let W = Double(Self.W), H = Double(Self.H)
        for i in dust.indices {
            var d = dust[i]
            d.x += (d.vx + sin(d.ph + clock / 1.5)) * dt
            d.y += d.vy * dt
            if d.y < -2 { d.y = H + 2; d.x = .random(in: 0..<W) }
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

    private func updateOverlay() {
        let D = engine.state.depth
        let text = "\(D) m"
        if text != shownDepthTag {
            shownDepthTag = text
            let img = PixelFont.render(text, color: RGBA(0xFFF3D6))
            let tex = SKTexture(cgImage: img.cgImage())
            tex.filteringMode = .nearest
            depthTag.texture = tex
            depthTag.size = CGSize(width: CGFloat(img.width) * Self.pixelScale, height: CGFloat(img.height) * Self.pixelScale)
        }
        depthTag.position = scenePoint(Double(Self.W - 3), Double(D * Self.T) - camY + 6)

        let next = Biome.at(depth: D + 5)
        if next.startDepth > D - 8, next.startDepth <= D + 5, next.startDepth > 0 {
            let t = "\(next.startDepth) m · \(next.name)"
            if t != shownBiomeTag {
                shownBiomeTag = t
                let img = PixelFont.render(t, color: Tiles.style(for: next).ore)
                let tex = SKTexture(cgImage: img.cgImage())
                tex.filteringMode = .nearest
                biomeTag.texture = tex
                biomeTag.size = CGSize(width: CGFloat(img.width) * Self.pixelScale, height: CGFloat(img.height) * Self.pixelScale)
            }
            biomeTag.isHidden = false
            biomeTag.position = scenePoint(3, Double(next.startDepth * Self.T) - camY - 1)
        } else {
            biomeTag.isHidden = true
        }
    }
}
