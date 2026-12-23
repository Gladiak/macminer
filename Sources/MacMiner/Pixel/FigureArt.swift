import MacMinerCore

/// The crew without pickaxes: standing, walking, sitting. For the den and the little scenes around the notch.
extension MinerArt {
    enum Stance: Hashable { case stand, walk(Int), sit, stretch }
    enum Held: Hashable { case nothing, mug, sip, gem, book, sausage, pack }

    static let steps = 4
    /// Square, with the figure in the middle: it can be mirrored in place.
    static let figureSize = 44
    static let figureX = 22, figureFloor = 40

    /// `who`: the four dwarves, then Maggra.
    static func figure(_ who: Int, _ stance: Stance = .stand, holding held: Held = .nothing, blink: Bool = false) -> PixelImage {
        let id = who == Den.scout ? 2 : who, big = id == 1, pal = paints[who]
        var c = PixelCanvas(width: figureSize, height: figureSize)
        let X = figureX, Y = figureFloor
        var bob = 0, feet = [(-4, 0), (4, 0)]
        if case let .walk(i) = stance {
            feet = [[(-6, 1), (5, 0)], [(-1, 2), (1, 0)], [(5, 0), (-6, 1)], [(1, 0), (-1, 2)]][i % steps]
            bob = i % 2
        }
        let hip = Y - 6 - bob, top = Y - 23 - bob, sits = stance == .sit
        if held == .pack { backpack(&c, X - 17, hip - 17) }
        for (i, foot) in (sits ? [(5, 0), (9, 0)] : feet).enumerated() {
            let fx = X + foot.0, fy = Y - foot.1, from = X + (i == 0 ? -3 : 3)
            for (color, w) in [(ink, 6), (pal["Q"]!, 4)] {
                if sits { c.line(from, hip, fx, hip, color, w); c.line(fx, hip, fx, fy - 3, color, w) } else { c.line(from, hip, fx, fy - 3, color, w) }
            }
            c.art(fx - 3, fy - 6, [".kkkkk.", "kBBnnnk", "kjgygnk", "knnnBMk", "kjnBBnk", "kkkkkkk"], pal)
        }
        // The far arm goes behind the body, and what it holds in front of the face.
        let shoulder = hip - 5
        let hand: (Int, Int) = stance == .stretch ? (X + 9, Y - 28) : held == .sip ? (X + 9, Y - 13) : held == .nothing || held == .pack ? (X + 7, hip - 1 + bob) : (X + 11, Y - 11)
        c.line(X + 3, shoulder, hand.0, hand.1, ink, 5)
        c.line(X + 3, shoulder, hand.0, hand.1, pal["u"]!, 3)
        if big { c.fill(X - 9, hip - 8, 17, 10, ink); c.fill(X - 8, hip - 7, 15, 8, pal["U"]!) }
        c.art(X - 7, hip - 9, [
            "..kkkkkkkkkkk..", ".kuLLUUUuUUuuk.", "kuULUUnBUUUUuuk", "kUUUunBUUUUuUuk", "kUuunBUuUUuuuuk", "kuunBUuuuuttutk",
            "ktututttuuuuttk", "kjnjjggyYggbbjk", "kbnMbgyjjygbnjk", "kjnbjgYYYYgbnjk", "ktuUuuggggUutuk", ".kkkkkkkkkkkkk.",
        ], pal)
        face(&c, id, X, top, 0, 0, paint: who, blink: blink)
        thing(&c, held, hand.0, hand.1)
        let palm = [".kkk.", "kFFSk", "kSSsk", ".kkk."]
        c.art(hand.0 - 2, hand.1 - 2, palm, pal)
        // The near arm rests on the hip, or goes up.
        let sx = X - 4, w = big ? 5 : 3
        let (ex, ey, nx, ny) = stance == .stretch ? (X - 8, Y - 19, X - 9, Y - 27) : (X - 7, hip - 1, X - 4, hip + 1)
        for (s, up) in [(w + 2, ink), (w, pal["U"]!)] { c.line(sx, shoulder, ex, ey, up, s) }
        for (s, low) in [(w + 2, ink), (w, pal["n"]!)] { c.line(ex, ey, nx, ny, low, s) }
        c.line(sx, shoulder, ex, ey, pal["U"]!, w)
        c.line(sx, shoulder - 1, ex, ey - 1, pal["L"]!)
        if big { c.art(sx - 4, shoulder - 3, ["..kkkkk..", ".kHhhhQk.", "kHhQQQQqk", "khQQQQqqk", "kQyqqqyqk", ".kkkkkkk."], pal) }
        c.art(nx - 2, ny - 2, palm, pal)
        return c.image
    }

    private static func thing(_ c: inout PixelCanvas, _ h: Held, _ x: Int, _ y: Int) {
        switch h {
        case .nothing, .pack: break
        case .mug, .sip: c.art(x - 1, y - 6, [".kkkkk..", "kwNwNwk.", "kYTYYYkk", "kYTYYYyk", "kYTYYykk", ".kkkkk.."], Pal.base)
        case .gem: c.blit(Sprites.gemIcon(.sapphire), x - 3, y - 8)
        case .book: c.art(x - 3, y - 6, [".kkkkkkkk.", "kNNNkNNNNk", "kNggkNggNk", "kNNNkNNNNk", "kNggkNggNk", "krrrrrrrrk", ".kkkkkkkk."], Pal.base)
        case .sausage:
            c.line(x, y, x + 7, y - 4, Pal.base["H"]!)
            c.art(x + 3, y - 8, ["..kkkk..", ".kAttak.", "kAttaak.", ".kkkkk.."], Pal.base)
        }
    }

    /// Maggra's: a bedroll on top, a map tube on the side.
    private static func backpack(_ c: inout PixelCanvas, _ x: Int, _ y: Int) {
        c.art(x, y, [
            "..kkkkkkkk..", ".kuUUuUUUuk.", ".kUuUUuUUUk.", "..kkkkkkkkk.", ".kHHHHHHHHk.", "kHMMMMMMMMhk", "kHMYkkkkYMhk", "kHMMMMMMMMhk",
            "kHMMHHHHMMhk", "kHMhMMMMhMhk", "kHMhMMMMhMhk", "kHMMhhhhMMhk", ".kMMMMMMMhk.", "..kkkkkkkk..",
        ], Pal.base)
    }
}
