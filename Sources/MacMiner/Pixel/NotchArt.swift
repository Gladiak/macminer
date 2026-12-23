import MacMinerCore

/// The small things around the notch: what Pip has next to it, and Brunilda's corner of the mine.
enum NotchArt {
    /// A parcel with a bow: rare gems to collect.
    static let pack = PixelImage(rows: ["..kkk.kkk..", ".kYYkkkYYk.", "..kYYkYYk..", "kkkkkYkkkkk", "kHHHHYHHHHk", "kHHHHYHHHhk", "kYYYYYYYYyk", "kHHHHYHHHhk", "kHHHHYHHhhk", "kkkkkkkkkkk"],
                                 palette: Pal.base)
    /// A sign with a question mark: a choice only you can make.
    static let question = PixelImage(rows: ["kkkkkkkkkkk", "kNNNkkkNNNk", "kNNkNNNkNNk", "kNNNNNNkNNk", "kNNNNkkNNNk", "kNNNNkNNNNk", "kNNNNNNNNNk", "kNNNNkNNNNk", "kkkkkkkkkkk",
                                            "....kHk....", "....kHk....", "....kHk....", "....kkk...."], palette: Pal.base)
    /// The sheet of the day, and somebody with a story.
    static let sheet = PixelImage(rows: ["kkkkkkkkkkk", "kNNNNNNNNNk", "kNppNNNppNk", "kNpNppNpNNk", "kNNpNNpNNNk", "kNNNppNNNNk", "kNNNNNNNNNk", "kNpppppppNk", "kNNNNNNNNNk", "kNppppNNNNk", "kNNNNNNNNNk", "kkkkkkkkkkk"], palette: Pal.base)
    static let story = PixelImage(rows: [".kkkkkkkkk.", "kNNNNNNNNNk", "kNNNNNNNNNk", "kNkkNkNkkNk", "kNNNNNNNNNk", "kNNNNNNNNNk", ".kkNNkkkkk.", "..kNk......", "...k......."], palette: Pal.base)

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
    // MARK: Lanterns

    /// A lantern with its oil, `level` 0...`oilSteps`; without a flame it is only waiting. The oil is the timer of a work shift.
    static func lantern(level: Int, lit: Bool, small: Bool = false) -> PixelImage {
        let inside = small ? 3 : 5, tall = small ? 6 : 9, w = inside + 4
        var c = PixelCanvas(width: w, height: tall + 6)
        let p = Pal.base, iron = p["g"]!, bright = p["G"]!
        c.fill(w / 2 - 1, 0, 3, 1, iron); c.plot(w / 2 - 1, 1, iron); c.plot(w / 2 + 1, 1, iron)
        c.fill(1, 2, w - 2, 2, iron); c.fill(1, 2, w - 2, 1, bright)
        c.fill(0, tall + 4, w, 2, iron); c.fill(0, tall + 4, w, 1, bright)
        c.fill(1, 4, 1, tall, iron); c.fill(w - 2, 4, 1, tall, iron)
        c.fill(2, 4, inside, tall, RGBA(lit ? 0x4A3320 : 0x20242F))
        c.plot(2, 5, RGBA(0x8D96A8))
        let oil = roundInt(Double(level) / Double(oilSteps) * Double(tall - 3)), top = 4 + tall - oil
        if oil > 0 { c.fill(2, top, inside, oil, p["t"]!); c.fill(2, top, inside, 1, p["Y"]!) }
        if lit {
            let x = 2 + inside / 2
            c.fill(x, top - 3, 1, 3, p["T"]!); c.plot(x, top - 1, p["w"]!)
            if !small { c.fill(x - 1, top - 2, 3, 2, p["T"]!); c.plot(x, top - 2, p["w"]!); c.plot(x, top - 1, p["w"]!) }
        }
        return c.image
    }
    static let oilSteps = 12

    /// A pit prop: the wood holds the roof beside the camera, with a hook for the lantern.
    static let prop: PixelImage = {
        var c = PixelCanvas(width: 15, height: 34)
        let p = Pal.base, dark = p["m"]!, wood = p["M"]!, light = p["H"]!
        c.fill(10, 0, 4, 34, dark)
        c.fill(11, 0, 2, 34, wood)
        c.fill(11, 0, 1, 34, light)
        c.fill(0, 3, 15, 3, dark)
        c.fill(0, 3, 15, 1, light)
        c.fill(0, 4, 15, 1, wood)
        for (x, y) in [(9, 6), (8, 7), (12, 14), (12, 24)] { c.plot(x, y, dark) }
        return c.image
    }()
    /// The lantern's place under the hook, and its flame.
    static let hook = (x: 0, y: 6), flame = (x: 4, y: 14)

    @MainActor static func gem(_ g: GemType) -> PixelImage { Sprites.gemIcon(g) }
}
