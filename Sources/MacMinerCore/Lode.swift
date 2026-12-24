import Foundation

/// The lode: below 500 m, the longer a shaft is dug, the richer its rock. It is what keeps the mine endless.
///
/// Rock hardens by 4.5% a meter, forever, while tools bought with a steady income only grow like a power of time: alone, each
/// layer would take longer than the one before (twice as long every 26 m). The lode makes the income compound with the time spent
/// digging, so every crew settles on a steady pace, whatever its strength. Strength decides how deep that pace begins; the
/// Core Shards, how fast it is. Numbers and simulations: workbook §5j.
public enum Lode {
    /// Where the rock begins to pay for the time it takes.
    public static let depth = 500
    /// Growth of the logarithm of the income for an hour of digging, without shards.
    static let perHour = 0.15
    /// The pace grows with this power of the shards ever earned: every doubling makes it 15% faster, at any point of the game.
    static let shardPower = 0.2
    /// Rock the crew already dug in an earlier shaft: the lode is found again this many times as fast.
    static let known = 10.0
    /// What one stretch of digging can add: far more than any absence, but still a number.
    static let most = 10_000.0

    static func pace(shards: Int) -> Double { pow(1 + Double(shards), shardPower) }
}

extension GameEngine {
    /// How much more a layer pays than at the start of the lode.
    public var lodeMultiplier: Big { Big.pow(M_E, state.lode) }
    /// Rock dug before, in an earlier shaft.
    private func isKnown(_ depth: Int) -> Bool { depth < state.bestDepth }
    /// How many times as fast the lode would grow after a Rebirth right now.
    public var lodeGainOnRebirth: Double { Lode.pace(shards: state.lifetimeShards + shardsOnOffer) / Lode.pace(shards: state.lifetimeShards) }
    /// How much faster than in a game without shards the lode grows, in rock never seen before.
    public var lodePace: Double { Lode.pace(shards: shardsWork ? state.lifetimeShards : 0) }

    /// The stakes the Guild drives in rock nobody had seen, on the way from `old` to `new`.
    func driveStakes(from old: Int, to new: Int) {
        guard trial == nil, new >= Stake.first else { return }
        for depth in stride(from: Stake.first, through: new, by: Stake.spacing) where depth > old {
            let shards = Stake.shards(earned: state.lifetimeShards)
            state.shards += shards
            state.lifetimeShards += shards
            emit(.stakeDriven(depth: depth, shards: shards))
        }
    }

    /// The pixels of `count` layers from the current one down, while the lode grows. It is counted in time, not in layers, and
    /// averaged exactly: one long absence and many short ones pay the same.
    func dig(layers count: Int) -> Big {
        var d = state.depth, pixels = Big.zero
        let end = d + count, plain = pixelMultiplier, speed = dps
        while d < end {
            // The pace changes at 500 m and where the known rock ends.
            let stop = [Lode.depth, state.bestDepth].filter { $0 > d }.min().map { min($0, end) } ?? end
            let hp = layersHP(from: d, to: stop)
            var rich = lodeMultiplier
            if trial == nil, d >= Lode.depth, !speed.isZero {
                let grown = min(Lode.most, (hp / speed).doubleValue * Lode.perHour / 3600 * lodePace * (isKnown(d) ? Lode.known : 1))
                state.lode += grown
                // expm1: the difference of two nearly equal numbers would lose its digits.
                if grown > 0 { rich = grown < 50 ? rich * (expm1(grown) / grown) : lodeMultiplier / grown }
            }
            pixels += hp * plain * rich
            d = stop
        }
        return pixels
    }
}

/// Below the last relic there is still something ahead: at every biome border from 2,250 m the Guild drives a stake, once, and pays
/// a few Core Shards for it. It keeps the shards growing for whoever never does a Rebirth, too.
public enum Stake {
    static let first = 2250, spacing = 250
    /// Few on purpose: shards also set the pace of the lode, and the big ones come from a Rebirth.
    static func shards(earned: Int) -> Int { 3 + earned / 100 }
}
