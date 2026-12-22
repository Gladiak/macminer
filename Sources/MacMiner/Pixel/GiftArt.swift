import MacMinerCore

/// Icons of the guardians' gifts and of the crew orders, 12×12 like the shop icons.
@MainActor
enum GiftArt {
    private static let rows: [Gift: [String]] = [
        .powderKeg: ["........T...", ".......TwT..", "....kkkkT...", "..kkhhhhkk..", ".kHHHHHHHhk.", ".kggggggggk.",
                     ".kHTHHHHHhk.", ".kHTHHHHHhk.", ".kHHHHHHHhk.", ".kggggggggk.", "..khhhhhhk..", "...kkkkkk..."],
        .trophyWall: [".kk......kk.", "kNk......kNk", "kNNk.kk.kNNk", ".kNNkGGkNNk.", "..kkGwGGkk..", "...kGGGgk...",
                      "..kHHHHHHk..", ".kHHTTTTHhk.", ".kHHTyyTHhk.", ".khHHTTHhhk.", "..kkhhhhkk..", "....kkkk...."],
        .goldenRubble: ["............", "......w.....", ".....kkk....", "....kTLYk.w.", "...kTYYYyk..", "..kkYYyyakk.",
                        ".kTLkkkkkTYk", "kTYYYykTLYyk", "kYYYyykYYYyk", "kYYyyakYyyak", ".kkkkkkkkkk.", "............"],
        .deepVeins: ["............", ".kkkkkkkkkk.", "kPPPPPcPPPpk", "kPPPPcCcPPpk", "kPPPcCwCcPpk", "kPPPPcCcPPpk",
                     "kPcPPPcPPPpk", "kcCcPcCcPPpk", "kCwCcCwCcPpk", "kcCcPcCcPPpk", "kppcpppppppk", ".kkkkkkkkkk."],
        .strongBrew: ["...w..w.....", "..kkkkkkk...", ".kwwwNwwwk..", ".kNwwwwNwk..", ".kOtOOOOtkkk", ".kOtOrrOtk.k",
                      ".kOtrwwrtk.k", ".kOtOrrOtk.k", ".kOtOOOOtkkk", ".kOtOOOOtk..", ".ktttttttk..", "..kkkkkkk..."],
        .spoils: ["............", "....kCkrk...", "...kCwkrwk..", "....kkhkk...", "...kHTTHk...", "...kkHHkk...",
                  "..kHHHHHhk..", ".kHNHHHHHhk.", ".kHNHHHHHhk.", ".kHHHHHHhhk.", "..khhhhhhk..", "...kkkkkk..."],
        .haggler: ["............", ".kkkkkkkk...", "kRRRRRRRRk..", "kRkkRRRRRRk.", "kRkwkRRRRRRk", "kRRkkwRwRRRk",
                   "kRRRRRwRRRRk", "kRRRRwRwRRk.", "kRRRRRRRRk..", ".kkkkkkkk...", "............", "............"],
        .loadedDice: ["............", "..kkkkkkkk..", ".kNNNNNNNNk.", ".kNrNNNNrNk.", ".kNNNNNNNNk.", ".kNNNrrNNNk.",
                      ".kNNNrrNNNk.", ".kNNNNNNNNk.", ".kNrNNNNrNk.", ".kNNNNNNNNk.", "..kkkkkkkk..", "............"],
        .overtime: ["....kkkk....", "..kkyyyykk..", ".kyNNkkNNyk.", ".kNNNkkNNNk.", "kyNNNkkNNNyk", "kyNNNkkkkNyk",
                    "kyNNNNkkkNyk", "kyNNNNNNNNyk", ".kNNNNNNNNk.", ".kyNNNNNNyk.", "..kkyyyykk..", "....kkkk...."],
        .heavyHands: ["............", "...kkkkkk...", "..kSkSkSkk..", ".kSSkSkSkSk.", ".kSSkSkSkSk.", ".kSSSSSSSSk.",
                      ".kSkkkSSSsk.", ".kSSSSkSSsk.", "..kSSSSSsk..", "..kgggggpk..", "..kGGGGGgk..", "..kkkkkkkk.."],
        .cursedPick: ["............", "....rRRr....", "..rRRRRRRr..", ".rRr.hH.rRr.", ".r...hH...r.", ".....hH.....",
                      "..r..hH.....", ".....hH..r..", ".....hH.....", "...r.hH.....", ".....hh.....", "............"],
        .glassHammer: ["............", ".kkkkkkkkk..", "kCwCCCwCCck.", "kwCCCwCCCck.", "kcCCkCCcCck.", ".kkkkHhkkk..",
                       "....kHhk....", "....kHhk....", "....kHhk....", "....kHhk....", "....kHhk....", ".....kk....."],
        .drillSergeant: [".kkkkkkkkkk.", "kRRRRRRRRRRk", "kRRRRYYRRRRk", "kRRRYYYYRRRk", "kRRYYRRYYRRk", "kRYYRRRRYYRk",
                         "kRYRRYYRRYRk", "kRRRYYYYRRRk", "kRRYYRRYYRRk", "kRYYRRRRYYRk", ".kRRRRRRRRk.", "..kkkkkkkk.."],
        .snowball: ["............", "....kkkk....", "..kkwwwwkk..", ".kwwwwwwGk..", ".kwwwwwwGGk.", "kwwwwwwwGGk.",
                    "kwwwwwwGGGk.", "kGwwwwGGGgk.", ".kGGGGGGgk..", "..kkGGggkk.w", "w...kkkk..w.", "............"],
        .bothRoads: [".....kk.....", "....kHhk....", ".kkkkkkkkk..", "kNNNNNNNNNk.", ".kkkkkkkkk..", "....kHhk....",
                     "..kkkkkkkkk.", ".kNNNNNNNNNk", "..kkkkkkkkk.", "....kHhk....", "....kHhk....", "...kkkkkk..."],
    ]

    static let icons: [Gift: PixelImage] = {
        var all = rows.mapValues { PixelImage(rows: $0, palette: Pal.base) }
        all[.oldMaps] = Sprites.mapIcon
        return all
    }()

    static func icon(_ o: CrewOrder) -> PixelImage {
        switch o {
        case .steady: Sprites.mugIcon
        case .dig: Sprites.shopIcons[.pickaxe]!
        case .haul: Sprites.shopIcons[.cart]!
        case .prospect: Sprites.shopIcons[.lantern]!
        }
    }

    /// All of them at once, to check the drawings.
    static func sheet() -> PixelImage {
        var c = PixelCanvas(width: 16 * 8 + 4, height: 16 * 3 + 4)
        c.clear(RGBA(0x2A2D3A))
        for (i, g) in Gift.allCases.enumerated() { c.blit(icons[g]!, i % 8 * 16 + 4, i / 8 * 16 + 4) }
        for (i, o) in CrewOrder.allCases.enumerated() { c.blit(icon(o), i * 16 + 4, 36) }
        return c.image
    }
}
