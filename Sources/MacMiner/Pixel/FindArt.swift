import MacMinerCore

/// The Museum's finds, 12×12, and their shadows for the cases still empty.
@MainActor
enum FindArt {
    private static let rows: [Find: [String]] = [
        .lostBoot: ["............", "..kkkkkk....", "..kHHHHk....", "..kHhHHk....", "..kHHHHk....", "..kHhHHk....",
                    "..kHHHHkkk..", "..kHHHHHHHk.", ".kkHHHHHHHHk", ".kWWWWWWWWWk", ".kkkkkkkkkkk", "............"],
        .snailShell: ["............", "...kkkkk....", "..kNNNNNk...", ".kNHHHHNNk..", ".kNHNNHNNk..", "kNNHNHHNNHk.",
                      "kNNHNNNNHHk.", "kHNNHHHHHhk.", ".kHNNNNHhhk.", ".kkHHHHhkkk.", "kNNNNNNNNNNk", ".kkkkkkkkkk."],
        .clayPipe: ["..w.........", "...w........", "..w.........", "............", ".kkkk.....kk", "kOyOOk..kkNk",
                    "kNNNNk.kNNk.", "kNNNNkkNNk..", "kNNNNNNNk...", ".kNNNNkk....", "..kkkk......", "............"],
        .rustyKey: ["............", "..kkkk......", ".kaAAak.....", "kaAkkAak....", "kAAkkAAkkkkk", "kAAAAAAAAAAk",
                    "kAAkkAAkkakk", "kaAkkAak.kAk", ".kaAAak..kAk", "..kkkk...kkk", "............", "............"],
        .ammonite: ["............", "...kkkkkk...", "..kPNPNPPk..", ".kNPPPPPNpk.", ".kPPNNPPPPk.", "kNPNppNPPNpk",
                    "kPPNpNNPPPpk", "kNPPNPPPPNpk", ".kPPPPPNPpk.", ".kpNPNPPppk.", "..kpppppkk..", "...kkkkk...."],
        .trilobite: ["....kkkk....", "..kkMMMMkk..", ".kMMMMMMMMk.", ".kMwMMMMwMk.", ".kkmMMMMmkk.", ".kMMmMMmMMk.",
                     "..kmMMMMmk..", "..kMMmmMMk..", "...kmMMmk...", "...kMMMMk...", "....kmmk....", ".....kk....."],
        .dragonTooth: ["............", "..kkkkkkk...", ".kHhHhHhHk..", ".kNNNNNNNk..", ".kNwNNNNyk..", "..kNwNNNyk..",
                       "..kNwNNyk...", "...kNNNyk...", "...kNNyk....", "....kNyk....", "....kNk.....", ".....k......"],
        .fernPrint: ["............", ".kkkkkkkkkk.", "kPPPPPuPPPpk", "kPPuPuPuPPpk", "kPuPuuuPuPpk", "kPPuPuPuPPpk",
                     "kPuPuuuPuPpk", "kPPuPuPuPPpk", "kPPPuuuPPPpk", "kPPPPuPPPPpk", ".kppppppppk.", "..kkkkkkkk.."],
        .amberFly: ["............", "...kkkkkk...", "..kTTYYYyk..", ".kTLYYYYYyk.", ".kTYYkYkYYk.", "kTYYGkkGYYyk",
                    "kYYGGkkGGYyk", "kYYYYkkYYYyk", ".kYYkYYkYyk.", ".kyYYYYYyyk.", "..kyyyyyyk..", "...kkkkkk..."],
        .singingShard: ["......k...w.", ".....kCk..ww", ".....kCk..w.", "....kCwCkww.", "....kCwCkww.", "...kCCwCck..",
                        "...kCwCCck..", "...kCwCCck..", "...kCCCcck..", "..kkCCCckk..", ".kPPkkkkPPk.", ".kkkkkkkkkk."],
        .glassEye: ["............", "...kkkkkk...", "..kwwwwwwk..", ".kwwwwwwwGk.", ".kwwcCCcwGk.", "kwwcCkkCcwGk",
                    "kwwcCkwCcwGk", "kwwwcCCcwwGk", ".kwwwccwwGk.", ".kGwwwwwGGk.", "..kGGGGGGk..", "...kkkkkk..."],
        .frozenDrop: [".....kk.....", ".....kk.....", "....kPPk....", "....kNPk....", "...kPNPPk...", "...kNPPPk...",
                      "..kPNPPPpk..", "..kNPPPPpk..", "..kNPPPPpk..", "..kPPPPppk..", "...kppppk...", "....kkkk...."],
        .fireBeetle: [".k........k.", "..k.kkkk.k..", "...kkkkkk...", "..kROkkORk..", "kkROOkkOORkk", "..ROTkkTOR..",
                      "kkROOkkOORkk", "..RROkkORR..", "k.kRRkkRRk.k", ".k.kRkkRk.k.", "....kkkk....", "............"],
        .charredCoin: ["............", "...kkkkkk...", "..kpppppYk..", ".kppkkkpyyk.", ".kpkppppkyk.", "kppkpNpppkyk",
                       "kppppNNppkyk", "kppppNppppyk", ".kppkkkkpyk.", ".kpppppppyk.", "..kpppppyk..", "...kkkkkk..."],
        .lavaPearl: ["............", "............", ".kkkk..kkkk.", "kPPPPkkPPPPk", "kPNPPPPPPNPk", ".kPPOTTOPPk.",
                     "..kOTwLTOk..", "..kOTLTTOk..", ".kPkOTTOkPk.", "kPPPkOOkPPPk", "kpppppppPppk", ".kkkkkkkkkk."],
        .ironRose: ["....kkkk....", "..kkGGGGkk..", ".kGgGGgGGgk.", ".kGGgGGgGgk.", ".kgGGggGGgk.", "..kgGGGGgk..",
                    "...kkggkk...", ".....kgk.kk.", ".kk..kgkkgk.", ".kgkkkgkgk..", "..kggkgkk...", "....kkk....."],
        .oldCompass: ["............", "...kkkkkk...", "..kYTTTTyk..", ".kYNNNNNNyk.", "kYNNNRNNNNyk", "kTNNRRNNNNyk",
                      "kTNNNkkNNNyk", "kYNNNNGGNNyk", ".kYNNNGNNyk.", "..kYNNNNyk..", "...kyyyyk...", "....kkkk...."],
        .bronzeGear: ["....kkkk....", ".kkkkAAkkkk.", "kAAkAAAAkAAk", "kAAAAAAAAAak", ".kAAAkkAAak.", "kkAAk..kAakk",
                      "kAAAk..kAAak", ".kAAAkkAAak.", "kAAAAAAAAaak", "kAakAAAakaak", ".kkkkaakkkk.", "....kkkk...."],
        .stoneMask: ["............", "..kkkkkkkk..", ".kPNPPPPPpk.", "kPPPPPPPPPpk", "kPkkPPPkkPpk", "kPkwkPkwkPpk",
                     "kPPPPkPPPPpk", "kPPPPkPPPPpk", ".kPPkkkkPpk.", ".kPkNNNNkpk.", "..kPkkkkpk..", "...kkkkkk..."],
        .brokenClock: ["....kkkk....", "..kkHHHHkk..", ".kHNNNNNNhk.", ".kNNNkNNNNk.", "kHNNNkNNNNhk", "kHNNNkNNkNhk",
                       "kHNNNNkkNNhk", ".kNNNNNNNNk.", ".kHNNNNNNhk.", "..kkHHHhkk..", "...kHk.kHk..", "...kk...kk.."],
        .mammothHair: ["............", "....kkkk....", "..kkMMMMk...", ".kMMmMMMMk..", "kMmMMmMMMMk.", "kMMmMMmMmMk.",
                       "kmMMmMMmMMk.", "kMmMMmMMmk..", ".kMmkMmkMk..", ".kmk.kmk.k..", "..k...k.....", "............"],
        .iceFlower: [".....ww.....", "..w..CC..w..", "...CCwwCC...", "...CwCCwC...", ".wCwCwwCwCw.", ".CCwCwwCwCC.",
                     "...CwCCwC...", "...CCwwCC...", "..w..CC..w..", ".....uu.....", "....uuu.....", ".....uu....."],
        .frostBell: [".....kk.....", "....kCCk....", "...kCwCck...", "...kCwCck...", "..kCwCCcck..", "..kCwCCcck..",
                     "..kCCCCcck..", ".kCwCCCCcck.", ".kCCCCCcccck", ".kkkkkkkkkk.", "....kYyk....", ".....kk....."],
        .sleepingFish: ["........w.w.", ".......w.w..", "............", "...kkkkk..kk", "..kCCCCCkkCk", ".kCCwCCCCCck",
                        "kCkkCCwCCck.", "kCCCCCCCccck", ".kccCCCcckck", "..kkccckk.kk", "....kkk.....", "............"],
        .shipNail: ["............", ".kkkk.......", "kaAAak......", "kAAAAk......", ".kAAak......", "..kaAak.....",
                    "...kaAak....", "....kaAak...", ".....kaAak..", "......kaAk..", ".......kkk..", "............"],
        .coralComb: ["............", ".kkkkkkkkkk.", "kRROORROORRk", "kRORROORRORk", "kRRRRRRRRRRk", "kRkRkRkRkRkk",
                     "kRkRkRkRkRk.", "kRkRkRkRkRk.", "kRkRkRkRkRk.", "kRkRk.kRkRk.", ".k.k...k.k..", "............"],
        .messageBottle: [".......kkk..", "......kHHk..", ".....kUHHk..", "....kUUkk...", "..kkUUUk....", ".kUUwNUUk...",
                         "kUwNNNNUk...", "kUUNkNNUk...", "kUUNNNNUk...", ".kUUNNUk....", "..kkkkk.....", "............"],
        .brassHelmet: ["....kkkk....", "..kkYTTYkk..", ".kYTTTTTYyk.", ".kYkkkkkkyk.", "kYkccCCcckyk", "kYkcCwCcckyk",
                       "kYkccCCcckyk", ".kYkkkkkkyk.", ".kYYYYYYyyk.", "kYyYyYyYyyyk", "kyyyyyyyyyyk", ".kkkkkkkkkk."],
    ]

    static let icons: [Find: PixelImage] = rows.mapValues { PixelImage(rows: $0, palette: Pal.base) }
    /// The empty place in the case: the outline of what is missing.
    static let shadows: [Find: PixelImage] = icons.mapValues { icon in
        var s = icon
        for i in s.pixels.indices where s.pixels[i].a > 0 { s.pixels[i] = RGBA(0x45475A) }
        return s
    }

    /// All of them at once, to check the drawings.
    static func sheet() -> PixelImage {
        var c = PixelCanvas(width: 16 * 8 + 4, height: 16 * 7 + 4)
        c.clear(RGBA(0x2A2D3A))
        for (i, f) in Find.allCases.enumerated() {
            c.blit(icons[f]!, i % 4 * 16 + 4, i / 4 * 16 + 4)
            c.blit(shadows[f]!, i % 4 * 16 + 68, i / 4 * 16 + 4)
        }
        return c.image
    }
}
