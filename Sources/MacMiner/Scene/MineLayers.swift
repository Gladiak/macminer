import MacMinerCore
import SpriteKit

/// Rock, backdrop and crew. Everything in the rock has a fixed place in the world and only
/// the camera moves, so the walls really scroll by as the crew goes down. A small grid of
/// nodes follows the camera: it takes new textures when it moves on by a row.
@MainActor
final class MineLayers {
    private struct BlockKey: Hashable {
        let look: Int
        let cycle: Int
        let variant: Int
        let surface: Bool
        let meadow: Bool
    }
    private struct Block {
        let column: Int
        let line: Int
        let node: SKSpriteNode
        let detail: SKSpriteNode
    }

    private static let columns = Array(-1...15)
    /// Enough rows to cover the scene at any scroll position, shake included.
    private static let lines = MineScene.H / MineScene.T + 2
    private static let rowsUp = Dictionary(uniqueKeysWithValues: columns.map { ($0, MineArt.rowsUp(column: $0)) })

    private let far = SKNode()
    private let terrain = SKNode()
    private let meadow = SKSpriteNode()
    /// The camp behind the shaft: one building for each thing the player has. Night turns the sky blue and lights the stars.
    private var camp: [SKSpriteNode] = []
    private let stars = SKSpriteNode()
    private var campKey = ""
    private var night = 0.0
    private let guardian = SKSpriteNode()
    private var faces: [Int: SKTexture] = [:]
    private let shade = SKSpriteNode()
    private var panels: [SKSpriteNode] = []
    private var blocks: [Block] = []
    private var gemNodes: [Int: SKSpriteNode] = [:]
    private var miners: [SKSpriteNode] = []
    private var frames = MinerArt.stations.map { _ in [Int: SKTexture]() }
    private var material: PickaxeTier?
    private var metal: PickaxeLook?
    /// The mountain on screen: a Rebirth can move the crew to another one.
    private var mine = Mine.old
    private var lastDepth: Int?
    private var lastRow: Int?
    private var tiles: [BlockKey: SKTexture] = [:]
    private var walls: [Int: SKTexture] = [:]
    private var seams: [Int: SKTexture] = [:]
    private var sheets: [Int: SKTexture] = [:]
    private var details: [Int: SKTexture] = [:]
    private lazy var sky = soft(MineArt.sky(mine))
    private lazy var gems = MineArt.gems.mapValues { texture($0) }

    private static let softener = CIContext(options: [.cacheIntermediates: false])

    /// The backdrop is a little out of focus. The blur is baked into its textures once, instead of filtering the
    /// whole layer again at every frame.
    private func soft(_ image: PixelImage) -> SKTexture {
        let input = CIImage(cgImage: image.cgImage(scale: 2))
        let blurred = input.clampedToExtent().applyingGaussianBlur(sigma: 0.75).cropped(to: input.extent)
        guard let out = Self.softener.createCGImage(blurred, from: input.extent) else { return texture(image) }
        let tex = SKTexture(cgImage: out)
        tex.filteringMode = .linear
        return tex
    }

    private func texture(_ image: PixelImage) -> SKTexture {
        let tex = SKTexture(cgImage: image.cgImage())
        tex.filteringMode = .nearest
        return tex
    }

    // MARK: World

    static func floorDiv(_ a: Int, _ b: Int) -> Int { Int((Double(a) / Double(b)).rounded(.down)) }

    /// First row of rock in a column. The crew digs its terraces down with it; the walls stay.
    static func top(column: Int, depth: Int) -> Int {
        guard let up = rowsUp[column] ?? nil else { return MineArt.surfaceRow }
        return depth - up
    }

    /// Two biomes interlock over a couple of rows instead of meeting on a straight line.
    static func biome(row: Int, column: Int, mine: Mine = .old) -> Biome {
        let here = Biome.at(depth: max(0, row), mine: mine)
        guard row >= 0, let end = here.endDepth, end - row <= 2 else { return here }
        return Tiles.h(row, column, 31) < (end - row == 1 ? 0.45 : 0.18) ? Biome.at(depth: end, mine: mine) : here
    }

    /// Which row of the biome's sheet a world row shows, and whether that sheet is mirrored.
    private static func sheet(row: Int) -> (line: Int, flip: Bool) {
        let index = floorDiv(row, MineArt.sheetRows)
        return (row - index * MineArt.sheetRows, Tiles.h(index, 3, 32) < 0.5)
    }

    // MARK: Setup

    func attach(to world: SKNode) {
        let scale = MineScene.pixelScale
        world.addChild(far)
        var c = PixelCanvas(width: 184, height: 40)
        for i in 0..<60 {
            let x = Int(Tiles.h(i, 1, 90) * 184), y = Int(Tiles.h(i, 2, 90) * 40)
            c.plot(x, y, RGBA(0xE8EEFF).alpha(0.35 + 0.6 * Tiles.h(i, 3, 90)))
        }
        for y in -4...4 { for x in -4...4 where x * x + y * y <= 17 && (x - 2) * (x - 2) + (y + 1) * (y + 1) > 12 { c.plot(118 + x, 12 + y, RGBA(0xFFF3D0)) } }
        stars.texture = soft(c.image)
        stars.size = CGSize(width: 368, height: 80)
        stars.anchorPoint = .zero
        stars.zPosition = 0.4
        stars.isHidden = true
        far.addChild(stars)
        terrain.zPosition = 0.25
        world.addChild(terrain)
        let edge = CGFloat(MineScene.T) * scale
        for line in 0..<Self.lines {
            for column in Self.columns {
                let block = SKSpriteNode()
                block.anchorPoint = CGPoint(x: 0, y: 1)
                block.size = CGSize(width: edge, height: edge)
                block.position = CGPoint(x: CGFloat(MineScene.OX + column * MineScene.T) * scale, y: -CGFloat(line) * edge)
                block.color = NSColor(srgbRed: 0.06, green: 0.06, blue: 0.1, alpha: 1)
                terrain.addChild(block)
                let detail = SKSpriteNode()
                detail.size = block.size
                detail.position = CGPoint(x: edge / 2, y: -edge / 2)
                detail.zPosition = 0.05
                block.addChild(detail)
                blocks.append(Block(column: column, line: line, node: block, detail: detail))
            }
        }
        guardian.anchorPoint = CGPoint(x: 0, y: 1)
        guardian.size = CGSize(width: GuardianArt.size, height: GuardianArt.size)
        guardian.color = .white
        guardian.zPosition = 0.3
        guardian.isHidden = true
        world.addChild(guardian)
        meadow.texture = texture(MineArt.meadow())
        meadow.size = CGSize(width: MineScene.sceneSize.width, height: CGFloat(MineArt.meadowHeight) * scale)
        meadow.anchorPoint = .zero
        meadow.zPosition = 0.4
        world.addChild(meadow)
        shade.texture = texture(MineArt.shade())
        shade.size = MineScene.sceneSize
        shade.anchorPoint = .zero
        shade.zPosition = 0.5
        world.addChild(shade)
        for station in MinerArt.stations {
            let node = SKSpriteNode()
            node.zPosition = 1.5
            node.anchorPoint = CGPoint(
                x: CGFloat(MinerArt.origin) / CGFloat(MinerArt.width),
                y: 1 - CGFloat(MinerArt.floorY) / CGFloat(MinerArt.height))
            node.size = CGSize(width: MinerArt.width, height: MinerArt.height)
            node.xScale = station.flip ? -1 : 1
            world.addChild(node)
            miners.append(node)
        }
    }

    // MARK: Terrain

    /// `cy` is the camera in whole art pixels; the scene shifts the world by the remaining fraction.
    func updateTerrain(engine: GameEngine, cy: Int, impact: Bool) {
        let T = MineScene.T, scale = MineScene.pixelScale, depth = engine.state.depth
        let first = Self.floorDiv(cy - 2, T)
        if engine.mine != mine {
            mine = engine.mine
            sky = soft(MineArt.sky(mine))
            meadow.texture = texture(MineArt.meadow(mine))
            faces = [:]
            lastDepth = nil
        }
        terrain.position.y = MineScene.sceneSize.height + CGFloat(cy - first * T) * scale
        // Clamped just off screen: an effect node renders the bounds of all its children, hidden
        // ones included, and a meadow left hundreds of meters above would exceed the texture limit.
        let ground = min(1, CGFloat(cy - MineArt.surfaceRow * T) * scale)
        meadow.position.y = MineScene.sceneSize.height + ground
        meadow.isHidden = ground > 0
        if depth != lastDepth || first != lastRow {
            assign(first: first, depth: depth)
            lastDepth = depth
            lastRow = first
        }
        let covered = Self.guardianRows(depth: depth)
        for block in blocks where MineScene.shaft.contains(block.column) {
            let row = first + block.line
            block.node.position.y = -CGFloat(block.line * T + (impact && row == depth ? 1 : 0)) * scale
            guard row >= depth else { continue }
            guard !covered.contains(row) else {
                block.detail.isHidden = true
                continue
            }
            // A vein or an upgrade can change a find without changing the depth.
            let type = engine.gem(atDepth: row, column: block.column - MineScene.shaft[0])
            block.detail.isHidden = type == nil
            if let type { block.detail.texture = gems[type] }
        }
    }

    /// Rows of the shaft the next guardian fills: they show no gems.
    static func guardianRows(depth: Int) -> Range<Int> {
        let row = Guardian.next(from: depth)
        return row..<(row + 3)
    }

    /// The next guardian sits in the rock at its depth and comes into view as the crew goes down.
    /// `hit` (0…1) is the flash of the last blow. Returns its top edge in art pixels, nil when out of view.
    func updateGuardian(depth: Int, cy: Int, hit: Double, clock: Double, phase: Int) -> (kind: Guardian, y: Int, awake: Bool)? {
        let row = Guardian.next(from: depth), y = row * MineScene.T - cy
        // Parked just below the screen when far away: hidden nodes count in the bounds of the effect node.
        guard y < MineScene.H, let kind = Guardian.at(row) else {
            guardian.isHidden = true
            guardian.position = .zero
            return nil
        }
        let fighting = row == depth
        // Asleep until the crew stands on its head; then it blinks now and then and glares at every blow.
        let eyes: GuardianArt.Eyes = !fighting ? .shut : hit > 0.4 ? .angry
            : clock.truncatingRemainder(dividingBy: 4.7) < 0.16 ? .shut : .open
        let phases = Ancient.isAt(row) ? Ancient.phases - (fighting ? phase : 0) : nil
        let key = (kind.rawValue * 3 + (eyes == .open ? 0 : eyes == .shut ? 1 : 2)) * 8 + (phases ?? 0)
        if faces[key] == nil { faces[key] = texture(GuardianArt.draw(kind, eyes: eyes, mine: mine, phases: phases)) }
        guardian.texture = faces[key]
        guardian.colorBlendFactor = fighting ? CGFloat(hit) * 0.18 : 0
        let push = fighting && hit > 0.55 ? 1 : 0, scale = MineScene.pixelScale
        guardian.position = CGPoint(x: CGFloat(MineScene.OX + MineScene.shaft[0] * MineScene.T) * scale,
                                    y: MineScene.sceneSize.height - CGFloat(y + push) * scale)
        guardian.isHidden = false
        return (kind, y + push, eyes != .shut)
    }

    private func assign(first: Int, depth: Int) {
        // Bound retained textures even after importing a much deeper save.
        if tiles.count > 240 { tiles.removeAll(keepingCapacity: true) }
        for block in blocks {
            let row = first + block.line
            let top = Self.top(column: block.column, depth: depth)
            block.node.isHidden = row < top
            guard row >= top else { continue }
            let biome = Self.biome(row: row, column: block.column, mine: mine)
            let key = BlockKey(
                look: biome.look, cycle: biome.cycle, variant: Int(Tiles.h(row, block.column, 1) * 16),
                surface: row == top, meadow: row == Self.top(column: block.column, depth: 0))
            if tiles[key] == nil {
                tiles[key] = texture(MineArt.slab(biome, variant: key.variant, surface: key.surface, meadow: key.meadow))
            }
            block.node.texture = tiles[key]
            guard !MineScene.shaft.contains(block.column) else { continue }
            block.node.colorBlendFactor = Self.rowsUp[block.column] == .some(nil) ? 0.1 : min(0.16, CGFloat(row - top) / 35 + 0.03)
            let sheet = Self.sheet(row: row)
            block.detail.isHidden = row <= Self.top(column: block.column, depth: 0)
            block.detail.xScale = sheet.flip ? -1 : 1
            block.detail.texture = detail(look: biome.look, line: sheet.line, column: sheet.flip ? 14 - block.column : block.column)
        }
    }

    /// One block's piece of the strata sheet.
    private func detail(look: Int, line: Int, column: Int) -> SKTexture? {
        let key = (look * MineArt.sheetRows + line) * 32 + column + 1
        if let piece = details[key] { return piece }
        let sheet = sheets[look] ?? texture(MineArt.strata(look: look))
        sheets[look] = sheet
        let width = CGFloat(MineScene.W + MineArt.sheetMargin * 2), side = CGFloat(MineScene.T)
        let height = CGFloat(MineArt.sheetRows)
        let piece = SKTexture(
            rect: CGRect(
                x: CGFloat(MineScene.OX + column * MineScene.T + MineArt.sheetMargin) / width,
                y: (height - 1 - CGFloat(line)) / height, width: side / width, height: 1 / height),
            in: sheet)
        piece.filteringMode = .nearest
        details[key] = piece
        return piece
    }

    /// Animated points of the rock in view, in scene pixels. What was dug is gone.
    func glints(depth: Int, cy: Int, _ body: (_ look: Int, _ index: Int, _ x: Int, _ y: Int) -> Void) {
        let height = MineArt.sheetRows * MineScene.T
        for sheet in Self.floorDiv(cy, height)...Self.floorDiv(cy + MineScene.H, height) {
            let flip = Self.sheet(row: sheet * MineArt.sheetRows).flip
            for (style, points) in MineArt.glints.enumerated() {
                for (index, point) in points.enumerated() {
                    let x = flip ? 184 - point.x : point.x
                    let row = Self.floorDiv(sheet * height + point.y, MineScene.T)
                    let column = Self.floorDiv(x - MineScene.OX, MineScene.T)
                    guard row > Self.top(column: column, depth: depth), row >= 0,
                        Self.biome(row: row, column: column, mine: mine).style == style
                    else { continue }
                    body(mine.look + style, index, x, sheet * height + point.y - cy)
                }
            }
        }
    }

    // MARK: Backdrop

    /// Lays out the far wall: panels of the biomes in view, each one starting at its own depth.
    func updateBackdrop(camera: Double, shift: Double) {
        // The backdrop has its own speed: cancel the fraction the scene adds to the world.
        far.position.y = -shift
        var used = 0
        func place(_ tex: SKTexture, y: Double, height: Int) {
            if used == panels.count {
                let node = SKSpriteNode()
                node.anchorPoint = CGPoint(x: 0, y: 1)
                far.addChild(node)
                panels.append(node)
            }
            let node = panels[used]
            node.texture = tex
            node.size = CGSize(width: MineScene.sceneSize.width, height: CGFloat(height) * MineScene.pixelScale)
            node.position.y = MineScene.sceneSize.height - (CGFloat(y) * MineScene.pixelScale * 2).rounded() / 2
            node.zPosition = CGFloat(used) * 0.001
            node.isHidden = false
            used += 1
        }
        // The backdrop moves slower, so it can still show a biome the crew has already left.
        let ground = MineArt.backdropY(row: 1, camera: camera)
        if ground > 0 {
            place(sky, y: ground - Double(MineArt.skyHeight), height: MineArt.skyHeight)
            panels[0].color = NSColor(srgbRed: 0.07, green: 0.1, blue: 0.26, alpha: 1)
            panels[0].colorBlendFactor = CGFloat(night) * 0.72
        } else if !panels.isEmpty { panels[0].colorBlendFactor = 0 }
        let y = MineScene.sceneSize.height - (CGFloat(ground) * MineScene.pixelScale * 2).rounded() / 2
        for (i, b) in camp.enumerated() {
            // Parked at the edge when out of view, as for the meadow.
            b.isHidden = ground < 0
            b.position = CGPoint(x: 184 + (CGFloat(i) - CGFloat(camp.count - 1) / 2) * min(58, 236 / CGFloat(max(1, camp.count))), y: b.isHidden ? 0 : y + 10)
        }
        stars.isHidden = ground < 0 || night <= 0
        stars.position.y = stars.isHidden ? 0 : y + 40
        let visible = Double(MineScene.H)
        let deepest = Int((camera + visible * 2) / Double(MineScene.T)) + 8
        var biome = Biome.at(depth: max(0, Int(camera / Double(MineScene.T)) - 8), mine: mine)
        while biome.startDepth <= max(0, deepest) {
            let start = MineArt.backdropY(row: max(1, biome.startDepth), camera: camera)
            let end = biome.endDepth.map { MineArt.backdropY(row: $0, camera: camera) } ?? .infinity
            if start < visible, end > 0 {
                let wall = walls[biome.look] ?? soft(MineArt.wall(look: biome.look))
                walls[biome.look] = wall
                let height = Double(MineArt.panelHeight)
                var y = start + max(0, (-start / height).rounded(.down)) * height
                while y < min(visible, end) {
                    place(wall, y: y, height: MineArt.panelHeight)
                    y += height
                }
                if start > -Double(MineArt.seamHeight) {
                    let seam = seams[biome.look] ?? soft(MineArt.seam(look: biome.look))
                    seams[biome.look] = seam
                    place(seam, y: start - Double(MineArt.seamHeight), height: MineArt.seamHeight)
                }
            }
            guard let next = biome.endDepth else { break }
            biome = Biome.at(depth: next, mine: mine)
        }
        for node in panels[used...] { node.isHidden = true }
    }

    /// Rebuilds the camp when a building joins it.
    func updateCamp(engine: GameEngine, night: Double, clock: Double) {
        self.night = night
        stars.alpha = CGFloat(night) * (0.85 + 0.15 * CGFloat(sin(clock * 2)))
        let s = engine.state
        guard s.depth < 40 else { return }
        var owned: [VillageArt.Building] = [.tavern]
        if engine.isHired(.smith) { owned.append(.forge) }
        if engine.isHired(.scout) { owned.append(.expeditions) }
        if s.rebirths > 0 { owned += [.guildHall, .shards] }
        if engine.pagesFound > 0 { owned.append(.records) }
        let key = "\(owned)"
        guard key != campKey else { return }
        campKey = key
        camp.forEach { $0.removeFromParent() }
        camp = owned.map { b in
            let art = VillageArt.sprites[b]!
            let n = SKSpriteNode(texture: soft(art), size: CGSize(width: Double(art.width) * 0.75, height: Double(art.height) * 0.75))
            n.anchorPoint = CGPoint(x: 0.5, y: 0)
            n.zPosition = 0.5
            n.color = NSColor(srgbRed: 0.09, green: 0.12, blue: 0.16, alpha: 1)
            n.colorBlendFactor = 0.1
            far.addChild(n)
            return n
        }
    }

    // MARK: Crew

    /// `leadY` is the screen height of the Dig Boss's boots; the others stand on their terraces.
    func updateCrew(_ crew: [Dwarf], tier: PickaxeTier, look: PickaxeLook, sequence: Double, leadY: Int) {
        if tier != material || look != metal {
            metal = look
            frames = miners.map { _ in [:] }
            material = tier
        }
        for (id, node) in miners.enumerated() {
            node.isHidden = !crew.contains { $0.id == id }
            guard !node.isHidden else { continue }
            let station = MinerArt.stations[id]
            let cycle = sequence * Double(station.loops) + station.offset
            let count = station.frameCount
            let index = Int((cycle - floor(cycle)) * Double(count))
            if frames[id][index] == nil {
                let image = MinerArt.frame(id: id, phase: Double(index) / Double(count), tier: tier, look: look)
                frames[id][index] = texture(image)
            }
            node.texture = frames[id][index]
            node.position = CGPoint(
                x: CGFloat(station.x) * MineScene.pixelScale + (station.flip ? 1 : 0),
                y: MineScene.sceneSize.height - CGFloat(leadY - station.rowsUp * MineScene.T) * MineScene.pixelScale)
        }
    }
}
