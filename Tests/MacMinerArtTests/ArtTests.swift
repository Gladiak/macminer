import MacMinerCore
import Testing

@testable import MacMiner

@Suite("Mine artwork")
struct ArtTests {
    @Test("The full animation fits the ledges and each tool makes contact", arguments: Dwarf.crew.map(\.id))
    func swing(id: Int) {
        let station = MinerArt.stations[id]
        let floor = MineArt.height(station.x)
        #expect(floor == MineArt.floor - 12 * station.rowsUp)
        var contacts = 0
        var touching = false
        var highest = Set<Int>()
        var clipped = Set<Int>()
        var missingColor = false
        for index in 0..<station.frameCount {
            let frame = MinerArt.frame(id: id, phase: Double(index) / Double(station.frameCount), tier: .iron)
            var hit = false
            var top = frame.height
            for y in 0..<frame.height {
                for x in 0..<frame.width where frame[x, y].a > 0 {
                    let dx = x - MinerArt.origin
                    let worldX = station.x * 2 + (station.flip ? -dx : dx)
                    let worldY = floor * 2 + y - MinerArt.floorY
                    if worldY < 0 || worldX < 0 || worldX >= 368 { clipped.insert(worldX) }
                    if worldY < floor * 2 && worldY >= MineArt.height(worldX / 2) * 2 { clipped.insert(worldX) }
                    if worldY >= floor * 2 && dx > 8 { hit = true }
                    if frame[x, y] == RGBA(0xFF00FF) { missingColor = true }
                    top = min(top, y)
                }
            }
            if hit && !touching { contacts += 1 }
            touching = hit
            highest.insert(top)
        }
        #expect(clipped.isEmpty)
        #expect(!missingColor)
        #expect(contacts == (id == 2 ? 2 : 1))
        #expect(highest.count > 6)
    }

    @Test("Portraits, upgrades and gem types remain distinct")
    func variants() {
        #expect(Set(Sprites.dwarfFaces.map(\.pixels)).count == Dwarf.crew.count)
        #expect(Set(MineArt.gems.values.map(\.pixels)).count == GemType.allCases.count)
        let picks = PickaxeTier.allCases.map { MinerArt.frame(id: 0, phase: 0.6, tier: $0).pixels }
        #expect(Set(picks).count == PickaxeTier.allCases.count)
    }

    @Test("Tile variants cover all five biomes and later cycles", arguments: [0, 50, 200, 500, 1000, 2000, 3000])
    func blocks(depth: Int) {
        let biome = Biome.at(depth: depth)
        for variant in 0..<16 {
            let face = MineArt.slab(biome, variant: variant, surface: true)
            let buried = MineArt.slab(biome, variant: variant, surface: false)
            #expect(face.width == 24 && face.height == 24)
            #expect(face.pixels != buried.pixels)
        }
    }

    @Test("Going down moves the terraces and leaves the walls where they are")
    @MainActor func descent() {
        for depth in [0, 1, 60, 90_000] {
            #expect(MineLayers.top(column: 0, depth: depth) == MineArt.surfaceRow)
            #expect(MineLayers.top(column: 14, depth: depth) == MineArt.surfaceRow)
            for column in 2...12 {
                #expect(MineLayers.top(column: column, depth: depth + 1) == MineLayers.top(column: column, depth: depth) + 1)
            }
            #expect(MineLayers.top(column: 7, depth: depth) == depth)
        }
    }

    @Test("The backdrop only ever scrolls up, and the forest is gone after a few meters")
    func backdrop() {
        let camera = { (depth: Int) in Double(depth * 12 - MineArt.floor) }
        for depth in 0..<60 {
            #expect(MineArt.backdropY(row: 50, camera: camera(depth + 1)) < MineArt.backdropY(row: 50, camera: camera(depth)))
        }
        #expect(MineArt.backdropY(row: 1, camera: camera(0)) > 0)
        #expect(MineArt.backdropY(row: 1, camera: camera(14)) < 0)
    }

    @Test("Biomes interlock just above the border and never past it", arguments: [50, 200, 500, 1000, 2000, 2250])
    @MainActor func borders(start: Int) {
        let above = Biome.at(depth: start - 1), below = Biome.at(depth: start)
        #expect((-1...15).allSatisfy { MineLayers.biome(row: start, column: $0) == below })
        #expect((-1...15).allSatisfy { MineLayers.biome(row: start - 3, column: $0) == above })
        let mixed = (-1...15).filter { MineLayers.biome(row: start - 1, column: $0) == below }.count
        #expect(mixed > 0 && mixed < 17)
    }
}
