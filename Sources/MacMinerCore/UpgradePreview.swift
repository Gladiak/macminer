import Foundation

/// Cosa cambia comprando un potenziamento, in unità concrete.
public struct UpgradePreview: Sendable, Equatable {
    /// Cosa misura (es. "Danno a colpo").
    public let stat: String
    public let before: String
    public let after: String
    /// Una conseguenza tangibile (es. "3 colpi per strato → 2").
    public let note: String?
    /// Aumento relativo del reddito (pixel/s o gemme/s), es. 0.25 = +25%.
    public let gain: Double?
    /// Su cosa si misura `gain`.
    public let gainUnit: String?
    /// Prossimo traguardo: livello e cosa porta.
    public let milestoneLevel: Int
    public let milestoneText: String
}

extension GameEngine {
    /// Anteprima dell'acquisto di `count` livelli di `id`.
    public func preview(_ id: UpgradeID, count: Int = 1) -> UpgradePreview {
        let l = level(id)
        let n = l + max(1, count)
        let ms = Effects.nextMilestone(after: l)
        func f(_ b: Big) -> String { NumberFormat.short(b) }
        func x(_ b: Big) -> String { NumberFormat.multiplier(b) }
        func pct(_ a: Big, _ b: Big) -> Double { a.isZero ? 0 : (b / a).doubleValue - 1 }
        let hp = currentHP
        let drill = Effects.drillMultiplier(level(.drill))

        switch id {
        case .pickaxe:
            let a = Effects.damagePerSwing(pickaxe: l) * drill, b = Effects.damagePerSwing(pickaxe: n) * drill
            let ha = (hp / a).ceiled, hb = (hp / b).ceiled
            let note = ha == hb ? "\(f(ha)) colpi per strato a \(state.depth) m" : "Colpi per strato: \(f(ha)) → \(f(hb))"
            return UpgradePreview(stat: "Danno a colpo", before: f(a), after: f(b), note: note,
                                  gain: pct(a, b), gainUnit: "pixel/s", milestoneLevel: ms,
                                  milestoneText: "×2, \(PickaxeTier.at(level: ms).name)")
        case .squad:
            let a = Effects.swingsPerSecond(squad: l), b = Effects.swingsPerSecond(squad: n)
            let joins = Dwarf.crew.filter { $0.joinsAtSquadLevel > l && $0.joinsAtSquadLevel <= n }
            let note = joins.isEmpty
                ? "\(Dwarf.members(squadLevel: l).count) nani al lavoro"
                : "Si unisce \(joins.map { $0.name.split(separator: " ").first.map(String.init) ?? $0.name }.joined(separator: ", "))!"
            return UpgradePreview(stat: "Colpi al secondo", before: NumberFormat.rate(a), after: NumberFormat.rate(b), note: note,
                                  gain: pct(a, b), gainUnit: "pixel/s", milestoneLevel: ms, milestoneText: "×2")
        case .cart:
            let a = Effects.cartMultiplier(l), b = Effects.cartMultiplier(n)
            let pa = pixelsPerSecond, pb = pa * (b / a)
            return UpgradePreview(stat: "Pixel per strato", before: x(a), after: x(b),
                                  note: "Pixel/s: \(NumberFormat.rate(pa)) → \(NumberFormat.rate(pb))",
                                  gain: pct(a, b), gainUnit: "pixel/s", milestoneLevel: ms, milestoneText: "×2")
        case .lantern:
            let a = Balance.gemChance(lanternLevel: l), b = Balance.gemChance(lanternLevel: n)
            let every = { (c: Double) in Int((1 / c).rounded()) }
            return UpgradePreview(stat: "Gemme per blocco", before: NumberFormat.percent(a), after: NumberFormat.percent(b),
                                  note: "Una gemma ogni ~\(every(a)) blocchi → ~\(every(b))",
                                  gain: b / a - 1, gainUnit: "gemme/s", milestoneLevel: n,
                                  milestoneText: "max \(NumberFormat.percent(Balance.baseGemChance + Balance.lanternMaxBonus))")
        case .drill:
            let a = Effects.drillMultiplier(l), b = Effects.drillMultiplier(n)
            return UpgradePreview(stat: "Danno della trivella", before: x(a), after: x(b),
                                  note: "Si somma al piccone a ogni colpo",
                                  gain: pct(a, b), gainUnit: "pixel/s", milestoneLevel: ms, milestoneText: "×2")
        case .dynamite:
            let a = Effects.dynamiteSeconds(l), b = Effects.dynamiteSeconds(n)
            let ma = Effects.dynamiteMultiplier(l), mb = Effects.dynamiteMultiplier(n)
            return UpgradePreview(stat: "Ogni esplosione vale", before: l == 0 ? "—" : "\(f(a)) s", after: "\(f(b)) s",
                                  note: "di scavo, una ogni \(Int(Balance.dynamiteInterval)) s",
                                  gain: pct(ma, mb), gainUnit: "pixel/s", milestoneLevel: ms, milestoneText: "×2")
        case .geologist:
            let a = Effects.geologistMultiplier(l), b = Effects.geologistMultiplier(n)
            return UpgradePreview(stat: "Valore delle gemme", before: x(a), after: x(b),
                                  note: "E più gemme rare in profondità",
                                  gain: pct(a, b), gainUnit: "gemme/s", milestoneLevel: ms, milestoneText: "×2")
        case .elevator:
            let a = Balance.offlineCap(elevatorLevel: l) / 3600, b = Balance.offlineCap(elevatorLevel: n) / 3600
            return UpgradePreview(stat: "Scavo mentre sei via", before: "\(Int(a)) h", after: "\(Int(b)) h",
                                  note: "La squadra lavora anche a Mac spento", gain: nil, gainUnit: nil,
                                  milestoneLevel: n, milestoneText: "+\(Int(Balance.offlineHoursPerElevator)) h")
        }
    }

    /// L'acquisto che conviene di più nella moneta data: il miglior aumento di reddito per costo.
    /// Considera anche quelli non ancora alla portata (per dire "risparmia per questo").
    public func bestBuy(in currency: Currency) -> UpgradeID? {
        var best: (UpgradeID, Double)?
        for spec in UpgradeSpec.all where spec.currency == currency && spec.id != .elevator && isUnlocked(spec.id) {
            guard let g = preview(spec.id).gain, g > 0 else { continue }
            let c = cost(spec.id).doubleValue
            guard c > 0, c.isFinite else { continue }
            let score = Foundation.log(1 + g) / c
            if best == nil || score > best!.1 { best = (spec.id, score) }
        }
        return best?.0
    }
}
