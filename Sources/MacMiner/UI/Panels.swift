import SwiftUI
import MacMinerCore

// MARK: - Shop

struct ShopView: View {
    @Bindable var model: AppModel

    /// Unlocked ones plus the next to unlock: no useless rows, no scrolling.
    private var visible: [UpgradeSpec] {
        let e = model.engine
        let unlocked = UpgradeSpec.all.filter { e.isUnlocked($0.id) }
        let next = UpgradeSpec.all.filter { !e.isUnlocked($0.id) }.min { $0.unlockDepth < $1.unlockDepth }
        return unlocked + (next.map { [$0] } ?? [])
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                // While the recap card is up it carries the same button: show it once.
                if model.recap == nil { SpendBestButton(model: model) }
                if model.engine.areOrdersOpen { OrderButton(model: model) }
                if !model.engine.state.gifts.isEmpty { GiftsButton(model: model) }
                Spacer(minLength: 0)
                if model.engine.areQuantitiesOpen {
                    Segmented(options: BuyMode.allCases, selection: $model.buyMode, compact: true) { $0.label }
                }
            }
            .font(.system(size: 10))
            .frame(height: 22)
            .padding(.horizontal, Space.edge).padding(.top, 7).padding(.bottom, Space.gap + 1)
            // Rows share all the available height: no empty space under the list.
            // Every row says, in words, what the purchase gives: no detail bar needed.
            VStack(spacing: Space.gap) {
                ForEach(visible, id: \.id) { spec in
                    UpgradeRow(model: model, spec: spec)
                        .frame(maxHeight: .infinity)
                }
            }
            .padding(.horizontal, Space.edge).padding(.bottom, 8)
            .frame(maxHeight: .infinity)
        }
    }
}

/// The order the crew follows; a click opens the four of them.
struct OrderButton: View {
    let model: AppModel

    var body: some View {
        let o = model.engine.state.order
        Button { model.card = model.card == .orders ? nil : .orders } label: {
            HStack(spacing: 4) { PixelIcon(image: GiftArt.icon(o), scale: 1.1); Text(o.name) }
        }
        .buttonStyle(PlateButtonStyle(compact: true))
        .help("Crew orders: \(o.good)\(o.bad.map { ", " + $0.lowercased() } ?? "")")
        .accessibilityLabel("Crew orders: \(o.name)")
    }
}

/// How many gifts of the guardians the crew holds; a click shows them.
struct GiftsButton: View {
    let model: AppModel

    var body: some View {
        let n = model.engine.state.gifts.count
        Button { model.card = model.card == .gifts ? nil : .gifts } label: {
            HStack(spacing: 4) { Image(systemName: "gift.fill").font(.system(size: 9)); Text("\(n)").monospacedDigit() }
        }
        .buttonStyle(PlateButtonStyle(compact: true))
        .help("Gifts of the guardians in this run")
        .accessibilityLabel("Gifts of the guardians: \(n)")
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
        .buttonStyle(PressStyle())
        .help("Claims contracts and packs, buys the best things it can afford in the Shop and the Village, pours the ale and sends Maggra on a short scout")
        .accessibilityLabel("Spend best: claim, buy the best purchases, pour the ale and send Maggra")
    }
}

/// One shop row, two lines. Top: name, level and what the purchase adds. Bottom: the gain
/// in the unit the player cares about ("+36% pixels/s"), then the stat it moves, in words.
struct UpgradeRow: View {
    let model: AppModel
    let spec: UpgradeSpec

    var body: some View {
        let e = model.engine
        let level = e.level(spec.id)
        let unlocked = e.isUnlocked(spec.id)
        let n = model.purchaseCount(spec.id)
        let cost = e.cost(spec.id, count: n)
        let affordable = e.canAfford(spec.id, count: n)
        let p = e.preview(spec.id, count: n)
        let best = unlocked && (spec.currency == .pixels || e.knowsGems) && e.bestBuy(in: spec.currency) == spec.id
        let undecided = !ToolPath.roads(of: spec.id).isEmpty && level >= ToolPath.level && e.path(of: spec.id) == nil && !e.has(.bothRoads)
        let icon = Sprites.shopIcons[spec.id]!
        let coin = spec.currency == .gems ? Sprites.gemIcon : Sprites.nugget

        HStack(spacing: 8) {
            PixelIcon(image: icon, scale: 18 / CGFloat(icon.width))
                .frame(width: 24, height: 24)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.line))
                .opacity(unlocked ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(spec.name == "Dwarf Crew" ? "Crew" : spec.name).font(.system(size: 11.5, weight: .bold)).fixedSize()
                    if unlocked {
                        LevelChip(text: n > 1 ? "Lv \(level) +\(n)" : "Lv \(level)")
                        // No room for two chips: the row's fill still says it is the best buy.
                        if best, !undecided {
                            Text("Best buy").font(.system(size: 8.5, weight: .heavy)).fixedSize().foregroundStyle(Theme.onAccent)
                                .padding(.horizontal, 4).padding(.vertical, 1)
                                .background(Theme.ember, in: RoundedRectangle(cornerRadius: 3))
                        }
                        if let road = e.path(of: spec.id), !e.has(.bothRoads) {
                            Text(road.name).font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.gem).help(road.effect)
                        } else if e.has(.bothRoads), level >= ToolPath.level, !ToolPath.roads(of: spec.id).isEmpty {
                            Text("Both roads").font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.gem)
                                .help(ToolPath.roads(of: spec.id).map(\.effect).joined(separator: "; "))
                        } else if undecided {
                            Button { model.card = .road(spec.id) } label: {
                                Text("Choose a road").font(.system(size: 8.5, weight: .heavy)).foregroundStyle(Theme.onAccent).fixedSize()
                                    .padding(.horizontal, 5).padding(.vertical, 1)
                                    .background(Theme.brassPlate, in: RoundedRectangle(cornerRadius: 3))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle())
                        }
                        // The next doubling ("×2, Gold pickaxe at Lv 50"), shortened or left out when it doesn't fit.
                        if p.milestoneText.hasPrefix("×2") {
                            ViewThatFits(in: .horizontal) {
                                Text("\(p.milestoneText) at Lv \(p.milestoneLevel)")
                                Text("×2 at Lv \(p.milestoneLevel)")
                                Color.clear.frame(width: 0, height: 0)
                            }
                            .font(.system(size: 9, weight: .semibold)).foregroundStyle(Theme.bronze)
                        }
                    }
                }
                .lineLimit(1)
                effectLine(unlocked: unlocked, p)
            }
            Spacer(minLength: 4)
            if unlocked, e.isForbidden(spec.id) {
                Text("Sworn off").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(Theme.muted).frame(minWidth: 70)
                    .help("The oath of this shaft: \(e.state.oath?.rule ?? "")")
            } else if unlocked {
                Button { model.buy(spec.id) } label: {
                    PricePlate(icon: coin, text: NumberFormat.short(cost), affordable: affordable,
                               progress: saved(e, spec, cost), height: 24)
                }
                .buttonStyle(PressStyle())
                .disabled(!affordable)
                .help(n > 1 ? "Buys \(n) levels" : "Buys one level")
                .accessibilityLabel("Buy \(n) \(n == 1 ? "level" : "levels") of \(spec.name) for \(NumberFormat.short(cost)) \(spec.currency == .gems ? "gems" : "pixels")")
            }
        }
        .padding(.leading, 5).padding(.trailing, 5)
        .frame(maxHeight: .infinity)
        .modifier(FlashOnRise(value: level))
        .background(Theme.raised.opacity(best ? 1 : 0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }

    /// "+36% pixels/s · Damage per hit 641 → 874". Big gains read as a multiplier ("×3.11").
    @ViewBuilder private func effectLine(unlocked: Bool, _ p: UpgradePreview) -> some View {
        if !unlocked {
            Text("Unlocks at \(spec.unlockDepth) m").foregroundStyle(Theme.muted).font(.system(size: 10)).lineLimit(1)
        } else {
            HStack(spacing: 4) {
                if let g = p.gain, let u = p.gainUnit {
                    Text((g >= 1 ? NumberFormat.multiplier(Big(1 + g)) : "+" + NumberFormat.percent(g)) + " " + u)
                        .foregroundStyle(Theme.green).fontWeight(.semibold)
                        .fixedSize()
                }
                // A concrete consequence when there is one ("Hits per layer: 3 → 2", "Ilsa joins!"),
                // otherwise the stat it moves; shortened, then left out, when it doesn't fit.
                ViewThatFits(in: .horizontal) {
                    if let note = p.note, note.contains("→") || note.hasSuffix("!") { Text(note) }
                    Text("\(p.stat) \(p.before) → \(p.after)")
                    Text("\(p.before) → \(p.after)")
                    Color.clear.frame(width: 0, height: 0)
                }
                .foregroundStyle(Theme.muted)
            }
            .font(.system(size: 10).monospacedDigit()).lineLimit(1)
        }
    }
}

/// How much of the price is already saved, for the filling plate.
@MainActor private func saved(_ e: GameEngine, _ spec: UpgradeSpec, _ cost: Big) -> Double {
    let have = spec.currency == .gems ? e.state.gems : e.state.pixels
    return (have / cost).doubleValue
}

// MARK: - Contracts

/// Guild contracts: three short goals, each with a reward to claim.
struct ContractsView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        VStack(alignment: .leading, spacing: 7) {
            ShiftCard(model: model)
            HStack(spacing: 6) {
                Image(systemName: "scroll.fill").foregroundStyle(Theme.bronze)
                Text("Guild Contracts").font(.system(size: 12, weight: .bold))
                Spacer()
                Text("claimed: \(e.state.contractsDone)").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
            .help("Goals that take a few minutes. Complete them to claim gems and pixels; a new one arrives right away.")
            ForEach(e.state.contracts) { c in
                // Three or four (Fourth Contract): they share the height.
                ContractRow(model: model, contract: c)
            }
        }
        .padding(.horizontal, Space.edge).padding(.top, 10).padding(.bottom, 8)
    }
}

/// The work shift: start one, see how it goes, collect the pack.
struct ShiftCard: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title(e)).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                if e.isOnShift {
                    GeometryReader { g in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.bg)
                            Capsule().fill(Theme.barFill).frame(width: max(5, g.size.width * e.shiftProgress))
                        }
                    }
                    .frame(height: 6)
                } else {
                    Text(subtitle(e)).font(.system(size: 10)).foregroundStyle(e.isShiftOver ? Theme.brass : Theme.muted).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if e.isShiftOver {
                Button("Collect") { model.endShift() }.buttonStyle(PlateButtonStyle(kind: .primary))
            } else if e.isOnShift {
                Button(e.shiftFinds > 0 ? "End, take \(e.shiftFinds)" : "End") { model.endShift() }
                    .buttonStyle(PlateButtonStyle())
                    .help("Ends the shift now. You keep the gems earned so far: one every 12 and a half minutes.")
            } else {
                ForEach(WorkShift.allCases) { s in
                    Button("\(s.minutes) min") { model.startShift(s) }
                        .buttonStyle(PlateButtonStyle(kind: .primary))
                        .help("\(e.finds(of: s)) rare gems at the end")
                        .accessibilityLabel("Start a shift of \(s.minutes) minutes, \(e.finds(of: s)) rare gems")
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(Theme.raised.opacity(e.isShiftOver ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line.opacity(0.7)))
    }

    private func title(_ e: GameEngine) -> String {
        if e.isShiftOver { return "Shift over!" }
        if e.isOnShift { return "On shift · \(NumberFormat.duration(e.state.shiftRemaining)) left" }
        return "Work shift"
    }

    private func subtitle(_ e: GameEngine) -> String {
        e.isShiftOver ? "The crew has \(e.shiftFinds) rare gems for you" : "You work, the crew finds rare gems"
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
                        Text("+" + NumberFormat.short(e.gemReward(c))).font(.system(size: 11, weight: .bold, design: .rounded))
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
            .buttonStyle(PressStyle())
            .disabled(!done)
        }
        .padding(.vertical, 4).padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .background(Theme.raised.opacity(done ? 1 : 0.5), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line.opacity(0.7)))
    }
}

// MARK: - Settings

struct OptionsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                option("Menu bar", "Next to the dwarf: any you like, or none") {
                    MultiSegmented(options: BarStat.allCases, selection: $model.barStats, label: { $0.label }, name: { $0.name })
                }
                if NotchController.notch() != nil {
                    option("Around the notch", "Brunilda and Pip; rest the pointer there to visit the den") {
                        Toggle("", isOn: $model.notch).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                            .help("The mine opens under the notch. Right click it to turn this off.")
                            .accessibilityLabel("The mine around the notch")
                    }
                }
                option("Graphics quality", "Full HD-2D or battery saver") {
                    Segmented(options: GraphicsQuality.allCases, selection: $model.quality) { $0.label }
                }
                option("Auto Spend best", "Runs the mine and the Village while this window is closed") {
                    Toggle("", isOn: $model.autoSpend).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                        .help("Buys, trains, hires, inlays, claims contracts, pours the ale and sends Maggra out. The Rebirth stays yours.")
                        .accessibilityLabel("Auto Spend best while the window is closed")
                }
                if model.engine.isForemanOpen {
                    option("Brunilda decides", "Picks your usual gifts, tunnels and roads while closed") {
                        Toggle("", isOn: $model.foreman).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                            .help("She only takes what you have taken at least twice, and calls Dig in front of a guardian. Anything new waits for you.")
                            .accessibilityLabel("Brunilda makes the usual choices while the window is closed")
                    }
                }
                option("Launch at login", nil) {
                    Toggle("", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                        .toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Notifications", "Rare gems, Maggra back, shift over; no sound") {
                    Toggle("", isOn: $model.notifyRareGems).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Canary", "\(model.engine.pipTitle) · \(Plumage.allCases.filter { model.engine.canWear($0) }.count) of \(Plumage.allCases.count) plumages") {
                    PipRow(model: model)
                }
                option("Save file", "For backups or another Mac") {
                    HStack(spacing: 5) {
                        Button("Export…") { model.exportSave() }
                        Button("Import…") { model.importSave() }
                        Button("Backups") { model.revealBackups() }
                    }
                    .buttonStyle(PlateButtonStyle(compact: true))
                }
                HStack {
                    Text("MacMiner \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Start over…") { model.resetGame() }.buttonStyle(PlateButtonStyle(kind: .danger, compact: true))
                    Button("Quit MacMiner") { NSApp.terminate(nil) }.buttonStyle(PlateButtonStyle(compact: true))
                }
                .padding(.top, 8).padding(.bottom, 8)
            }
            .padding(.horizontal, Space.edge).padding(.top, 2)
        }
        // On every opening: the popover keeps its views while it is closed.
        .task(id: model.isPopoverOpen) { if model.isPopoverOpen { await model.checkLogin() } }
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
        .padding(.vertical, 1)
        // The rows share the height: nine of them on a Mac with a notch, once Brunilda is ready to decide.
        .frame(maxHeight: .infinity)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line.opacity(0.6)).frame(height: 1) }
    }
}
