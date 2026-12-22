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
                PixelIcon(image: Sprites.pixelIcon, scale: 1.2)
                Text("digging").foregroundStyle(Theme.muted)
                PixelIcon(image: Sprites.gemIcon, scale: 1.2).padding(.leading, 4)
                Text("specials").foregroundStyle(Theme.muted)
                Spacer()
                Segmented(options: BuyMode.allCases, selection: $model.buyMode, compact: true) { $0.label }
            }
            .font(.system(size: 10))
            .frame(height: 22)
            .padding(.horizontal, 12).padding(.top, 3).padding(.bottom, 1)
            // Rows share all the available height: no empty space under the list.
            // With few rows (early game) they get taller and also show the concrete effect.
            let roomy = visible.count <= 6
            VStack(spacing: roomy ? 4 : 2) {
                ForEach(visible, id: \.id) { spec in
                    UpgradeRow(model: model, spec: spec, focused: focus == spec.id, roomy: roomy)
                        .frame(maxHeight: .infinity)
                        .onHover { inside in
                            if inside { hovered = spec.id } else if hovered == spec.id { hovered = nil }
                        }
                }
            }
            .padding(.horizontal, 8).padding(.bottom, 4)
            .frame(maxHeight: .infinity)
            UpgradeDetail(model: model, id: focus)
        }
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
        let coin = spec.currency == .gems ? Sprites.gemIcon : Sprites.pixelIcon

        HStack(spacing: 6) {
            PixelIcon(image: icon, scale: (roomy ? 24 : 16.8) / CGFloat(icon.width))
                .frame(width: roomy ? 30 : 22, height: roomy ? 30 : 22)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(best ? Theme.ember : Theme.line, lineWidth: best ? 1.5 : 1))
                .opacity(unlocked ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Text(spec.name == "Dwarf Crew" ? "Crew" : spec.name)
                            .font(.system(size: roomy ? 12 : 11, weight: .bold)).lineLimit(1)
                        if unlocked { Text("\(level)").font(.system(size: roomy ? 10 : 9, weight: .bold).monospacedDigit()).foregroundStyle(Theme.copper) }
                    }
                    .frame(width: 84, alignment: .leading)
                    if unlocked {
                        HStack(spacing: 3) {
                            Text(p.before).foregroundStyle(Theme.muted)
                            Image(systemName: "arrow.right").font(.system(size: 6, weight: .bold)).foregroundStyle(Theme.muted)
                            Text(p.after).foregroundStyle(Theme.brass).fontWeight(.bold)
                            if let g = p.gain {
                                Text("+\(NumberFormat.percent(g))").foregroundStyle(Color(hex: 0x8FCB6B)).fontWeight(.semibold)
                            }
                        }
                        .font(.system(size: roomy ? 11 : 10).monospacedDigit()).lineLimit(1)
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
                // The label never shrinks: the button grows and the middle column gives up width.
                HStack(spacing: 3) {
                    PixelIcon(image: coin, scale: 1.1)
                    Text(NumberFormat.short(cost))
                        .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                    if n > 1 {
                        Text("×\(n)")
                            .font(.system(size: 9, weight: .semibold, design: .rounded).monospacedDigit())
                            .opacity(0.7)
                    }
                }
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(minWidth: 72, minHeight: roomy ? 28 : 20)
                .foregroundStyle(affordable ? Color(hex: 0x1A120A) : Theme.muted)
                .background {
                    if affordable {
                        RoundedRectangle(cornerRadius: 6).fill(Theme.brassPlate)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0x5A3D1C), lineWidth: 1))
                    } else {
                        RoundedRectangle(cornerRadius: 6).fill(Theme.raised)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line, lineWidth: 1))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!affordable)
            .opacity(unlocked ? 1 : 0.4)
            .accessibilityLabel("Buy \(spec.name) for \(NumberFormat.short(cost)) \(spec.currency == .gems ? "gems" : "pixels")")
        }
        .padding(.horizontal, 5).padding(.vertical, 1)
        .frame(maxHeight: .infinity)
        .background((focused ? Theme.raised : Theme.raised.opacity(0.45)), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(focused ? Theme.bronze.opacity(0.8) : Theme.line.opacity(0.5)))
    }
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
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Text(spec.name).font(.system(size: 11, weight: .bold))
                if e.isUnlocked(id) { Text("· \(p.stat)").font(.system(size: 10)).foregroundStyle(Theme.muted) }
                if best {
                    Text("Best buy!").font(.system(size: 9, weight: .heavy)).foregroundStyle(Color(hex: 0x1A120A))
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Theme.ember, in: RoundedRectangle(cornerRadius: 3))
                }
                Spacer()
                if e.isUnlocked(id) {
                    Text("Lv \(p.milestoneLevel): \(p.milestoneText)").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.bronze)
                }
            }
            if e.isUnlocked(id) {
                HStack(spacing: 4) {
                    Text(p.note ?? "\(p.stat): \(p.before) → \(p.after)").foregroundStyle(Theme.text)
                    if let g = p.gain, let u = p.gainUnit {
                        Text("+\(NumberFormat.percent(g)) \(u)").foregroundStyle(Color(hex: 0x8FCB6B))
                    }
                }
                .font(.system(size: 10)).lineLimit(1)
            } else {
                Text("Unlocks at \(spec.unlockDepth) m.").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 5)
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
        VStack(alignment: .leading, spacing: 8) {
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
        .padding(12)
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
            VStack(alignment: .leading, spacing: 4) {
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
                VStack(spacing: 1) {
                    Text(done ? "Claim" : "Reward").font(.system(size: 9, weight: .heavy))
                    HStack(spacing: 2) {
                        PixelIcon(image: Sprites.gemIcon, scale: 1.1)
                        Text("+\(c.rewardGems)").font(.system(size: 11, weight: .bold, design: .rounded))
                        PixelIcon(image: Sprites.pixelIcon, scale: 1).padding(.leading, 2)
                        Text("+" + NumberFormat.short(e.pixelReward(c))).font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                }
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(minWidth: 96, minHeight: 36)
                .foregroundStyle(done ? Color(hex: 0x1A120A) : Theme.muted)
                .background(RoundedRectangle(cornerRadius: 7).fill(done ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.raised)))
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(done ? Color(hex: 0x5A3D1C) : Theme.line))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!done)
        }
        .padding(8)
        .background(Theme.raised.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(done ? Theme.brass.opacity(0.8) : Theme.line.opacity(0.7)))
    }
}

// MARK: - Stats

struct StatsView: View {
    let model: AppModel

    var body: some View {
        let s = model.engine.state
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                    row("Total pixels", NumberFormat.short(s.totalPixels))
                    row("Gems found overall", NumberFormat.short(s.totalGems))
                    row("Layers dug", "\(s.layersBroken)")
                    row("Max depth", "\(s.maxDepth) m")
                    row("Manual hits", "\(s.manualHits)")
                    row("Play time", NumberFormat.duration(s.playTime))
                    row("Gems per second (est.)", NumberFormat.rate(model.engine.expectedGemsPerSecond))
                }
                .font(.system(size: 11))

                Text("The crew").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.gold)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(Dwarf.crew) { d in
                        let on = model.engine.level(.squad) >= d.joinsAtSquadLevel
                        HStack(spacing: 6) {
                            PixelIcon(image: Sprites.dwarfFaces[d.id], scale: 1)
                                .saturation(on ? 1 : 0).opacity(on ? 1 : 0.4)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(d.name).font(.system(size: 10, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                                Text(on ? d.role : "Crew Lv \(d.joinsAtSquadLevel)")
                                    .font(.system(size: 9)).foregroundStyle(Theme.muted)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }

                Text("Gems").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.gold)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                    ForEach(GemType.allCases) { g in
                        HStack(spacing: 4) {
                            PixelIcon(image: Sprites.gemIcon(g), scale: 1.5)
                            Text(g.name).font(.system(size: 10)).foregroundStyle(Theme.muted)
                            Spacer(minLength: 0)
                            Text("\(s.gemsFound[g] ?? 0)").font(.system(size: 10, weight: .bold).monospacedDigit())
                        }
                    }
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            Spacer(minLength: 0)
        }
    }

    private func row(_ k: String, _ v: String) -> some View {
        GridRow {
            Text(k).foregroundStyle(Theme.muted)
            Text(v).fontWeight(.bold).monospacedDigit().gridColumnAlignment(.trailing)
        }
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
                option("Rare gem notifications", "Emerald or better, no sound") {
                    Toggle("", isOn: $model.notifyRareGems).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Save file", "A .json file, for backups or moving to another Mac") { EmptyView() }
                HStack(spacing: 6) {
                    Button("Export…") { model.exportSave() }
                    Button("Import…") { model.importSave() }
                    Button("Backups") { model.revealBackups() }
                    Spacer()
                    Button("Start over…", role: .destructive) { model.resetGame() }
                }
                .controlSize(.small)
                .padding(.vertical, 6)
                HStack {
                    Text("MacMiner \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Quit") { NSApp.terminate(nil) }.controlSize(.small)
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 12).padding(.vertical, 4)
            Spacer(minLength: 0)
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
        .padding(.vertical, 7)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}
