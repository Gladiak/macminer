import SwiftUI
import MacMinerCore

// MARK: - Shop

struct ShopView: View {
    @Bindable var model: AppModel
    /// The upgrade whose details the bottom bar shows (under the mouse).
    @State private var hovered: UpgradeID?

    /// Unlocked ones plus the next to unlock: no useless rows, no scrolling.
    private var visible: [UpgradeSpec] {
        let e = model.engine
        let unlocked = UpgradeSpec.all.filter { e.isUnlocked($0.id) }
        let next = UpgradeSpec.all.filter { !e.isUnlocked($0.id) }.min { $0.unlockDepth < $1.unlockDepth }
        return unlocked + (next.map { [$0] } ?? [])
    }

    var body: some View {
        let e = model.engine
        let focus = hovered ?? e.bestBuy(in: .pixels) ?? .pickaxe
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                // While the recap card is up it carries the same button: show it once.
                if model.recap == nil { SpendBestButton(model: model) }
                Spacer()
                Segmented(options: BuyMode.allCases, selection: $model.buyMode, compact: true) { $0.label }
            }
            .font(.system(size: 10))
            .frame(height: 22)
            .padding(.horizontal, Space.edge).padding(.top, 7).padding(.bottom, Space.gap + 1)
            // Rows share all the available height: no empty space under the list.
            // With few rows (early game) they get taller and also show the concrete effect.
            let roomy = visible.count <= 6
            VStack(spacing: Space.gap) {
                ForEach(visible, id: \.id) { spec in
                    UpgradeRow(model: model, spec: spec, focused: focus == spec.id, roomy: roomy)
                        .frame(maxHeight: .infinity)
                        .onHover { inside in
                            if inside { hovered = spec.id } else if hovered == spec.id { hovered = nil }
                        }
                }
            }
            .padding(.horizontal, Space.edge).padding(.bottom, 7)
            .frame(maxHeight: .infinity)
            UpgradeDetail(model: model, id: focus)
        }
    }
}

/// Claims contracts and buys the best purchases in one click (companion game: open, collect, close).
struct SpendBestButton: View {
    let model: AppModel
    var large = false

    var body: some View {
        Button { model.spendBest() } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkles").font(.system(size: large ? 11 : 9.5, weight: .bold))
                Text("Spend best").font(.system(size: large ? 12 : 10.5, weight: .bold))
            }
            .padding(.horizontal, large ? 12 : 9).padding(.vertical, large ? 5 : 3)
            .foregroundStyle(Theme.onAccent)
            .background(Theme.brassPlate, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.plateEdge))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Claims finished contracts, then buys the best upgrades, dwarf training and inlays it can afford")
        .accessibilityLabel("Spend best: claim contracts and buy the best purchases")
    }
}

/// One shop row: everything on one line, details live in the bottom bar.
struct UpgradeRow: View {
    let model: AppModel
    let spec: UpgradeSpec
    let focused: Bool
    /// Tall rows: bigger icon and a second line with the concrete effect.
    var roomy = false

    var body: some View {
        let e = model.engine
        let level = e.level(spec.id)
        let unlocked = e.isUnlocked(spec.id)
        let n = model.purchaseCount(spec.id)
        let cost = e.cost(spec.id, count: n)
        let affordable = e.canAfford(spec.id, count: n)
        let p = e.preview(spec.id, count: n)
        let best = unlocked && e.bestBuy(in: spec.currency) == spec.id
        let icon = Sprites.shopIcons[spec.id]!
        let coin = spec.currency == .gems ? Sprites.gemIcon : Sprites.nugget

        HStack(spacing: 6) {
            PixelIcon(image: icon, scale: (roomy ? 20 : 16.8) / CGFloat(icon.width))
                .frame(width: roomy ? 26 : 22, height: roomy ? 26 : 22)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(best ? Theme.ember : Theme.line, lineWidth: best ? 1.5 : 1))
                .opacity(unlocked ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Text(spec.name == "Dwarf Crew" ? "Crew" : spec.name)
                            .font(.system(size: roomy ? 11.5 : 11, weight: .bold)).lineLimit(1)
                        if unlocked { LevelChip(text: "Lv \(level)") }
                    }
                    .frame(width: 96, alignment: .leading)
                    if unlocked {
                        HStack(spacing: 3) {
                            Text(p.before).foregroundStyle(Theme.muted)
                            Image(systemName: "arrow.right").font(.system(size: 6, weight: .bold)).foregroundStyle(Theme.muted)
                            Text(p.after).foregroundStyle(Theme.brass).fontWeight(.bold)
                            if let g = p.gain {
                                Text("+\(NumberFormat.percent(g))").foregroundStyle(Theme.green).fontWeight(.semibold)
                            }
                        }
                        .font(.system(size: 10).monospacedDigit()).lineLimit(1)
                        .layoutPriority(-1)
                    } else {
                        Text("at \(spec.unlockDepth) m").font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                }
                if roomy {
                    Text(unlocked ? (p.note ?? p.stat) : "Unlocks at \(spec.unlockDepth) m")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1)
                }
            }
            Spacer(minLength: 2)
            Button { model.buy(spec.id) } label: {
                PricePlate(icon: coin, text: NumberFormat.short(cost), suffix: n > 1 ? "×\(n)" : nil, affordable: affordable,
                           progress: saved(e, spec, cost), height: roomy ? 28 : 22)
            }
            .buttonStyle(.plain)
            .disabled(!affordable)
            .opacity(unlocked ? 1 : 0.4)
            .accessibilityLabel("Buy \(spec.name) for \(NumberFormat.short(cost)) \(spec.currency == .gems ? "gems" : "pixels")")
        }
        .padding(.leading, 5).padding(.trailing, 4).padding(.vertical, 2)
        .frame(maxHeight: .infinity)
        .background((focused ? Theme.raised : Theme.raised.opacity(0.45)), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(focused ? Theme.bronze.opacity(0.8) : Theme.line.opacity(0.5)))
    }
}

/// How much of the price is already saved, for the filling plate.
@MainActor private func saved(_ e: GameEngine, _ spec: UpgradeSpec, _ cost: Big) -> Double {
    let have = spec.currency == .gems ? e.state.gems : e.state.pixels
    return (have / cost).doubleValue
}

/// Fixed bar at the bottom of the shop: what the purchase under the mouse
/// (or the recommended one) actually changes.
struct UpgradeDetail: View {
    let model: AppModel
    let id: UpgradeID

    var body: some View {
        let e = model.engine
        let spec = UpgradeSpec.spec(id)
        let p = e.preview(id, count: model.purchaseCount(id))
        let best = e.bestBuy(in: spec.currency) == id
        let unlocked = e.isUnlocked(id)
        HStack(spacing: 5) {
            if best {
                Text("Best buy").font(.system(size: 9, weight: .heavy)).foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 5).padding(.vertical, 1.5)
                    .background(Theme.ember, in: RoundedRectangle(cornerRadius: 3))
            }
            Text(spec.name).font(.system(size: 10.5, weight: .bold))
            if unlocked {
                Text(p.note ?? "\(p.stat) \(p.before) → \(p.after)").foregroundStyle(Theme.muted)
                    .lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 4)
                Text("×2 at Lv \(p.milestoneLevel)").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Theme.bronze)
                    .help("Every 25 levels the effect doubles")
            } else {
                Text("unlocks at \(spec.unlockDepth) m").foregroundStyle(Theme.muted)
                Spacer()
            }
        }
        .font(.system(size: 10))
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.edge).frame(height: 26)
        .background(Theme.bg)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

// MARK: - Contracts

/// Guild contracts: three short goals, each with a reward to claim.
struct ContractsView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "scroll.fill").foregroundStyle(Theme.bronze)
                Text("Guild Contracts").font(.system(size: 12, weight: .bold))
                Spacer()
                Text("claimed: \(e.state.contractsDone)").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
            Text("Goals that take a few minutes. Complete them to claim gems and pixels; a new one arrives right away.")
                .font(.system(size: 10)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            ForEach(e.state.contracts) { c in
                ContractRow(model: model, contract: c)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.edge)
    }
}

struct ContractRow: View {
    let model: AppModel
    let contract: Contract

    var body: some View {
        let e = model.engine
        let c = contract
        let done = c.isComplete(e.state)
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    Text(c.title).font(.system(size: 12, weight: .semibold))
                    Text("· \(c.giver)").font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.bg)
                        Capsule().fill(done ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(LinearGradient(colors: [Theme.bronze, Theme.copper], startPoint: .leading, endPoint: .trailing)))
                            .frame(width: max(5, g.size.width * c.fraction(e.state)))
                    }
                }
                .frame(height: 6)
                Text(done ? "Complete!" : (c.kind == .reachDepth ? "\(e.state.maxDepth) / \(c.target) m" : "\(c.progress(e.state)) / \(c.target)"))
                    .font(.system(size: 10).monospacedDigit()).foregroundStyle(done ? Theme.brass : Theme.muted)
            }
            Button { model.claim(c.id) } label: {
                VStack(spacing: 2) {
                    Text(done ? "Claim" : "Reward").font(.system(size: 9, weight: .heavy)).foregroundStyle(done ? Theme.onAccent : Theme.muted)
                    HStack(spacing: 2) {
                        PixelIcon(image: Sprites.gemIcon, scale: 1.1)
                        Text("+\(c.rewardGems)").font(.system(size: 11, weight: .bold, design: .rounded))
                        PixelIcon(image: Sprites.nugget, scale: 1).padding(.leading, 2)
                        Text("+" + NumberFormat.short(e.pixelReward(c))).font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                }
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(minWidth: 96, minHeight: 36)
                .foregroundStyle(done ? Theme.onAccent : Theme.text)
                .background(RoundedRectangle(cornerRadius: 7).fill(done ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Color.clear)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(done ? Theme.plateEdge : Color.clear))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!done)
        }
        .padding(.vertical, 10).padding(.horizontal, 12)
        .background(Theme.raised.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(done ? Theme.brass.opacity(0.8) : Theme.line.opacity(0.7)))
    }
}

// MARK: - Settings

struct OptionsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                option("Menu bar", "What to show next to the pickaxe") {
                    Segmented(options: BarMode.allCases, selection: $model.barMode) {
                        switch $0 {
                        case .icon: "Icon"
                        case .pixels: "px/s"
                        case .pixelsAndGems: "px/s + ◆"
                        }
                    }
                }
                option("Graphics quality", "Full HD-2D or battery saver") {
                    Segmented(options: GraphicsQuality.allCases, selection: $model.quality) { $0.label }
                }
                option("Launch at login", nil) {
                    Toggle("", isOn: Binding(get: { model.launchAtLogin }, set: { model.launchAtLogin = $0 }))
                        .toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Notifications", "Emerald or better, Maggra back; no sound") {
                    Toggle("", isOn: $model.notifyRareGems).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Save file", "A .json file, for backups or moving to another Mac") { EmptyView() }
                HStack(spacing: 6) {
                    Button("Export…") { model.exportSave() }
                    Button("Import…") { model.importSave() }
                    Button("Backups") { model.revealBackups() }
                    Spacer()
                    Button("Start over…") { model.resetGame() }.buttonStyle(PlateButtonStyle(kind: .danger))
                }
                .buttonStyle(PlateButtonStyle())
                .padding(.top, 10)
                Spacer(minLength: 0)
                HStack {
                    Text("MacMiner \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Quit MacMiner") { NSApp.terminate(nil) }.buttonStyle(PlateButtonStyle(compact: true))
                }
                .padding(.bottom, 10)
            }
            .padding(.horizontal, Space.edge).padding(.vertical, 4)
        }
    }

    private func option(_ title: String, _ sub: String?, @ViewBuilder control: () -> some View) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 12, weight: .semibold))
                if let sub { Text(sub).font(.system(size: 10)).foregroundStyle(Theme.muted) }
            }
            Spacer()
            control()
        }
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line.opacity(0.6)).frame(height: 1) }
    }
}
