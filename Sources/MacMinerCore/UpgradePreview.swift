import Foundation

/// What buying an upgrade changes, in concrete units.
public struct UpgradePreview: Sendable, Equatable {
    /// What it measures (e.g. "Damage per hit").
    public let stat: String
    public let before: String
    public let after: String
    /// A tangible consequence (e.g. "Hits per layer: 3 → 2").
    public let note: String?
    /// Relative income increase (pixels/s or gems/s), e.g. 0.25 = +25%.
    public let gain: Double?
    /// What `gain` is measured on.
    public let gainUnit: String?
    /// Next milestone: level and what it brings.
    public let milestoneLevel: Int
    public let milestoneText: String
}

extension GameEngine {
    /// Preview of buying `count` levels of `id`.
    public func preview(_ id: UpgradeID, count: Int = 1) -> UpgradePreview {
        let l = level(id)
        let n = l + max(1, count)
        let ms = Effects.nextMilestone(after: l)
        func f(_ b: Big) -> String { NumberFormat.short(b) }
        func x(_ b: Big) -> String { NumberFormat.multiplier(b) }
        func pct(_ a: Big, _ b: Big) -> Double { a.isZero ? 0 : (b / a).doubleValue - 1 }
        let hp = currentHP
        let drill = Effects.drillMultiplier(level(.drill)) * shardDamageMultiplier * tavernDamageMultiplier * forgeDamageMultiplier

        switch id {
        case .pickaxe:
            let a = Effects.damagePerSwing(pickaxe: l) * drill, b = Effects.damagePerSwing(pickaxe: n) * drill
            let ha = (hp / a).ceiled, hb = (hp / b).ceiled
            let note = ha == hb
                ? "\(f(ha)) \(ha == .one ? "hit" : "hits") per layer at \(state.depth) m"
                : "Hits per layer: \(f(ha)) → \(f(hb))"
            return UpgradePreview(stat: "Damage per hit", before: f(a), after: f(b), note: note,
                                  gain: pct(a, b), gainUnit: "pixels/s", milestoneLevel: ms,
                                  milestoneText: "×2, \(PickaxeTier.at(level: ms).name)")
        case .squad:
            let boost = tavernSwingMultiplier * forgeSwingMultiplier
            let a = Effects.swingsPerSecond(squad: l) * boost, b = Effects.swingsPerSecond(squad: n) * boost
            let joins = Dwarf.crew.filter { $0.joinsAtSquadLevel > l && $0.joinsAtSquadLevel <= n }
            let working = Dwarf.members(squadLevel: l).count
            let note = joins.isEmpty
                ? "\(working) \(working == 1 ? "dwarf" : "dwarves") at work"
                : "\(joins.map { $0.name.split(separator: " ").first.map(String.init) ?? $0.name }.joined(separator: ", ")) \(joins.count == 1 ? "joins" : "join")!"
            return UpgradePreview(stat: "Swings per second", before: NumberFormat.rate(a), after: NumberFormat.rate(b), note: note,
                                  gain: pct(a, b), gainUnit: "pixels/s", milestoneLevel: ms, milestoneText: "×2")
        case .cart:
            let a = Effects.cartMultiplier(l), b = Effects.cartMultiplier(n)
            let pa = pixelsPerSecond, pb = pa * (b / a)
            return UpgradePreview(stat: "Pixels per layer", before: x(a), after: x(b),
                                  note: "Pixels/s: \(NumberFormat.rate(pa)) → \(NumberFormat.rate(pb))",
                                  gain: pct(a, b), gainUnit: "pixels/s", milestoneLevel: ms, milestoneText: "×2")
        case .lantern:
            let lamps = 0.01 * Double(shardLevel(.luckyLamps)) + (isHired(.lamplighter) ? Tavern.lamplighterGemChance : 0) + forgeGemChance
            let a = Balance.gemChance(lanternLevel: l) + lamps, b = Balance.gemChance(lanternLevel: n) + lamps
            let every = { (c: Double) in Int((1 / c).rounded()) }
            return UpgradePreview(stat: "Gems per block", before: NumberFormat.percent(a), after: NumberFormat.percent(b),
                                  note: "One gem every ~\(every(a)) blocks → ~\(every(b))",
                                  gain: b / a - 1, gainUnit: "gems/s", milestoneLevel: n,
                                  milestoneText: "max \(NumberFormat.percent(Balance.baseGemChance + Balance.lanternMaxBonus))")
        case .drill:
            let a = Effects.drillMultiplier(l), b = Effects.drillMultiplier(n)
            return UpgradePreview(stat: "Drill damage", before: x(a), after: x(b),
                                  note: "Boosts the pickaxe on every hit",
                                  gain: pct(a, b), gainUnit: "pixels/s", milestoneLevel: ms, milestoneText: "×2")
        case .dynamite:
            let a = Effects.dynamiteSeconds(l), b = Effects.dynamiteSeconds(n)
            let ma = Effects.dynamiteMultiplier(l), mb = Effects.dynamiteMultiplier(n)
            return UpgradePreview(stat: "Each explosion is worth", before: l == 0 ? "—" : "\(f(a)) s", after: "\(f(b)) s",
                                  note: "of digging, one every \(Int(Balance.dynamiteInterval)) s",
                                  gain: pct(ma, mb), gainUnit: "pixels/s", milestoneLevel: ms, milestoneText: "×2")
        case .geologist:
            let a = Effects.geologistMultiplier(l), b = Effects.geologistMultiplier(n)
            return UpgradePreview(stat: "Gem value", before: x(a), after: x(b),
                                  note: "Plus more rare gems deeper down",
                                  gain: pct(a, b), gainUnit: "gems/s", milestoneLevel: ms, milestoneText: "×2")
        case .elevator:
            let extra = 2 * Double(shardLevel(.longShifts)) + Tavern.bofrikHoursPerLevel * Double(dwarfLevel(3))
            let a = Balance.offlineCap(elevatorLevel: l) / 3600 + extra, b = Balance.offlineCap(elevatorLevel: n) / 3600 + extra
            return UpgradePreview(stat: "Digging while away", before: "\(Int(a)) h", after: "\(Int(b)) h",
                                  note: "The crew keeps digging even with your Mac off", gain: nil, gainUnit: nil,
                                  milestoneLevel: n, milestoneText: "+\(Int(Balance.offlineHoursPerElevator)) h")
        }
    }

    /// The best buy in the given currency: the largest income increase per cost.
    /// Also considers upgrades not yet affordable (to say "save up for this").
    public func bestBuy(in currency: Currency) -> UpgradeID? {
        var best: (UpgradeID, Double)?
        for spec in UpgradeSpec.all where spec.currency == currency {
            guard let score = buyScore(spec.id) else { continue }
            if best == nil || score > best!.1 { best = (spec.id, score) }
        }
        return best?.0
    }

    /// Income increase per cost of the next level of `id` (nil if it adds no income).
    public func buyScore(_ id: UpgradeID) -> Double? {
        guard id != .elevator, isUnlocked(id), let g = preview(id).gain, g > 0 else { return nil }
        let c = cost(id).doubleValue
        guard c > 0, c.isFinite else { return nil }
        return Foundation.log(1 + g) / c
    }
}
