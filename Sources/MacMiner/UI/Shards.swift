import SwiftUI
import MacMinerCore

enum ShardPart: String, CaseIterable, Identifiable {
    case tree, mastery
    var id: String { rawValue }
}

/// Core Shards: the tree everybody has, and the mastery that excludes the other two.
struct ShardsView: View {
    @Bindable var model: AppModel

    var body: some View {
        let s = model.engine.state, nodes = ShardNode.allCases
        VStack(spacing: Space.gap) {
            HStack(spacing: 5) {
                Segmented(options: ShardPart.allCases, selection: $model.shardPart, compact: true) { $0 == .tree ? "Tree" : "Mastery" }
                Spacer(minLength: 4)
                Text("+\(Int(Rebirth.passivePerShard * 100) * s.lifetimeShards)% pixels and gems").font(.system(size: 10)).foregroundStyle(Theme.muted)
                    .help("+\(Int(Rebirth.passivePerShard * 100))% for every shard ever earned: \(s.lifetimeShards)")
                Image(systemName: "rhombus.fill").font(.system(size: 9)).foregroundStyle(Theme.bronze)
                Text("\(s.shards) to spend").font(.system(size: 10, weight: .bold).monospacedDigit())
            }
            .lineLimit(1).padding(.trailing, 4).frame(height: 22)
            if model.shardPart == .tree {
                // Two columns: eight nodes in one would leave no room around the text.
                ForEach(Array(stride(from: 0, to: nodes.count, by: 2)), id: \.self) { i in
                    HStack(spacing: Space.gap) {
                        ForEach(nodes[i..<min(i + 2, nodes.count)]) { ShardTile(model: model, node: $0) }
                    }
                    .frame(maxHeight: .infinity)
                }
            } else {
                MasteryPart(model: model)
            }
        }
        .padding(.horizontal, Space.edge).padding(.bottom, 8)
    }
}

/// The price in shards, or what stands in the way.
struct ShardPrice: View {
    let text: String
    let can: Bool
    var shard = true

    var body: some View {
        HStack(spacing: 3) {
            if shard { Image(systemName: "rhombus.fill").font(.system(size: 8)) }
            Text(text).font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
        }
        .fixedSize()
        .padding(.horizontal, 6)
        .frame(minWidth: 44, minHeight: 24)
        .foregroundStyle(can ? Theme.onAccent : Theme.muted)
        .background {
            RoundedRectangle(cornerRadius: 6).fill(can ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.raised))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(can ? Theme.plateEdge : Theme.line))
        }
        .contentShape(Rectangle())
    }
}

private struct MasteryPart: View {
    let model: AppModel
    /// Looking at the other branches, at the top of a shaft.
    @State private var changing = false

    var body: some View {
        let e = model.engine
        if !e.isMasteryOpen {
            VStack(spacing: 8) {
                PixelIcon(image: VillageArt.sprites[.shards]!, scale: 1).saturation(0.3).opacity(0.7)
                Text("One craft, not three").font(.system(size: 13, weight: .bold))
                Text("With \(Mastery.shards) shards ever earned the crew masters one craft: explosions, gems or depth. The other two stay closed until you change your mind.")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                ProgressBar(fraction: Double(e.state.lifetimeShards) / Double(Mastery.shards)).padding(.horizontal, 60)
                Text("\(e.state.lifetimeShards) of \(Mastery.shards)").font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 12).frame(maxHeight: .infinity)
        } else if let m = e.state.late.mastery, !changing {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(m.name).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.brass)
                    Text(m.pitch).font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Button("Change…") { changing = true }.buttonStyle(PlateButtonStyle(compact: true))
                    .disabled(!e.canChangeMastery).opacity(e.canChangeMastery ? 1 : 0.4)
                    .help(e.canChangeMastery ? "Every shard spent here comes back" : "Only in the first meters of a shaft; every shard comes back")
            }
            .padding(.horizontal, 4).frame(height: 40)
            ForEach(m.nodes) { node($0) }
        } else {
            Text(changing ? "The \(e.masterySpent) shards spent on the \(e.state.late.mastery!.name.lowercased()) come back, and the branch starts from zero."
                          : "Pick one. At the top of a shaft it can change, shards back.")
                .font(.system(size: 10)).foregroundStyle(Theme.muted).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).frame(height: 14)
            ForEach(Mastery.allCases) { branch($0) }
        }
    }

    private func branch(_ m: Mastery) -> some View {
        let mine = model.engine.state.late.mastery == m
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(m.name).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.brass)
                Text(m.pitch).font(.system(size: 10)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Text(m.nodes.map(\.name).joined(separator: " · ")).font(.system(size: 9.5)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button(mine ? "Keep" : "Choose") { if !mine { model.choose(m) }; changing = false }
                .buttonStyle(PlateButtonStyle(kind: mine ? .secondary : .primary))
                .accessibilityLabel(mine ? "Keep the \(m.name)" : "Choose the \(m.name)")
        }
        .modifier(GroupPlate())
    }

    private func node(_ n: MasteryNode) -> some View {
        let e = model.engine, l = e.level(n), maxed = l >= n.maxLevel, open = e.isOpen(n), can = e.canBuy(n)
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(n.name).font(.system(size: 12, weight: .bold))
                    LevelChip(text: "Lv \(l)/\(n.maxLevel)")
                    if n.isCapstone { Text("mastery").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Theme.brass) }
                }
                Text((maxed ? n.effect(level: l) : n.change(from: l)).capitalizedFirst).font(.system(size: 10.5).monospacedDigit()).foregroundStyle(open ? Theme.text : Theme.muted)
                if n.isCapstone && !open {
                    Text("Opens after \(Mastery.capstoneLevels) levels of the other two (\(e.masteryLevels) so far)").font(.system(size: 9.5)).foregroundStyle(Theme.muted)
                } else if !n.isCapstone {
                    ProgressBar(fraction: Double(l) / Double(n.maxLevel)).frame(maxWidth: 200)
                }
            }
            .lineLimit(1).minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            Button { model.buyMastery(n) } label: { ShardPrice(text: maxed ? "Max" : "\(n.cost(level: l))", can: can, shard: !maxed) }
                .buttonStyle(PressStyle()).disabled(!can)
                .accessibilityLabel(maxed ? "\(n.name), maxed" : "Buy \(n.name) for \(n.cost(level: l)) Core Shards")
        }
        .modifier(GroupPlate())
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
