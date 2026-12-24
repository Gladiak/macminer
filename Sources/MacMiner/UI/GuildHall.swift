import SwiftUI
import MacMinerCore

enum HallPart: String, CaseIterable, Identifiable {
    case rebirth, feats, shafts
    var id: String { rawValue }
}

/// The Guild Hall: the Rebirth, the feats with their ranks, the special shafts.
struct GuildHallView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Segmented(options: HallPart.allCases, selection: $model.hallPart, compact: true) {
                    switch $0 {
                    case .rebirth: "Rebirth"
                    case .feats: "Feats and ranks"
                    case .shafts: "Special shafts"
                    }
                }
                Spacer(minLength: 4)
                Text(note).font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.muted).lineLimit(1)
            }
            .frame(height: 22)
            switch model.hallPart {
            case .rebirth: RebirthPart(model: model)
            case .feats: FeatsPart(model: model)
            case .shafts: ShaftsPart(model: model)
            }
        }
        .padding(.horizontal, Space.edge).padding(.bottom, 8)
    }

    private var note: String {
        let e = model.engine
        return switch model.hallPart {
        case .rebirth: "Shaft \(e.state.rebirths + 1)" + (e.areOathsOpen ? " · \(e.sealsEarned)/\(Oath.allCases.count * Oath.maxSeals) seals" : "")
        case .feats: "\(e.starsEarned) of \(Feat.allCases.count * Feat.stars) stars"
        case .shafts: "\(e.medalsEarned) of \(Trial.allCases.count * Trial.medals) medals"
        }
    }
}

// MARK: - Rebirth

private struct RebirthPart: View {
    @Bindable var model: AppModel

    var body: some View {
        let e = model.engine, s = e.state
        VStack(alignment: .leading, spacing: 7) {
            VStack(alignment: .leading, spacing: 5) {
                if e.canRebirth {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: "rhombus.fill").foregroundStyle(Theme.bronze)
                        Text("+\(e.shardsOnOffer) Core Shards").font(.system(size: 18, weight: .bold, design: .rounded))
                        Spacer()
                        Text("next in \(e.metersToNextShard) m").font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                    if s.oath == nil {
                        Text("+\(Int(Rebirth.passivePerShard * 100) * e.shardsOnOffer)% pixels and gems, a lode \(NumberFormat.multiplier(Big(e.lodeGainOnRebirth))) as fast, and shards for the tree.")
                            .font(.system(size: 10)).foregroundStyle(Theme.brass).lineLimit(1).minimumScaleFactor(0.85)
                    }
                } else {
                    HStack {
                        Text(e.trial == nil ? "This run" : "The real shaft waits for this one to end").font(.system(size: 11, weight: .semibold))
                        Spacer()
                        Text("\(s.maxDepth) / \(Rebirth.minDepth) m").font(.system(size: 11, weight: .bold).monospacedDigit())
                    }
                    ProgressBar(fraction: Double(s.maxDepth) / Double(Rebirth.minDepth))
                    if s.oath == nil {
                        Text("At \(Rebirth.minDepth) m the Rebirth gives \(Rebirth.shards(forDepth: Rebirth.minDepth)) Core Shards; deeper gives more.")
                            .font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                }
                if let o = s.oath {
                    HStack(spacing: 6) {
                        Text(o.name).font(.system(size: 10.5, weight: .bold)).foregroundStyle(Theme.brass).fixedSize()
                        Text("\(o.rule) until \(o.goal(seals: e.seals(o))) m: +\(o.prize(seals: e.seals(o))) shards")
                            .font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 2)
                        Button("Break it") { e.breakOath(); model.save() }.buttonStyle(PlateButtonStyle(compact: true))
                            .help("Goes on without the oath. Only its prize is lost.")
                    }
                }
            }
            .modifier(GroupPlate())
            // The next shaft needs the room more than the numbers of this one.
            .fixedSize(horizontal: false, vertical: e.areMinesOpen)

            if e.areOathsOpen || e.areMinesOpen {
                NextShaft(model: model).modifier(GroupPlate())
            } else {
                HStack(alignment: .top, spacing: 10) {
                    list("Resets", ["Depth and this run's record", "Pixels and gems", "Upgrades and contracts"])
                    list("Stays", ["Core Shards and the tree", "Gems for the Forge, finds", "Trades, ranks, records"])
                }
                .modifier(GroupPlate())
            }

            Button { model.rebirth() } label: {
                Text(e.canRebirth ? "Rebirth…" : "Rebirth from \(Rebirth.minDepth) m")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, minHeight: 30)
                    .foregroundStyle(e.canRebirth ? Theme.onAccent : Theme.muted)
                    .background {
                        RoundedRectangle(cornerRadius: 7).fill(e.canRebirth ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.raised))
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(e.canRebirth ? Theme.plateEdge : Theme.line))
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .disabled(!e.canRebirth)
        }
    }

    private func list(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.gold)
            ForEach(items, id: \.self) { Text("· " + $0).font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Where the next shaft opens and under which oath.
private struct NextShaft: View {
    @Bindable var model: AppModel

    var body: some View {
        let e = model.engine
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Next shaft").font(.system(size: 11, weight: .bold))
                Spacer(minLength: 4)
                if e.areMinesOpen {
                    Segmented(options: Mine.allCases, selection: $model.nextMine, compact: true) { $0.name }
                } else {
                    Text("other mountains from \(Mine.depth) m").font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
            }
            .frame(height: 20)
            if e.areMinesOpen {
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.nextMine.rule).foregroundStyle(model.nextMine == .old ? Theme.muted : Theme.brass)
                    Text((model.nextMine == .old ? "Core Shards as usual" : "Core Shards ×\(Mine.elsewhere.formatted(.number.locale(Locale(identifier: "en_US"))))")
                         + (e.deepest(in: model.nextMine) > 0 ? " · best \(e.deepest(in: model.nextMine)) m" : " · nobody has dug there yet")).foregroundStyle(Theme.muted)
                }
                .font(.system(size: 10)).lineLimit(1).minimumScaleFactor(0.85)
            }
            if e.areOathsOpen { OathPicker(model: model) }
        }
    }
}

// MARK: - Feats and ranks

private struct FeatsPart: View {
    let model: AppModel
    @State private var chosen: Feat?

    /// The feat closest to its next star, when none was picked.
    private func closest(_ e: GameEngine) -> Feat {
        Feat.allCases.filter { e.stars($0) < Feat.stars }.max { progress($0, e) < progress($1, e) } ?? .depth
    }

    private func progress(_ f: Feat, _ e: GameEngine) -> Double {
        let n = e.stars(f)
        guard n < Feat.stars else { return 1 }
        let from = n == 0 ? 0 : f.goals[n - 1]
        return Double(e.count(f) - from) / Double(f.goals[n] - from)
    }

    var body: some View {
        let e = model.engine, r = e.rank, next = GuildRank(rawValue: r.rawValue + 1), shown = chosen ?? closest(e)
        VStack(spacing: Space.gap) {
            VStack(spacing: 3) {
                HStack(spacing: 6) {
                    Text(r.title).font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Theme.brass)
                    if r.rawValue > 0 {
                        Text("contracts +\(Int((GuildRank.contractBonus * Double(r.rawValue) * 100).rounded()))%").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Theme.green)
                    }
                    Spacer(minLength: 4)
                    Text(next.map { "\($0.stars - e.starsEarned) stars to \($0.title)" } ?? "No rank above this one. They checked.")
                        .font(.system(size: 9.5)).foregroundStyle(Theme.muted)
                }
                if let next { ProgressBar(fraction: Double(e.starsEarned - r.stars) / Double(next.stars - r.stars)) }
                // One look for the pickaxes with every rank.
                HStack(spacing: 2) {
                    Text("Pickaxes").font(.system(size: 9.5)).foregroundStyle(Theme.muted)
                    Spacer(minLength: 4)
                    ForEach(PickaxeLook.allCases) { l in look(l) }
                }
            }
            .lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
            VStack(spacing: 3) {
                ForEach(Array(stride(from: 0, to: Feat.allCases.count, by: 2)), id: \.self) { i in
                    HStack(spacing: Space.gap) { ForEach(Feat.allCases[i..<i + 2]) { row($0, on: $0 == shown) } }
                }
            }
            HStack(spacing: 4) {
                Text(shown.name).fontWeight(.bold)
                Text(detail(shown, e)).foregroundStyle(Theme.muted).monospacedDigit()
                Spacer(minLength: 0)
            }
            .font(.system(size: 10)).lineLimit(1).padding(.horizontal, 4).frame(height: 14)
        }
    }

    private func detail(_ f: Feat, _ e: GameEngine) -> String {
        let n = e.stars(f), c = e.count(f).formatted(.number.locale(Locale(identifier: "en_US")))
        return n == Feat.stars ? "\(c) \(f.unit), all five stars" : "\(c) of \(f.goals[n].formatted(.number.locale(Locale(identifier: "en_US")))) \(f.unit)"
    }

    private func row(_ f: Feat, on: Bool) -> some View {
        let e = model.engine, n = e.stars(f)
        return Button { chosen = f } label: {
            HStack(spacing: 4) {
                Text(f.name).font(.system(size: 10, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 2)
                HStack(spacing: 1) {
                    ForEach(0..<Feat.stars, id: \.self) { i in
                        Image(systemName: i < n ? "star.fill" : "star").font(.system(size: 7)).foregroundStyle(i < n ? Theme.brass : Theme.iron)
                    }
                }
            }
            .padding(.horizontal, 7).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(alignment: .leading) {
                GeometryReader { g in Theme.bronze.opacity(0.18).frame(width: g.size.width * min(1, max(0, progress(f, e)))) }
            }
            .background(on ? Theme.line : Theme.bg)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(f.name): \(n) of \(Feat.stars) stars, \(detail(f, e))")
    }

    private func look(_ l: PickaxeLook) -> some View {
        let e = model.engine, can = e.canCarry(l), on = e.state.late.look == l
        return Button { e.carry(l); model.save() } label: {
            PixelIcon(image: Sprites.pickaxe(l), scale: 1.4)
                .saturation(can ? 1 : 0).opacity(can ? 1 : 0.3)
                .frame(width: 30, height: 22)
                .background(on ? Theme.iron : .clear, in: RoundedRectangle(cornerRadius: 5))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle()).disabled(!can)
        .help(can ? "\(l.name) pickaxes" : "\(l.name) pickaxes, from \(l.rank.title)")
        .accessibilityLabel(can ? "\(l.name) pickaxes" : "\(l.name) pickaxes, from the rank of \(l.rank.title)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

// MARK: - Special shafts

private struct ShaftsPart: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        if !e.areTrialsOpen {
            VStack(spacing: 8) {
                PixelIcon(image: Sprites.medal, scale: 4).saturation(0.2).opacity(0.7)
                Text("Odd jobs, for crews with a name").font(.system(size: 13, weight: .bold))
                Text("From \(Trial.depth) m the Guild lends you old shafts with strange rules: an hour of digging from the grass, a record of their own, medals worth Core Shards.")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12).frame(maxHeight: .infinity)
        } else {
            VStack(spacing: Space.gap) {
                Text("An hour from the grass, under an odd rule. The real shaft keeps digging meanwhile, and the hour counts even with your Mac off.")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                ForEach(Trial.allCases) { row($0) }
            }
        }
    }

    private func row(_ t: Trial) -> some View {
        let e = model.engine, n = e.medals(t), on = e.trial == t
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(t.name).font(.system(size: 11.5, weight: .bold))
                    HStack(spacing: 2) {
                        ForEach(0..<Trial.medals, id: \.self) { i in
                            Circle().fill(i < n ? Theme.brass : Theme.line).frame(width: 6, height: 6)
                        }
                    }
                }
                Text(t.rule).font(.system(size: 10)).foregroundStyle(Theme.text.opacity(0.85))
                Text((e.best(t) > 0 ? "Record \(e.best(t)) m" : "No record yet")
                     + (n < Trial.medals ? " · medal at \(t.goals[n]) m, +\(e.prize(t)) shards" : " · all the medals"))
                    .font(.system(size: 9.5).monospacedDigit()).foregroundStyle(Theme.muted)
            }
            .lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            if on {
                Button("Stop here") { model.endTrial() }.buttonStyle(PlateButtonStyle())
            } else {
                Button("Go down") { model.start(t) }.buttonStyle(PlateButtonStyle(kind: e.trial == nil ? .primary : .secondary))
                    .disabled(e.trial != nil).opacity(e.trial == nil ? 1 : 0.4)
                    .accessibilityLabel("Start \(t.name)")
            }
        }
        .padding(.horizontal, Space.inset).frame(maxHeight: .infinity)
        .background(Theme.raised.opacity(on ? 0.9 : 0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}
