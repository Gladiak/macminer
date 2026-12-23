import MacMinerCore

/// The small things around the notch: what Pip has next to it, and Brunilda's corner of the mine.
enum NotchArt {
    /// A parcel with a bow: rare gems to collect.
    static let pack = PixelImage(rows: ["..kkk.kkk..", ".kYYkkkYYk.", "..kYYkYYk..", "kkkkkYkkkkk", "kHHHHYHHHHk", "kHHHHYHHHhk", "kYYYYYYYYyk", "kHHHHYHHHhk", "kHHHHYHHhhk", "kkkkkkkkkkk"],
                                 palette: Pal.base)
    /// A sign with a question mark: a choice only you can make.
    static let question = PixelImage(rows: ["kkkkkkkkkkk", "kNNNkkkNNNk", "kNNkNNNkNNk", "kNNNNNNkNNk", "kNNNNkkNNNk", "kNNNNkNNNNk", "kNNNNNNNNNk", "kNNNNkNNNNk", "kkkkkkkkkkk",
                                            "....kHk....", "....kHk....", "....kHk....", "....kkk...."], palette: Pal.base)
    // MARK: Brunilda's corner

    /// r, R: the rock of the biome; o: its ore.
    private static func rock(_ s: Tiles.Style) -> [Character: RGBA] {
        Pal.base.merging(["r": s.palette[3], "R": s.palette[4], "o": s.ore]) { $1 }
    }
    private static let heap = ["......rRor........", "....rRorrRorR.....", "...RrorRrrRorRr...", "..rRorRrorRrrRor..", "..RrrorRrrorRrrR.."]
    private static let cartRows = ["kGGGGGGGGGGGGGGGGk", ".kMMMgMMMMMMgMMMk.", ".kMmMgMmMMmMgMmMk.", "..kMMgMMMMMMgMMk..", "..kmmgmmmmmmgmmk..", "...kkkkkkkkkkkk...",
                                   "...kGGk....kGGk...", "...kggk....kggk...", "....kk......kk...."]
    static let cartLoads = heap.count
    /// The mine cart, with `load` rows of rock out of `cartLoads`.
    static func cart(load: Int, _ s: Tiles.Style) -> PixelImage {
        let empty = String(repeating: ".", count: 18)
        return PixelImage(rows: heap.indices.map { $0 >= heap.count - load ? heap[$0] : empty } + cartRows, palette: rock(s))
    }
    /// The lump of rock that flies into the cart.
    static func lump(_ s: Tiles.Style) -> PixelImage { PixelImage(rows: [".RR.", "RorR", "rRrr", ".rr."], palette: rock(s)) }
    /// Chips from the stroke: three moments, then nothing.
    static func chips(_ s: Tiles.Style) -> [PixelImage] {
        [["............", "............", "............", "............", "....R.r.....", "...rRoRr....", "..rRrRrRr..."],
         ["............", "............", "...R....r...", ".....o......", "..r...R..o..", "....r.r.....", "...rR.Rr...."],
         ["..R......o..", "............", "r....R....r.", "............", ".o........R.", "............", "....r..r...."],
         Array(repeating: "............", count: 7)].map { PixelImage(rows: $0, palette: rock(s)) }
    }
    /// A pit prop with its lantern: the wood holds the roof beside the camera.
    static let prop: PixelImage = {
        var c = PixelCanvas(width: 15, height: 34)
        let p = Pal.base, dark = p["m"]!, wood = p["M"]!, light = p["H"]!, iron = p["g"]!
        c.fill(10, 0, 4, 34, dark)
        c.fill(11, 0, 2, 34, wood)
        c.fill(11, 0, 1, 34, light)
        c.fill(0, 3, 15, 3, dark)
        c.fill(0, 3, 15, 1, light)
        c.fill(0, 4, 15, 1, wood)
        for (x, y) in [(9, 6), (8, 7), (12, 14), (12, 24)] { c.plot(x, y, dark) }
        c.fill(4, 6, 1, 3, iron)
        c.blit(PixelImage(rows: ["..ggg..", ".ggggg.", ".gTLTg.", ".gLwLg.", ".gLwLg.", ".gTLTg.", ".ggggg."], palette: p), 1, 9)
        return c.image
    }()
    /// Where the flame is, in the prop.
    static let flame = (x: 4, y: 13)

    @MainActor static func gem(_ g: GemType) -> PixelImage { Sprites.gemIcon(g) }
}
