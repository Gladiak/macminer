import SwiftUI
import MacMinerCore

/// The Village tab: one card per building; a card opens its panel, with a way back. Nothing scrolls.
/// Tavern and Forge will join the Guild Hall here (workbook §5b).
struct VillageView: View {
    let model: AppModel
    @State private var page: Page?

    enum Page: String { case guildHall, shards, records }

    init(model: AppModel, initialPage: Page? = nil) {
        self.model = model
        _page = State(initialValue: initialPage)
    }

    var body: some View {
        switch page {
        case .guildHall: VillagePanel(title: "Guild Hall", back: back) { GuildHallView(model: model) }
        case .shards: VillagePanel(title: "Core Shards", back: back) { ShardTreeView(model: model) }
        case .records: VillagePanel(title: "Records", back: back) { RecordsView(model: model) }
        case nil: cards
        }
    }

    private func back() { page = nil }

    private var cards: some View {
        let e = model.engine
        let s = e.state
        return VStack(spacing: 6) {
            VillageCard(symbol: "building.columns.fill", title: "Guild Hall",
                        status: e.canRebirth ? "Rebirth ready: +\(e.shardsOnOffer) Core Shards"
                                             : "Rebirth from \(Rebirth.minDepth) m · this run \(s.maxDepth) m",
                        highlight: e.canRebirth) { page = .guildHall }
            VillageCard(symbol: "rhombus.fill", title: "Core Shards",
                        status: s.lifetimeShards == 0 ? "Earned with your first Rebirth"
                                                      : "\(s.shards) to spend · +\(Int(Rebirth.passivePerShard * 100) * s.lifetimeShards)% pixels and gems",
                        highlight: ShardNode.allCases.contains { e.canBuy($0) }) { page = .shards }
            VillageCard(symbol: "book.closed.fill", title: "Records",
                        status: "Deepest \(s.deepestEver) m · \(s.rebirths) \(s.rebirths == 1 ? "Rebirth" : "Rebirths") · the crew and the gems",
                        highlight: false) { page = .records }
        }
        .padding(10)
    }
}

/// A building of the Village, as a full-width card.
private struct VillageCard: View {
    let symbol: String
    let title: String
    let status: String
    let highlight: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.bronze)
                    .frame(width: 38, height: 38)
                    .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(highlight ? Theme.bronze : Theme.line, lineWidth: highlight ? 1.5 : 1))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 13, weight: .bold))
                    Text(status).font(.system(size: 10)).foregroundStyle(highlight ? Theme.brass : Theme.muted).lineLimit(1)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Theme.raised.opacity(0.5), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(highlight ? Theme.bronze.opacity(0.8) : Theme.line.opacity(0.6)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A Village panel: title bar with the way back, then the building's content.
private struct VillagePanel<Content: View>: View {
    let title: String
    let back: () -> Void
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button(action: back) {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left").font(.system(size: 10, weight: .bold))
                        Text("Village").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Theme.bronze)
                    .padding(.horizontal, 6).padding(.vertical, 3)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Text(title).font(.system(size: 12, weight: .bold))
                Spacer()
            }
            .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 4)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}

// MARK: - Guild Hall

struct GuildHallView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        let s = e.state
        VStack(alignment: .leading, spacing: 9) {
            Text("End the run to open a new shaft. The crew starts again from the surface, stronger for good.")
                .font(.system(size: 10)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)

            if e.canRebirth {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "rhombus.fill").foregroundStyle(Theme.bronze)
                    Text("+\(e.shardsOnOffer) Core Shards").font(.system(size: 18, weight: .bold, design: .rounded))
                    Spacer()
                    Text("next in \(e.metersToNextShard) m").font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
                Text("+\(Int(Rebirth.passivePerShard * 100) * e.shardsOnOffer)% pixels and gems for good, plus shards to spend on the tree.")
                    .font(.system(size: 10)).foregroundStyle(Theme.brass).fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("This run").font(.system(size: 11, weight: .semibold))
                        Spacer()
                        Text("\(s.maxDepth) / \(Rebirth.minDepth) m").font(.system(size: 11, weight: .bold).monospacedDigit())
                    }
                    ProgressBar(fraction: Double(s.maxDepth) / Double(Rebirth.minDepth))
                    Text("At \(Rebirth.minDepth) m the Rebirth gives \(Rebirth.shards(forDepth: Rebirth.minDepth)) Core Shards; deeper gives more.")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
            }

            HStack(alignment: .top, spacing: 10) {
                list("Resets", ["Depth and this run's record", "Pixels and gems", "Upgrades and contracts"])
                list("Stays", ["Core Shards and the tree", "Gem collection, records", "Settings"])
            }

            Spacer(minLength: 0)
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
            .buttonStyle(.plain)
            .disabled(!e.canRebirth)
        }
        .padding(.horizontal, 12).padding(.bottom, 10)
    }

    private func list(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.gold)
            ForEach(items, id: \.self) { Text("· " + $0).font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ProgressBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.bg)
                Capsule().fill(Theme.barFill).frame(width: max(5, g.size.width * min(1, max(0, fraction))))
            }
        }
        .frame(height: 6)
    }
}

// MARK: - Core Shards

struct ShardTreeView: View {
    let model: AppModel

    var body: some View {
        let s = model.engine.state
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                Text("Lifetime \(s.lifetimeShards): +\(Int(Rebirth.passivePerShard * 100) * s.lifetimeShards)% pixels and gems")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted)
                Spacer()
                Image(systemName: "rhombus.fill").font(.system(size: 9)).foregroundStyle(Theme.bronze)
                Text("\(s.shards) to spend").font(.system(size: 10, weight: .bold).monospacedDigit())
            }
            .padding(.horizontal, 4).padding(.bottom, 2)
            ForEach(ShardNode.allCases) { node in
                ShardRow(model: model, node: node)
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(.horizontal, 8).padding(.bottom, 6)
    }
}

private struct ShardRow: View {
    let model: AppModel
    let node: ShardNode

    var body: some View {
        let e = model.engine
        let l = e.shardLevel(node)
        let maxed = node.isMaxed(level: l)
        let can = e.canBuy(node)
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(node.name).font(.system(size: 11, weight: .bold))
                    Text(node.maxLevel.map { "\(l)/\($0)" } ?? "\(l)")
                        .font(.system(size: 9, weight: .bold).monospacedDigit()).foregroundStyle(Theme.copper)
                }
                Text(maxed ? node.effect(level: l) : "\(node.effect(level: l)) → \(node.effect(level: l + 1))")
                    .font(.system(size: 9)).foregroundStyle(Theme.muted).lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 4)
            Button { model.buyShard(node) } label: {
                HStack(spacing: 3) {
                    if !maxed { Image(systemName: "rhombus.fill").font(.system(size: 8)) }
                    Text(maxed ? "Max" : "\(node.cost(level: l))").font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                }
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(minWidth: 50, minHeight: 20)
                .foregroundStyle(can ? Theme.onAccent : Theme.muted)
                .background {
                    RoundedRectangle(cornerRadius: 6).fill(can ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.raised))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(can ? Theme.plateEdge : Theme.line))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!can)
            .accessibilityLabel(maxed ? "\(node.name), maxed" : "Buy \(node.name) for \(node.cost(level: l)) Core Shards")
        }
        .padding(.horizontal, 7)
        .frame(maxHeight: .infinity)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}

// MARK: - Records

/// Statistics, the crew and the gem collection (formerly the Crew tab).
struct RecordsView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        let s = e.state
        VStack(alignment: .leading, spacing: 7) {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 3) {
                pair("Deepest", "\(s.deepestEver) m", "This run", "\(s.maxDepth) m")
                pair("Rebirths", "\(s.rebirths)", "Lifetime shards", "\(s.lifetimeShards)")
                pair("Total pixels", NumberFormat.short(s.totalPixels), "Total gems", NumberFormat.short(s.totalGems))
                pair("Layers dug", "\(s.layersBroken)", "Manual hits", "\(s.manualHits)")
                pair("Play time", NumberFormat.duration(s.playTime), "Gems/s (est.)", NumberFormat.rate(e.expectedGemsPerSecond))
            }
            .font(.system(size: 10))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                ForEach(Dwarf.crew) { d in
                    let on = e.level(.squad) >= d.joinsAtSquadLevel
                    HStack(spacing: 6) {
                        PixelIcon(image: Sprites.dwarfFaces[d.id], scale: 0.85)
                            .saturation(on ? 1 : 0).opacity(on ? 1 : 0.4)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(d.name).font(.system(size: 10, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                            Text(on ? d.role : "Crew Lv \(d.joinsAtSquadLevel)").font(.system(size: 9)).foregroundStyle(Theme.muted)
                        }
                        Spacer(minLength: 0)
                    }
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                ForEach(GemType.allCases) { g in
                    HStack(spacing: 4) {
                        PixelIcon(image: Sprites.gemIcon(g), scale: 1.3)
                        Text(g.name).font(.system(size: 10)).foregroundStyle(Theme.muted)
                        Spacer(minLength: 0)
                        Text("\(s.gemsFound[g] ?? 0)").font(.system(size: 10, weight: .bold).monospacedDigit())
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.bottom, 6)
    }

    private func pair(_ k1: String, _ v1: String, _ k2: String, _ v2: String) -> some View {
        GridRow {
            Text(k1).foregroundStyle(Theme.muted)
            Text(v1).fontWeight(.bold).monospacedDigit().gridColumnAlignment(.trailing)
            Text(k2).foregroundStyle(Theme.muted).padding(.leading, 8)
            Text(v2).fontWeight(.bold).monospacedDigit().gridColumnAlignment(.trailing)
        }
    }
}
