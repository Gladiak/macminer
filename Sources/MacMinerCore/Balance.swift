import Foundation

/// Every balance number in one place.
///
/// Model (simulations and pacing in `workbook.md`, §5):
/// - Two currencies. **Pixels** come from every broken layer and pay for the digging upgrades
///   (Pickaxe, Crew, Minecart, Drill). **Gems** are rare and pay for the special ones
///   (Lantern, Dynamite, Geologist, Elevator); they also come from Guild Contracts.
/// - Each level adds a fixed amount to the effect, and at milestones (`milestoneEvery`) the effect doubles.
/// - An upgrade's cost grows only with **its own** level: steep for the first `steepLevels`
///   levels (early purchases come fast, then thin out), gentler afterwards
///   (no wall in the long run).
/// - A layer's pixels are proportional to its HP: income depends on DPS, not on
///   depth, so going deeper doesn't "break" the economy.
/// - Below 500 m income also compounds with the time spent digging (`Lode`): no wall, at any depth.
public enum Balance {
    /// Levels with steep cost growth.
    public static let steepLevels = 20

    /// Milestones: every this many levels an upgrade's effect doubles (and the pickaxe changes material).
    public static let milestoneEvery = 25

    /// Damage per hit of the wooden pickaxe.
    public static let baseDamage = 5.0

    /// HP of the first layer (2 hits) and growth per meter.
    public static let hpBase = 10.0
    public static let hpGrowth = 1.045

    /// Blocks per layer (width of the dug shaft).
    public static let blocksPerLayer = 3

    /// Gem chance per block: 2% base, up to +18% with the Lantern.
    public static let baseGemChance = 0.02
    public static let lanternMaxBonus = 0.18
    public static let lanternDecay = 0.9

    /// Gem value grows by 1% per meter of depth.
    public static let gemDepthBonusPerMeter = 0.01

    /// Dynamite: one explosion every 30 s.
    public static let dynamiteInterval = 30.0

    /// Manual hit: the larger of one pickaxe hit and 1/4 second of DPS.
    public static let manualHitDPSFraction = 0.25

    /// Offline progress: 8 h base, +2 h per Elevator level.
    public static let offlineBaseHours = 8.0
    public static let offlineHoursPerElevator = 2.0
    /// Below this absence, no "Welcome back" is shown (ten times as long when no layer broke).
    public static let offlineReportThreshold = 60.0

    /// "Gem vein" event.
    public static let veinChanceMultiplier = 3.0
    public static let veinDuration = 30.0
    public static let veinIntervalRange: ClosedRange<Double> = 480...900

    /// Guild Contracts active at the same time.
    public static let activeContracts = 3

    /// Layers broken one by one per tick (with visible gems); beyond this, bulk calculation kicks in.
    public static let maxDiscreteLayersPerTick = 40

    public static func hp(depth: Int) -> Big {
        Big(hpBase) * Big.pow(hpGrowth, Double(depth))
    }

    /// Sum of the HP of layers `depth ..< depth + count` (geometric series).
    public static func hpSum(from depth: Int, count: Int) -> Big {
        guard count > 0 else { return .zero }
        let g = hpGrowth
        return hp(depth: depth) * (Big.pow(g, Double(count)) - .one) / (g - 1)
    }

    /// How many whole layers `damage` breaks, starting from an intact layer at `depth`.
    public static func layersBreakable(damage: Big, from depth: Int) -> Int {
        guard !damage.isZero else { return 0 }
        let x = damage * (hpGrowth - 1) / hp(depth: depth)
        let l = (x + .one).log10
        var n = Int((l / Foundation.log10(hpGrowth)).rounded(.down))
        // Correct for rounding at the edge.
        while n > 0 && hpSum(from: depth, count: n) > damage { n -= 1 }
        return max(0, n)
    }

    public static func gemChance(lanternLevel: Int) -> Double {
        baseGemChance + lanternMaxBonus * (1 - pow(lanternDecay, Double(lanternLevel)))
    }

    /// Depth multiplier for gem value.
    public static func gemDepthFactor(_ depth: Int) -> Double {
        1 + gemDepthBonusPerMeter * Double(depth)
    }

    public static func offlineCap(elevatorLevel: Int) -> Double {
        (offlineBaseHours + offlineHoursPerElevator * Double(elevatorLevel)) * 3600
    }
}
