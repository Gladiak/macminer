import SpriteKit
import SwiftUI
import MacMinerCore

enum PopoverTab: String, CaseIterable, Identifiable {
    case shop, contracts, stats, options
    var id: String { rawValue }
    var label: String {
        switch self {
        case .shop: "Shop"
        case .contracts: "Contracts"
        case .stats: "Village"
        case .options: "Settings"
        }
    }
}

struct PopoverView: View {
    let model: AppModel
    var staticScene = false
    /// Snapshots only: a scene frame in place of the static background.
    var sceneImage: CGImage?
    @Environment(\.accessibilityReduceMotion) private var calm

    init(model: AppModel, staticScene: Bool = false, sceneImage: CGImage? = nil) {
        self.model = model
        self.staticScene = staticScene
        self.sceneImage = sceneImage
    }

    /// Fixed height of the panel below the scene: every tab must fit without scrolling.
    static let panelHeight: CGFloat = 324

    var body: some View {
        VStack(spacing: 0) {
            HUDView(model: model)
            ZStack {
                if let sceneImage {
                    Image(decorative: sceneImage, scale: 1).resizable().interpolation(.none)
                } else if staticScene {
                    LinearGradient(colors: [Theme.raised, Theme.crust], startPoint: .top, endPoint: .bottom)
                } else {
                    SceneContainer(model: model)
                }
                SceneOverlay(model: model)
            }
            .frame(width: MineScene.sceneSize.width, height: MineScene.sceneSize.height)
            .clipped()
            tabBar
            Group {
                switch model.tab {
                case .shop: ShopView(model: model)
                case .contracts: ContractsView(model: model)
                case .stats: VillageView(model: model, page: Bindable(model).villagePage)
                case .options: OptionsView(model: model)
                }
            }
            // A quick fade between tabs; the layout never slides.
            .transition(.opacity)
            .animation(calm ? nil : .easeOut(duration: 0.14), value: model.tab)
            // Pinned to the top: content that is too tall must never push headers up (SwiftUI would center it).
            .frame(height: Self.panelHeight, alignment: .top)
            .clipped()
        }
        .frame(width: MineScene.sceneSize.width)
        .background(Theme.panel)
        .foregroundStyle(Theme.text)
        .environment(\.colorScheme, .dark)
        // No ring around the button that has the keyboard focus (macOS gives it to the first one on opening).
        .focusEffectDisabled()
        // Depths past 9,999 m: no thousands separator, whatever the Mac speaks ("17.000 m" would read as seventeen).
        .environment(\.locale, Locale(identifier: "en_US_POSIX"))
    }

    /// Completed contracts and a finished shift waiting to be claimed.
    private var ready: Int {
        model.engine.contractsReady + (model.engine.isShiftOver ? 1 : 0)
    }

    private var tabBar: some View {
        let tab = model.tab
        return HStack(spacing: 0) {
            ForEach(PopoverTab.allCases) { t in
                Button {
                    // A second click on Village goes back to the overview.
                    if t == .stats && tab == .stats { model.villagePage = nil }
                    model.tab = t
                } label: {
                    VStack(spacing: 4) {
                        HStack(spacing: 4) {
                            Text(t.label)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(tab == t ? Theme.text : Theme.muted)
                                // Over the label's edge: the label stays put when the dot comes and goes.
                                .overlay(alignment: .trailing) {
                                    if t == .stats, model.engine.canRebirth {
                                        Circle().fill(Theme.bronze).frame(width: 7, height: 7).offset(x: 11)
                                    }
                                }
                            if t == .contracts, ready > 0 {
                                Text("\(ready)").font(.system(size: 9, weight: .heavy)).foregroundStyle(Theme.onAccent)
                                    .frame(minWidth: 14, minHeight: 14)
                                    .background(Theme.ember, in: Circle())
                            }
                        }
                        Rectangle().fill(tab == t ? Theme.ember : .clear).frame(height: 2)
                    }
                    .padding(.top, 9)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            }
        }
        .background(Theme.bg)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

// MARK: - HUD

struct HUDView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        HStack(alignment: .center, spacing: 0) {
            // Pixels and their income together: the rate is a property of the currency, not a stat of its own.
            stat(icon: PixelIcon(image: Sprites.nugget, scale: 1.6), "Pixels", LivePixels(engine: e),
                 sub: e.isPaused ? "paused" : "+" + NumberFormat.rate(e.pixelsPerSecond) + " pixels/s", subColor: Theme.green,
                 tip: e.state.lode > 0 ? "Pixels. The lode makes this shaft pay \(NumberFormat.multiplier(e.lodeMultiplier)), and more for every hour of digging below \(Lode.depth) m" : nil)
            stat(icon: GemCounterIcon(pulse: model.gemPulse), "Gems", Text(NumberFormat.short(e.state.gems)), color: Theme.gem,
                 sub: "gems", subColor: Theme.muted)
            stat(icon: PixelIcon(image: Sprites.depthIcon, scale: 1.6), "Depth", Text("\(e.state.depth) m"), sub: e.biome.name, subColor: Theme.muted)
            Button { model.togglePause() } label: {
                Image(systemName: e.isPaused ? "play.fill" : "pause.fill").font(.system(size: 11))
            }
            .buttonStyle(PlateButtonStyle(compact: true))
            .help(e.isPaused ? "Resume digging" : "Pause")
            .accessibilityLabel(e.isPaused ? "Resume" : "Pause")
        }
        .padding(.horizontal, Space.edge).padding(.vertical, 9)
        .background(Theme.bg)
    }

    private func stat(icon: some View, _ label: String, _ value: some View, color: Color = Theme.text,
                      sub: String, subColor: Color, tip: String? = nil) -> some View {
        HStack(alignment: .center, spacing: 7) {
            icon.frame(width: 16)
            VStack(alignment: .leading, spacing: 0) {
                value.font(Theme.numberFont).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
                Text(sub).font(.system(size: 9.5, weight: .medium).monospacedDigit()).foregroundStyle(subColor).lineLimit(1).minimumScaleFactor(0.75)
            }
            .padding(.trailing, Space.gap)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help(tip ?? label)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }
}

/// The one number that never stands still.
private struct LivePixels: View {
    let engine: GameEngine
    var body: some View {
        _ = engine.beat
        return Text(NumberFormat.short(engine.state.pixels))
    }
}

/// The gem of the counter jumps when gems fly in from the scene.
struct GemCounterIcon: View {
    let pulse: Int
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var jump = false

    var body: some View {
        PixelIcon(image: Sprites.gemIcon, scale: 1.6)
            .scaleEffect(jump ? 1.35 : 1).offset(y: jump ? -2 : 0)
            .onChange(of: pulse) {
                guard !calm else { return }
                jump = true
                withAnimation(.spring(duration: 0.4, bounce: 0.5)) { jump = false }
            }
    }
}

// MARK: - Scene

struct SceneContainer: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> NSView { model.makeSceneView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

/// UI drawn over the scene: layer health bar, event, toasts, welcome back.
struct SceneOverlay: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var calm

    /// The next biome, when it is at most 25 m below: announced above the layer bar.
    private func upcomingBiome(_ e: GameEngine) -> (biome: Biome, meters: Int)? {
        guard let end = e.biome.endDepth else { return nil }
        let meters = end - e.state.depth
        return meters > 0 && meters <= 25 ? (Biome.at(depth: end, mine: e.mine), meters) : nil
    }

    /// The line above the layer bar: the guardian being fought, one at most 10 m below, or the next biome.
    private func below(_ e: GameEngine) -> (text: String, icon: String)? {
        if let name = e.guardianName(at: e.state.depth) {
            let left = e.layerSecondsLeft
            let hint = e.weakness.map { "phase \(e.ancientPhase + 1) of \(Ancient.phases), feels \($0.short)" } ?? "clicks count double"
            return ("\(name)\(left < 86_400 ? " · \(NumberFormat.duration(left)) left" : "") · \(hint)", "shield.fill")
        }
        let depth = Guardian.next(from: e.state.depth), meters = depth - e.state.depth
        if meters <= (Ancient.isAt(depth) ? 25 : 10), let name = e.guardianName(at: depth) { return ("\(name) in \(meters) m", "arrow.down") }
        return upcomingBiome(e).map { ("\($0.biome.name) in \($0.meters) m", "arrow.down") }
    }

    /// An event under way, at the top of the scene.
    private enum PillKind { case brass, iron }
    private func pill(_ text: String, _ icon: String, _ kind: PillKind = .brass) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 10, weight: .bold))
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 7).padding(.vertical, 3)
            .foregroundStyle(kind == .brass ? Theme.onAccent : Theme.text)
            .background(kind == .brass ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.crust.opacity(0.75)), in: Capsule())
            .overlay(Capsule().stroke(kind == .brass ? Theme.plateEdge : Theme.line))
    }

    /// Frostpeak's cold and the Sunken Mine's tide, on the right. Without its words when three events fill the row.
    @ViewBuilder private func weather(_ e: GameEngine) -> some View {
        let full = [e.isVeinActive, e.isAleActive, e.isOnShift, e.streak >= 2].filter { $0 }.count >= 3
        switch e.mine {
        case .old: EmptyView()
        case .frozen: if !e.isWarm { pill("Cold \(NumberFormat.multiplier(Big(Mine.cold)))", "snowflake", .iron) }
        case .sunken:
            let icon = e.isHighTide ? "water.waves" : "water.waves.slash"
            if full { Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.gem).fixedSize() }
            else { pill("\(e.isHighTide ? "High" : "Low") tide · \(NumberFormat.duration(e.tideTurnsIn))", icon, .iron) }
        }
    }

    var body: some View {
        let e = model.engine
        ZStack {
            VStack {
                HStack(spacing: 4) {
                    if e.isVeinActive {
                        pill("Gems ×\(Int(Balance.veinChanceMultiplier)) · \(Int(e.state.veinRemaining.rounded(.up))) s", "bolt.fill")
                    }
                    if e.isAleActive { pill("Ale ×\(Int(e.aleStrength)) · \(NumberFormat.duration(e.state.aleRemaining))", "mug.fill") }
                    if e.isOnShift { pill("Shift · \(NumberFormat.duration(e.state.shiftRemaining))", "timer") }
                    if e.streak >= 2 { pill("\(e.streak) hits", "burst.fill").accessibilityLabel("\(e.streak) weak spots hit in a row") }
                    Spacer(minLength: 0)
                    weather(e)
                }
                .padding(8)
                .allowsHitTesting(false)
                if let t = model.toast {
                    ToastView(toast: t)
                        .allowsHitTesting(false)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .id(t.id)
                }
                Spacer()
                SceneActions(model: model).padding(.horizontal, 8).padding(.bottom, below(e) == nil && e.nudge == nil ? 12 : 2)
                if let next = e.nudge {
                    // In the first shaft the crew says the next step, in place of what lies below.
                    Text(next.text)
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .foregroundStyle(Theme.text)
                        .background(Theme.crust.opacity(0.85), in: Capsule())
                        .padding(.bottom, 4)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                        .id(next)
                } else if let news = below(e) {
                    Label(news.text, systemImage: news.icon)
                        .font(.system(size: 8, weight: .medium))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .foregroundStyle(Theme.text.opacity(0.75))
                        .background(Theme.crust.opacity(e.guardian == nil ? 0.35 : 0.75), in: Capsule())
                        .padding(.bottom, 3)
                        .allowsHitTesting(false)
                        .transition(.opacity)
                }
                HPBar(engine: e)
                    .padding(.horizontal, 110).padding(.bottom, 8)
                    .allowsHitTesting(false)
            }
            .animation(calm ? nil : .easeOut(duration: 0.2), value: model.toast)
            .animation(calm ? nil : .spring(duration: 0.35, bounce: 0.3), value: e.hasChoice)
            .animation(calm ? nil : .easeOut(duration: 0.25), value: e.nudge)
            .animation(calm ? nil : .spring(duration: 0.35, bounce: 0.3), value: e.visit)

            if e.isPaused && model.offlineReport == nil {
                Text("Paused")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .padding(.horizontal, 14).padding(.vertical, 6)
                    .background(Theme.crust.opacity(0.6), in: Capsule())
                    .allowsHitTesting(false)
            }
            if let r = model.offlineReport {
                WelcomeBackView(report: r, engine: e) { model.forgetAway() }
            } else if let m = model.moments.first {
                MomentView(model: model, moment: m).id("\(m)")
            } else if let c = model.card {
                SceneCardView(model: model, card: c).transition(.opacity)
            } else if let r = model.recap {
                VStack {
                    RecapCard(model: model, recap: r)
                        .padding(.horizontal, 24).padding(.top, 34)
                    Spacer()
                }
                .transition(.opacity)
            }
        }
    }
}

struct HPBar: View {
    let engine: GameEngine

    var body: some View {
        _ = engine.beat
        let progress = engine.layerProgress
        return GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(Theme.crust.opacity(0.55))
                Rectangle().fill(Theme.barFill)
                    .frame(width: g.size.width * (1 - progress))
            }
        }
        .frame(height: 5)
        .overlay(Rectangle().stroke(Theme.crust.opacity(0.7), lineWidth: 1))
        .accessibilityLabel("Layer toughness")
        .accessibilityValue("\(Int((1 - progress) * 100))%")
    }
}

struct ToastView: View {
    let toast: Toast

    var body: some View {
        HStack(spacing: 6) {
            switch toast.kind {
            case .gem(let g): PixelIcon(image: Sprites.gemIcon(g), scale: 1.5)
            case .unlock: Image(systemName: "lock.open.fill").foregroundStyle(Theme.brass)
            case .biome: Image(systemName: "mountain.2.fill").foregroundStyle(Theme.copper)
            case .vein: Image(systemName: "bolt.fill").foregroundStyle(Theme.ember)
            case .contract: Image(systemName: "scroll.fill").foregroundStyle(Theme.brass)
            case .relic(let r): PixelIcon(image: GuardianArt.relics[r]!, scale: 2)
            case .pip: PixelIcon(image: PipArt.image(.canary, .perch), scale: 0.9)
            case .find(let f): PixelIcon(image: FindArt.icons[f]!, scale: 1.5)
            case .letter: Image(systemName: "envelope.fill").foregroundStyle(Theme.brass)
            case .page: Image(systemName: "text.page.fill").foregroundStyle(Theme.brass)
            case .info: Image(systemName: "info.circle.fill").foregroundStyle(Theme.muted)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(toast.text).font(.system(size: 11, weight: .semibold))
                if let d = toast.detail { Text(d).font(.system(size: 10)).foregroundStyle(Theme.brass) }
            }
            .lineLimit(1)
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Theme.crust.opacity(0.9), in: Capsule())
        .overlay(Capsule().stroke(Theme.bronze.opacity(0.8)))
    }
}

/// "Since you last looked": a short summary when the popover opens after a while.
struct RecapCard: View {
    let model: AppModel
    let recap: LookRecap

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Text("Since you last looked").font(.system(size: 11, weight: .bold))
                Text(NumberFormat.duration(recap.elapsed)).font(.system(size: 10)).foregroundStyle(Theme.muted)
                Spacer()
                Button { model.recap = nil } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.muted)
                        .frame(width: 18, height: 18).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Close the summary")
            }
            HStack(spacing: 10) {
                if recap.meters > 0 { Label("+\(recap.meters) m", systemImage: "arrow.down").labelStyle(.titleAndIcon) }
                HStack(spacing: 3) { PixelIcon(image: Sprites.nugget, scale: 1.1); Text("+" + NumberFormat.short(recap.pixels)) }
                HStack(spacing: 3) { PixelIcon(image: Sprites.gemIcon, scale: 1.1); Text("+" + NumberFormat.short(recap.gems)).foregroundStyle(Theme.gem) }
            }
            .font(.system(size: 11, weight: .semibold).monospacedDigit())
            HStack(spacing: 8) {
                Text(waiting).font(.system(size: 10)).foregroundStyle(Theme.brass).lineLimit(1).minimumScaleFactor(0.85)
                Spacer(minLength: 4)
                if recap.shiftOver || recap.auto == nil, recap.shiftOver || recap.purchasesWaiting > 0 || recap.contractsReady > 0 || recap.expeditionBack { SpendBestButton(model: model) }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(Theme.panel.opacity(0.96), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.bronze.opacity(0.7)))
    }

    private var waiting: String {
        var parts: [String] = []
        if let a = recap.auto {
            func n(_ count: Int, _ one: String, _ many: String) { if count > 0 { parts.append("\(count) \(count == 1 ? one : many)") } }
            n(a.purchases, "purchase", "purchases")
            n(a.contractsClaimed, "contract", "contracts")
            n(a.expeditionsSent, "expedition", "expeditions")
            n(a.rounds, "round of ale", "rounds of ale")
            if recap.rebirthReady { parts.append("Rebirth ready") }
            if recap.shiftOver { parts.append("shift over") }
            if !recap.foreman.isEmpty { parts.insert("Brunilda chose \(recap.foreman.count)", at: 0) }
            if recap.choiceWaiting { parts.insert("a choice for you", at: 0) }
            return parts.isEmpty ? "Auto: saving up for the next buy" : "Auto: " + parts.joined(separator: " · ")
        }
        if recap.purchasesWaiting > 0 { parts.append("\(recap.purchasesWaiting) \(recap.purchasesWaiting == 1 ? "purchase" : "purchases") waiting") }
        if !recap.foreman.isEmpty { parts.insert("Brunilda chose \(recap.foreman.count)", at: 0) }
        if recap.choiceWaiting { parts.insert("a choice to make", at: 0) }
        if recap.contractsReady > 0 { parts.append("\(recap.contractsReady) \(recap.contractsReady == 1 ? "contract" : "contracts") done") }
        if recap.expeditionBack { parts.append("Maggra is back") }
        if recap.rebirthReady { parts.append("Rebirth ready") }
        if recap.shiftOver { parts.append("shift over") }
        if recap.aleReady { parts.append("ale ready") }
        return parts.isEmpty ? "Saving up for the next buy" : parts.joined(separator: " · ")
    }
}

struct WelcomeBackView: View {
    let report: OfflineReport
    let engine: GameEngine
    let dismiss: () -> Void

    /// Pixels and gems come only when a layer breaks: with none, say how far this one is instead of "+0".
    private var news: String {
        switch report.layers {
        case 0: "The crew is still on the same \(engine.guardian == nil ? "layer" : "guardian"): \(Int(engine.layerProgress * 100))% done."
        case 1: "The crew dug through 1 layer."
        default: "The crew dug through \(report.layers) layers."
        }
    }

    var body: some View {
        ZStack {
            Theme.crust.opacity(0.55)
            VStack(spacing: 8) {
                PixelIcon(image: Sprites.dwarfFaces[0], scale: 1.5)
                Text("Welcome back!").font(.system(size: 16, weight: .bold, design: .rounded))
                Text("You were away for \(NumberFormat.duration(report.elapsed)). \(news)")
                    .font(.system(size: 11)).multilineTextAlignment(.center).foregroundStyle(Theme.muted)
                if report.layers > 0 {
                    HStack(spacing: 14) {
                        HStack(spacing: 4) { PixelIcon(image: Sprites.nugget, scale: 1.5); Text("+" + NumberFormat.short(report.pixels)) }
                        HStack(spacing: 4) { PixelIcon(image: Sprites.gemIcon, scale: 1.5); Text("+" + NumberFormat.short(report.gems)).foregroundStyle(Theme.gem) }
                    }
                    .font(Theme.numberFont)
                }
                if report.capped {
                    Text("Only \(NumberFormat.duration(report.credited)) counted: the Elevator raises the offline limit.")
                        .font(.system(size: 10)).foregroundStyle(Theme.gold).multilineTextAlignment(.center)
                }
                Button("Back to digging", action: dismiss)
                    .buttonStyle(.borderedProminent).tint(Theme.bronze)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(14)
            .frame(width: 270)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.bronze.opacity(0.7)))
        }
    }
}
