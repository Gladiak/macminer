import MacMinerCore
import SpriteKit

/// Reuse sprite nodes for the same ledges as the camera descends. Only the block
/// assignments change on a new level. No new terrain texture is needed per frame.
@MainActor
final class MineLayers {
    private struct BlockKey: Hashable {
        let style: Int
        let cycle: Int
        let variant: Int
        let exposed: Bool
    }
    private struct Block {
        let column: Int
        let relativeRow: Int
        let exposed: Bool
        let node: SKSpriteNode
    }
    private struct GemSlot {
        let node: SKSpriteNode
        let column: Int
        let relativeRow: Int
    }

    private let backdrop = SKSpriteNode()
    private let terrain = SKNode()
    private let scenery = SKSpriteNode()
    private var blocks: [Block] = []
    private var slots: [GemSlot] = []
    private var miners: [SKSpriteNode] = []
    private var frames = MinerArt.stations.map { _ in [Int: SKTexture]() }
    private var material: PickaxeTier?
    private var lastDepth: Int?
    private var lastStyle: Int?
    private var tiles: [BlockKey: SKTexture] = [:]
    private lazy var gems = MineArt.gems.mapValues { texture($0) }

    private func texture(_ image: PixelImage) -> SKTexture {
        let tex = SKTexture(cgImage: image.cgImage())
        tex.filteringMode = .nearest
        return tex
    }

    func attach(to world: SKNode, background: SKNode) {
        backdrop.anchorPoint = .zero
        backdrop.size = MineScene.sceneSize
        backdrop.size.height += CGFloat(MineArt.headroom) * MineScene.pixelScale
        background.addChild(backdrop)
        terrain.zPosition = 0.25
        world.addChild(terrain)
        let side = MineScene.T
        let scale = Int(MineScene.pixelScale)
        let edge = side * scale
        for col in -1...15 {
            let x = MineScene.OX + col * side
            let top = MineArt.height(x + side / 2)
            for y in stride(from: top, to: MineScene.H, by: side) {
                let row = (y - MineArt.floor) / side
                let block = SKSpriteNode()
                block.anchorPoint = CGPoint(x: 0, y: 1)
                block.size = CGSize(width: edge, height: edge)
                block.position = CGPoint(x: x * scale, y: -y * scale)
                if !MineScene.shaft.contains(col) {
                    block.color = NSColor(srgbRed: 0.06, green: 0.06, blue: 0.1, alpha: 1)
                    block.colorBlendFactor = min(0.16, CGFloat(y - top) / 420 + 0.03)
                }
                terrain.addChild(block)
                blocks.append(Block(column: col, relativeRow: row, exposed: y == top, node: block))
                if MineScene.shaft.contains(col) {
                    let gem = SKSpriteNode()
                    gem.size = block.size
                    gem.anchorPoint = block.anchorPoint
                    gem.zPosition = 0.05
                    block.addChild(gem)
                    slots.append(GemSlot(node: gem, column: col - MineScene.shaft[0], relativeRow: row))
                }
            }
        }
        scenery.size = MineScene.sceneSize
        scenery.anchorPoint = CGPoint(x: 0, y: 1)
        scenery.zPosition = 0.1
        terrain.addChild(scenery)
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

    func updateTerrain(engine: GameEngine, offset: Int, impact: Bool) {
        let depth = engine.state.depth
        let style = Biome.at(depth: depth).style
        if style != lastStyle {
            backdrop.texture = texture(MineArt.backdrop(style: style))
            scenery.texture = texture(MineArt.scenery(style: style))
            lastStyle = style
        }
        terrain.position.y = MineScene.sceneSize.height - CGFloat(offset) * MineScene.pixelScale
        backdrop.position.y = -CGFloat(MineArt.backgroundOffset(offset)) * MineScene.pixelScale
        if depth != lastDepth {
            // Bound retained textures even after importing a much deeper save.
            if tiles.count > 240 { tiles.removeAll(keepingCapacity: true) }
            for block in blocks {
                let row = depth + block.relativeRow
                let biome = Biome.at(depth: max(0, row))
                let variant = Int(Tiles.h(row, block.column, 1) * 16)
                let key = BlockKey(style: biome.style, cycle: biome.cycle, variant: variant, exposed: block.exposed)
                if tiles[key] == nil {
                    tiles[key] = texture(MineArt.slab(biome, variant: variant, surface: block.exposed))
                }
                block.node.texture = tiles[key]
            }
            lastDepth = depth
        }
        // A vein or an upgrade can change a find without changing the depth.
        for slot in slots {
            let type = engine.gem(atDepth: depth + slot.relativeRow, column: slot.column)
            slot.node.isHidden = type == nil
            if let type { slot.node.texture = gems[type] }
            if slot.relativeRow == 0 {
                slot.node.parent?.position.y = -CGFloat(MineArt.floor + (impact ? 1 : 0)) * MineScene.pixelScale
            }
        }
    }

    func updateCrew(_ crew: [Dwarf], tier: PickaxeTier, sequence: Double, leadY: Int, offset: Int) {
        if tier != material {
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
                let image = MinerArt.frame(id: id, phase: Double(index) / Double(count), tier: tier)
                frames[id][index] = texture(image)
            }
            node.texture = frames[id][index]
            let y = id == 0 ? leadY : MineArt.floor + offset - station.rowsUp * MineScene.T
            node.position = CGPoint(
                x: CGFloat(station.x) * MineScene.pixelScale + (station.flip ? 1 : 0),
                y: MineScene.sceneSize.height - CGFloat(y) * MineScene.pixelScale)
        }
    }
}
