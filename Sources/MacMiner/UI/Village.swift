import SwiftUI
import MacMinerCore

/// The Village tab: one card per building; a card opens its panel, with a way back. Nothing scrolls.
/// Buildings: Tavern, Forge, Expeditions, Guild Hall, Core Shards, Journal, Museum (workbook §5b, §5f).
struct VillageView: View {
    let model: AppModel
    /// Owned by the popover, so the open building survives a tab switch and a second click
    /// on the Village tab can bring the overview back.
    @Binding var page: Page?

    enum Page: String, CaseIterable, Identifiable {
        case tavern, forge, expeditions, guildHall, shards, journal, museum
        var id: String { rawValue }
        var title: String {
            switch self {
            case .tavern: "Tavern"
            case .forge: "Forge"
            case .expeditions: "Expeditions"
            case .guildHall: "Guild Hall"
            case .shards: "Core Shards"
            case .journal: "Journal"
            case .museum: "Museum"
            }
        }
        var building: Building { Building(rawValue: rawValue)! }
        var art: VillageArt.Building {
            switch self {
            case .tavern: .tavern
            case .forge: .forge
            case .expeditions: .expeditions
            case .guildHall: .guildHall
            case .shards: .shards
            case .journal: .journal
            case .museum: .records
            }
        }
    }

    var body: some View {
        if let current = page {
            VillagePanel(current: current, page: $page, waiting: waiting, closed: closed) {
                switch current {
                case .tavern: TavernView(model: model)
                case .forge: ForgeView(model: model)
                case .expeditions: ExpeditionsView(model: model)
                case .guildHall: GuildHallView(model: model)
                case .shards: ShardsView(model: model)
                case .journal: JournalView(model: model)
                case .museum: MuseumView(model: model)
                }
            }
        } else {
            cards
        }
    }

    /// Why a building can't be entered yet (nil: it can).
    private func closed(_ p: Page) -> String? { model.engine.isOpen(p.building) ? nil : model.engine.opening(of: p.building) }

    /// Whether a building has something for the player: the dot on its card and in the switcher.
    private func waiting(_ p: Page) -> Bool {
        let e = model.engine
        guard e.isOpen(p.building) else { return false }
        switch p {
        case .tavern: return e.canDrinkAle || Hire.allCases.contains { e.canHire($0) } || e.tradeToChoose != nil
        case .forge: return e.bestInlay().map { e.canInlay($0.gem, socket: $0.socket) } ?? false
        case .expeditions: return e.isExpeditionBack || e.canStartExpedition || e.letterToAnswer != nil
        case .guildHall: return e.canRebirth
        case .shards: return ShardNode.allCases.contains { e.canBuy($0) } || MasteryNode.allCases.contains { e.canBuy($0) } || e.isMasteryOpen && e.state.late.mastery == nil
        case .journal: return e.newPages > 0 || e.newDayPage != nil || e.taleWaiting != nil
        case .museum: return Find.allCases.contains { e.canSwap(for: $0) }
        }
    }

    private var expeditionStatus: String {
        let e = model.engine
        guard e.isExpeditionOpen else { return "Hire Maggra at the Tavern · from \(Hire.scout.depth) m" }
        if e.isExpeditionBack { return "Maggra is back with a pack!" }
        if e.letterToAnswer != nil { return "Maggra writes: she has a question" }
        if let x = e.currentExpedition { return "\(x.name) · back in \(NumberFormat.duration(e.state.expeditionRemaining))" }
        return e.canFollowMap ? "Maggra has a map: \(e.state.late.maps[0].name)" : "Maggra is ready to set out"
    }

    private var forgeStatus: String {
        let e = model.engine
        guard e.isForgeOpen else { return "Hire Grenna at the Tavern · from \(Hire.smith.depth) m" }
        let used = (0..<e.socketCount).filter { e.inlay(at: $0) != nil }.count
        return "\(used)/\(e.socketCount) sockets set · gems inlaid in the pickaxe"
    }

    private var tavernStatus: String {
        let e = model.engine
        let ale = e.isAleActive ? "ale flowing, \(NumberFormat.duration(e.state.aleRemaining)) left"
            : e.state.aleCooldown > 0 ? "next round in \(NumberFormat.duration(e.state.aleCooldown))" : "round of ale ready"
        if let h = Hire.allCases.first(where: { e.canHire($0) }) { return "\(h.name.prefix { $0 != " " }) can be hired · \(ale)" }
        if let d = e.tradeToChoose { return "\(d.name.prefix { $0 != " " }) is ready for a trade" }
        let joined = Dwarf.crew.filter { e.hasJoined($0) }
        let levels = joined.reduce(0) { $0 + e.dwarfLevel($1.id) }, top = joined.reduce(0) { $0 + Tavern.maxLevel(dwarf: $1.id) }
        return "Training \(levels)/\(top) · \(ale)"
    }

    private var cards: some View {
        let e = model.engine
        let s = e.state
        return VStack(spacing: 5) {
            VillageCard(art: .tavern, closed: closed(.tavern), title: "Tavern", status: tavernStatus, highlight: waiting(.tavern)) {
                page = .tavern
            }
            VillageCard(art: .forge, closed: closed(.forge), title: "Forge", status: forgeStatus, highlight: waiting(.forge)) {
                page = .forge
            }
            VillageCard(art: .expeditions, closed: closed(.expeditions), title: "Expeditions", status: expeditionStatus,
                        highlight: waiting(.expeditions)) { page = .expeditions }
            VillageCard(art: .guildHall, closed: closed(.guildHall), title: "Guild Hall",
                        status: e.trial.map { "\($0.name) under way · \(NumberFormat.duration(s.late.trialLeft)) left" }
                            ?? (e.canRebirth ? "\(e.rank.title) · Rebirth ready: +\(e.shardsOnOffer) shards"
                                             : "\(e.rank.title) · \(s.maxDepth) of \(Rebirth.minDepth) m to a Rebirth"),
                        highlight: waiting(.guildHall)) { page = .guildHall }
            VillageCard(art: .shards, closed: closed(.shards), title: "Core Shards",
                        status: s.lifetimeShards == 0 ? "Earned with your first Rebirth"
                                                      : "\(s.shards) to spend · +\(Int(Rebirth.passivePerShard * 100) * s.lifetimeShards)% pixels and gems",
                        highlight: waiting(.shards)) { page = .shards }
            HStack(spacing: 5) {
                VillageCard(art: .journal, closed: closed(.journal), title: "Journal",
                            status: e.newPages > 0 ? "\(e.newPages) unread" : e.newDayPage != nil ? "A new page" : e.taleWaiting != nil ? "A story" : s.journal.isEmpty ? "Still blank" : "The crew writes",
                            highlight: waiting(.journal), narrow: true) { page = .journal }
                VillageCard(art: .records, closed: closed(.museum), title: "Museum", status: "\(e.findsOwned)/\(Find.allCases.count) finds", highlight: waiting(.museum), narrow: true) { page = .museum }
            }
        }
        .padding(.horizontal, Space.edge).padding(.vertical, 8)
    }
}

/// A building of the Village, as a full-width card.
/// A building card: its HD-2D diorama, the name and what it has for you.
private struct VillageCard: View {
    let art: VillageArt.Building
    /// When it opens, for a building with nothing in it yet.
    let closed: String?
    let title: String
    let status: String
    let highlight: Bool
    /// Two in a row: no chevron.
    var narrow = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                BuildingDiorama(art: art)
                    .frame(width: 56)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .saturation(closed == nil ? 1 : 0.2)
                .padding(.vertical, 3)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.system(size: 13, weight: .bold))
                    Text(closed ?? status).font(.system(size: 10)).foregroundStyle(highlight ? Theme.brass : Theme.muted).lineLimit(1)
                }
                Spacer(minLength: 4)
                if highlight { Circle().fill(Theme.bronze).frame(width: 7, height: 7) }
                if !narrow, closed == nil { Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.muted) }
            }
            .padding(.leading, 5).padding(.trailing, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Theme.raised.opacity(0.5), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Theme.line.opacity(0.6)))
            .opacity(closed == nil ? 1 : 0.55)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(closed != nil)
    }
}

/// An HD-2D diorama: the building in crisp pixels (one sprite pixel per screen pixel on Retina) in front of a
/// dusk landscape blurred for depth of field, with a warm light behind it, a soft bloom and a vignette.
private struct BuildingDiorama: View {
    let art: VillageArt.Building

    var body: some View {
        let sprite = VillageArt.sprites[art]!
        ZStack(alignment: .bottom) {
            Image(nsImage: IconCache.image(VillageArt.backdrop)).interpolation(.none).resizable()
                .blur(radius: 1.1)
            RadialGradient(colors: [Theme.bronze.opacity(0.28), .clear], center: .init(x: 0.5, y: 0.62),
                           startRadius: 0, endRadius: 26)
            PixelIcon(image: sprite, scale: 0.5).padding(.bottom, 1)
                .blur(radius: 2.5).opacity(0.55).blendMode(.screen)
            PixelIcon(image: sprite, scale: 0.5).padding(.bottom, 1)
            RadialGradient(colors: [.clear, Theme.crust.opacity(0.55)], center: .center, startRadius: 14, endRadius: 36)
        }
        .compositingGroup()
    }
}

/// A Village panel: the way back, the building's name and a switcher to jump to any other
/// building without going back to the overview; then the building's content.
private struct VillagePanel<Content: View>: View {
    let current: VillageView.Page
    @Binding var page: VillageView.Page?
    let waiting: (VillageView.Page) -> Bool
    let closed: (VillageView.Page) -> String?
    @ViewBuilder let content: Content

    /// The same in every building: jumping between them moves nothing but the content.
    static var headerHeight: CGFloat { 42 }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, Space.edge)
                .frame(height: Self.headerHeight)
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var backButton: some View {
        Button { page = nil } label: {
            HStack(spacing: 5) {
                Image(systemName: "chevron.left").font(.system(size: 10, weight: .bold))
                Text("Village")
            }
            .font(.system(size: 11.5, weight: .semibold))
            .lineLimit(1).fixedSize()
            .padding(.horizontal, 12).frame(height: 28)
            .foregroundStyle(Theme.text)
            .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .keyboardShortcut("[", modifiers: .command)
        .help("Back to the Village (⌘[)")
    }

    /// A roomy back button and the title; mini buildings on the right jump straight to another one.
    private var header: some View {
        HStack(spacing: 8) {
            backButton
            Text(current.title).font(.system(size: 13, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 2)
            HStack(spacing: 2) {
                ForEach(VillageView.Page.allCases) { p in jump(p, size: CGSize(width: 22, height: 28)) }
            }
        }
    }

    private func jump(_ p: VillageView.Page, size: CGSize) -> some View {
        let on = p == current, closed = closed(p)
        return Button { page = p } label: {
            PixelIcon(image: VillageArt.sprites[p.art]!, scale: 0.28)
                .saturation(on ? 1 : closed == nil ? 0.55 : 0).opacity(on ? 1 : closed == nil ? 0.8 : 0.3)
                .frame(width: size.width, height: size.height)
                .background(on ? Theme.iron : Theme.bg, in: RoundedRectangle(cornerRadius: 6))
                .overlay(alignment: .topTrailing) {
                    if waiting(p) && !on { Circle().fill(Theme.bronze).frame(width: 6, height: 6).padding(3) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(closed != nil && !on)
        .help(closed.map { "\(p.title): \($0.prefix(1).lowercased() + $0.dropFirst())" } ?? p.title)
        .accessibilityLabel(p.title)
    }
}

// MARK: - Tavern

/// Training the crew, hiring specialists, the Round of ale.
struct TavernView: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: Space.gap) {
            ForEach(Dwarf.crew) { d in DwarfRow(model: model, dwarf: d).frame(maxHeight: .infinity) }
            // Specialists are hired once: three tiles side by side leave the rows room to breathe.
            HStack(spacing: Space.gap) {
                ForEach(Hire.allCases) { h in HireTile(model: model, hire: h) }
            }
            .frame(height: 74)
            AleBar(model: model).frame(maxHeight: .infinity)
        }
        .padding(.horizontal, Space.edge).padding(.bottom, 8)
    }
}

/// A plate button with a pixel price, the same size as the Shop's.
private struct PriceButton: View {
    let text: String
    var pixels = true
    /// Gem price instead of pixels.
    var gems = false
    let enabled: Bool
    /// 0...1 of the price already saved, for the filling plate.
    var progress: Double = 0
    var minWidth: CGFloat = 76
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if pixels {
                PricePlate(icon: gems ? Sprites.gemIcon : Sprites.nugget, text: text, affordable: enabled, progress: progress, minWidth: minWidth)
            } else {
                Text(text).font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.muted).frame(minWidth: minWidth, minHeight: 24)
            }
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
    }
}

private struct TavernRow<Icon: View, Detail: View, Trailing: View>: View {
    let title: String
    let badge: String?
    var note: String? = nil
    var dimmed = false
    @ViewBuilder let icon: Icon
    @ViewBuilder let detail: Detail
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 8) {
            icon
                .frame(width: 26, height: 26)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.line))
                .saturation(dimmed ? 0 : 1).opacity(dimmed ? 0.45 : 1)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text(title).font(.system(size: 11, weight: .bold)).lineLimit(1)
                    if let badge { LevelChip(text: badge) }
                    if let note { Text(note).font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Theme.brass).lineLimit(1).fixedSize() }
                }
                detail.font(.system(size: 9.5)).lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: 4)
            trailing
        }
        .padding(.horizontal, 5).padding(.vertical, 2)
        .frame(maxHeight: .infinity)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}

private struct DwarfRow: View {
    let model: AppModel
    let dwarf: Dwarf

    var body: some View {
        let e = model.engine
        let joined = e.hasJoined(dwarf)
        let maxed = e.isMaxed(dwarf)
        let l = e.dwarfLevel(dwarf.id)
        let p = e.trainingPreview(dwarf)
        let ability = DwarfAbility.of(dwarf: dwarf.id)
        // With a trade beside it the first name is enough.
        TavernRow(title: e.trade(of: dwarf.id) == nil ? dwarf.name : String(dwarf.name.prefix { $0 != " " }), badge: joined ? "Lv \(l)/\(Tavern.maxLevel(dwarf: dwarf.id))" : nil,
                  note: e.trade(of: dwarf.id)?.name, dimmed: !joined) {
            PixelIcon(image: Sprites.dwarfFaces[dwarf.id], scale: 1)
        } detail: {
            if !joined {
                Text("\(ability.name), \(e.abilityText(dwarf)) · joins at Crew Lv \(dwarf.joinsAtSquadLevel)").foregroundStyle(Theme.muted)
            } else {
                HStack(spacing: 3) {
                    Text("\(ability.name) · \(e.abilityText(dwarf))").foregroundStyle(Theme.muted)
                    Text(p.before).foregroundStyle(Theme.muted)
                    if !maxed {
                        Image(systemName: "arrow.right").font(.system(size: 6, weight: .bold)).foregroundStyle(Theme.muted)
                        Text(p.after).foregroundStyle(Theme.brass).fontWeight(.bold)
                        if let g = p.gain { Text("+\(NumberFormat.percent(g))").foregroundStyle(Theme.green).fontWeight(.semibold) }
                    }
                }
                .monospacedDigit()
            }
        } trailing: {
            if e.canPickTrade(dwarf) {
                // At the top: the training is over, the trade begins.
                let new = e.trade(of: dwarf.id) == nil
                Button(new ? "Pick a trade" : "Change") { model.card = .trade(dwarf.id) }
                    .buttonStyle(PlateButtonStyle(kind: new ? .primary : .secondary)).frame(minWidth: 76)
                    .accessibilityLabel(new ? "Pick a trade for \(dwarf.name)" : "Change the trade of \(dwarf.name)")
            } else {
            PriceButton(text: maxed ? "Max" : NumberFormat.short(e.trainingCost(dwarf)), pixels: !maxed, enabled: e.canTrain(dwarf),
                        progress: (e.state.pixels / e.trainingCost(dwarf)).doubleValue) {
                model.train(dwarf)
            }
            .opacity(joined ? 1 : 0.4)
            .accessibilityLabel(maxed ? "\(dwarf.name), fully trained" : "Train \(dwarf.name) for \(NumberFormat.short(e.trainingCost(dwarf))) pixels")
            .help(maxed && e.trade(of: dwarf.id) == nil ? "Picks a trade after \(e.rebirthsForTrade(dwarf)) Rebirths" : "")
            }
        }
    }
}

/// A specialist: who, what they bring, and the price or the state. Always three lines, so a hire moves nothing.
private struct HireTile: View {
    let model: AppModel
    let hire: Hire

    private var brings: String {
        switch hire {
        case .smith: "Opens the Forge"
        case .lamplighter: "+2% gems, longer veins"
        case .scout: "Leads expeditions"
        }
    }

    var body: some View {
        let e = model.engine
        let hired = e.isHired(hire)
        let reached = e.state.maxDepth >= hire.depth
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                PixelIcon(image: hire == .smith ? Sprites.hammerIcon : hire == .scout ? Sprites.mapIcon : Sprites.shopIcons[.lantern]!, scale: 1.4)
                    .frame(width: 22, height: 22)
                    .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.line))
                    .saturation(hired || reached ? 1 : 0).opacity(hired || reached ? 1 : 0.45)
                VStack(alignment: .leading, spacing: 0) {
                    Text(hire.name.prefix { $0 != " " }).font(.system(size: 11, weight: .bold))
                    Text(hire.role).font(.system(size: 9)).foregroundStyle(Theme.muted)
                }
            }
            Text(brings).font(.system(size: 9.5)).minimumScaleFactor(0.85)
                .foregroundStyle(hired ? Theme.text.opacity(0.85) : Theme.muted)
                .frame(height: 12)
            Group {
                if hired {
                    Label("Hired", systemImage: "checkmark").font(.system(size: 9.5, weight: .bold)).foregroundStyle(Theme.green)
                } else if !reached {
                    Text("from \(hire.depth) m").font(.system(size: 9.5, weight: .semibold)).foregroundStyle(Theme.muted)
                } else {
                    Button { model.hire(hire) } label: {
                        PricePlate(icon: Sprites.nugget, text: NumberFormat.short(hire.cost), affordable: e.canHire(hire),
                                   progress: (e.state.pixels / hire.cost).doubleValue, height: 20, minWidth: 96)
                    }
                    .buttonStyle(PressStyle())
                    .disabled(!e.canHire(hire))
                    .accessibilityLabel("Hire \(hire.name) for \(NumberFormat.short(hire.cost)) pixels")
                }
            }
            .frame(height: 20)
        }
        .lineLimit(1)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
        .help("\(hire.name): \(hire.effect)")
    }
}

private struct AleBar: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        let s = e.state
        TavernRow(title: "Round of ale", badge: e.isAleActive ? "×\(Int(e.aleStrength))" : nil) {
            PixelIcon(image: Sprites.mugIcon, scale: 1.7)
        } detail: {
            if e.isAleActive {
                Text("Pixels ×\(Int(e.aleStrength)) for \(NumberFormat.duration(s.aleRemaining)) more").foregroundStyle(Theme.brass)
            } else {
                Text("Pixels ×\(Int(e.aleStrength)) for \(Int((e.aleDuration / 60).rounded())) min, for \(Int(Tavern.aleCostSeconds / 60)) min of income")
                    .foregroundStyle(Theme.muted)
            }
        } trailing: {
            if e.isAleActive || s.aleCooldown > 0 {
                Text(e.isAleActive ? "Cheers!" : "in \(NumberFormat.duration(s.aleCooldown))")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.muted)
                    .frame(minWidth: 76)
            } else {
                PriceButton(text: NumberFormat.short(e.aleCost), enabled: e.canDrinkAle, progress: (e.state.pixels / e.aleCost).doubleValue) { model.drinkAle() }
                    .accessibilityLabel("Buy a round of ale for \(NumberFormat.short(e.aleCost)) pixels")
            }
        }
    }
}

// MARK: - Forge

/// Sockets of the pickaxe, then the six gems: inlay, raise a grade or swap in the selected socket.
struct ForgeView: View {
    let model: AppModel
    @State private var selected: Int?

    var body: some View {
        let e = model.engine
        if !e.isForgeOpen {
            VStack(spacing: 8) {
                PixelIcon(image: VillageArt.sprites[.forge]!, scale: 1).saturation(0.3).opacity(0.7)
                Text("The Forge is cold").font(.system(size: 13, weight: .bold))
                Text("Hire \(Hire.smith.name), the Smith, at the Tavern (from \(Hire.smith.depth) m). She inlays the gems you find in the pickaxe: every type gives its own bonus, and inlays are kept through the Rebirth.")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24).frame(maxHeight: .infinity)
        } else {
            let socket = min(selected ?? defaultSocket(e), e.socketCount - 1)
            VStack(spacing: 4) {
                SocketStrip(model: model, selected: socket) { selected = $0 }
                SocketInfo(model: model, socket: socket)
                ForEach(GemType.allCases) { g in GemRow(model: model, gem: g, socket: socket).frame(maxHeight: .infinity) }
            }
            .padding(.horizontal, Space.edge).padding(.bottom, 8)
        }
    }

    /// The first empty socket, or the first one.
    private func defaultSocket(_ e: GameEngine) -> Int {
        (0..<e.socketCount).first { e.inlay(at: $0) == nil } ?? 0
    }
}

private struct SocketStrip: View {
    let model: AppModel
    let selected: Int
    let select: (Int) -> Void

    var body: some View {
        let e = model.engine
        HStack(spacing: 6) {
            ForEach(0..<Forge.maxSockets, id: \.self) { i in
                let open = i < e.socketCount
                let set = e.inlay(at: i)
                Button { if open { select(i) } } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6).fill(i == selected ? AnyShapeStyle(Theme.iron) : AnyShapeStyle(Theme.ironPlate))
                        if let set {
                            VStack(spacing: 1) {
                                PixelIcon(image: Sprites.gemIcon(set.gem), scale: 2)
                                Text(roman(set.grade)).font(.system(size: 8, weight: .heavy, design: .serif)).foregroundStyle(Theme.brass)
                            }
                        } else if open {
                            Circle().stroke(i == selected ? Theme.muted : Theme.iron, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])).frame(width: 14, height: 14)
                        } else {
                            Image(systemName: "lock.fill").font(.system(size: 10)).foregroundStyle(Theme.iron)
                        }
                    }
                    .frame(maxWidth: .infinity).frame(height: 38)
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .disabled(!open)
                .accessibilityLabel(open ? (set.map { "Socket \(i + 1): \($0.gem.name) grade \($0.grade)" } ?? "Socket \(i + 1): empty")
                                         : "Socket \(i + 1): locked")
            }
        }
    }

    private func roman(_ n: Int) -> String {
        ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][min(max(n, 1), 10) - 1]
    }
}

private struct SocketInfo: View {
    let model: AppModel
    let socket: Int

    var body: some View {
        let e = model.engine
        HStack(spacing: 6) {
            if let set = e.inlay(at: socket) {
                Text("Socket \(socket + 1): \(set.gem.name) grade \(set.grade)").font(.system(size: 10, weight: .semibold))
                Spacer()
                Button { model.emptySocket(socket) } label: {
                    HStack(spacing: 3) {
                        Text("Empty").font(.system(size: 10, weight: .semibold))
                        Text("+\(NumberFormat.short((Forge.spent(set) * model.engine.refundShare).floored))").font(.system(size: 10).monospacedDigit()).opacity(0.75)
                        PixelIcon(image: Sprites.gemIcon, scale: 1)
                    }
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .foregroundStyle(Theme.text)
                    .background(Theme.raised, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.line))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Empty socket \(socket + 1), half the gems back")
            } else {
                Text("Socket \(socket + 1) is empty: pick a gem").font(.system(size: 10, weight: .semibold))
                Spacer()
                if e.socketCount < Forge.maxSockets, let tier = PickaxeTier(rawValue: e.socketCount) {
                    Text("Next socket: \(tier.name) pickaxe").font(.system(size: 9.5)).foregroundStyle(Theme.muted)
                }
            }
        }
        .frame(height: 20)
        .padding(.horizontal, 4)
    }
}

private struct GemRow: View {
    let model: AppModel
    let gem: GemType
    let socket: Int

    var body: some View {
        let e = model.engine
        let held = e.inlay(at: socket)
        let missing = e.findsMissing(gem, socket: socket)
        let p = e.inlayPreview(gem, socket: socket)
        let found = e.state.gemsFound[gem, default: 0]
        let verb = held?.gem == gem ? "Grade \(e.nextGrade(gem, socket: socket))" : (held == nil ? "Inlay" : "Swap")
        HStack(spacing: 6) {
            PixelIcon(image: Sprites.gemIcon(gem), scale: 1.6)
                .frame(width: 22, height: 22)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Theme.line))
                .saturation(found == 0 ? 0 : 1).opacity(found == 0 ? 0.45 : 1)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(gem.name).font(.system(size: 11, weight: .bold))
                    Text("\(found) found · \(e.inlaidGrades(gem))/\(e.supportedGrades(gem)) grades")
                        .font(.system(size: 9).monospacedDigit()).foregroundStyle(Theme.muted)
                }
                HStack(spacing: 3) {
                    if missing > 0 {
                        Text(Forge.bonusText(gem) + " per grade").foregroundStyle(Theme.muted)
                    } else {
                        Text(Forge.bonusStat(gem)).foregroundStyle(Theme.muted)
                        Text(p.before).foregroundStyle(Theme.muted)
                        Image(systemName: "arrow.right").font(.system(size: 6, weight: .bold)).foregroundStyle(Theme.muted)
                        Text(p.after).foregroundStyle(Theme.brass).fontWeight(.bold)
                    }
                }
                .font(.system(size: 9.5).monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer(minLength: 4)
            if missing > 0 {
                Text("find \(missing) more").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.muted)
                    .frame(minWidth: 88)
            } else {
                PriceButton(text: "\(verb) \(NumberFormat.short(e.inlayCost(gem, socket: socket)))", gems: true,
                            enabled: e.canInlay(gem, socket: socket),
                            progress: (e.state.gems / e.inlayCost(gem, socket: socket)).doubleValue, minWidth: 88) { model.inlay(gem, socket: socket) }
                    .accessibilityLabel("\(verb) \(gem.name) in socket \(socket + 1) for \(NumberFormat.short(e.inlayCost(gem, socket: socket))) gems")
            }
        }
        .padding(.horizontal, 5)
        .frame(maxHeight: .infinity)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}

// MARK: - Expeditions

/// Maggra's expeditions: send her away, open the pack when she is back.
struct ExpeditionsView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        if !e.isExpeditionOpen {
            VStack(spacing: 8) {
                PixelIcon(image: VillageArt.sprites[.expeditions]!, scale: 1).saturation(0.3).opacity(0.7)
                Text("No one to lead the way").font(.system(size: 13, weight: .bold))
                Text("Hire \(Hire.scout.name), the Scout, at the Tavern (from \(Hire.scout.depth) m). She goes away for 1 to 8 hours, even with your Mac off, and comes back with rare gems for the Forge.")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24).frame(maxHeight: .infinity)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("Rare gems only, worth their value at your deepest point (\(e.state.deepestEver) m). On longer trips Maggra writes home with a question, and some answers lead to a map.")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
                if let x = e.currentExpedition {
                    ExpeditionStatus(model: model, expedition: x).frame(maxHeight: .infinity)
                } else {
                    ForEach(Expedition.usual) { x in ExpeditionRow(model: model, expedition: x).frame(maxHeight: .infinity) }
                    if let map = e.state.late.maps.first { MapRow(model: model, place: map).frame(maxHeight: .infinity) }
                }
                CollectionStrip(model: model)
            }
            .padding(.horizontal, Space.edge).padding(.bottom, 8)
        }
    }
}

private struct ExpeditionRow: View {
    let model: AppModel
    let expedition: Expedition

    var body: some View {
        TavernRow(title: expedition.name, badge: "\(Int(expedition.length / 3600)) h") {
            Image(systemName: expedition == .night ? "moon.stars.fill" : expedition == .deep ? "mountain.2.fill" : "figure.walk")
                .font(.system(size: 13)).foregroundStyle(Theme.bronze)
        } detail: {
            Text("\(model.engine.finds(of: expedition)) rare gems · \(String(format: "%.3g", Double(model.engine.finds(of: expedition)) / (expedition.length / 3600))) an hour")
                .foregroundStyle(Theme.muted)
        } trailing: {
            Button("Send") { model.startExpedition(expedition) }
                .buttonStyle(PlateButtonStyle(kind: .primary))
                .disabled(!model.engine.canStartExpedition)
                .accessibilityLabel("Send Maggra on the \(expedition.name), \(NumberFormat.duration(expedition.length))")
        }
    }
}

/// A map to follow: it goes before the usual trips, and says what is at the end.
private struct MapRow: View {
    let model: AppModel
    let place: Place

    var body: some View {
        let e = model.engine, n = e.state.late.maps.count
        TavernRow(title: "Map: \(place.name)", badge: "\(Int(Expedition.map.length / 3600)) h", note: n > 1 ? "+\(n - 1) more" : nil) {
            PixelIcon(image: Sprites.mapIcon, scale: 1.7)
        } detail: {
            Text(place.prize + ", and \(e.finds(of: .map)) rare gems").foregroundStyle(Theme.brass)
        } trailing: {
            Button("Follow it") { model.followMap() }
                .buttonStyle(PlateButtonStyle(kind: .primary)).disabled(!e.canFollowMap)
                .accessibilityLabel("Send Maggra to the \(place.name)")
        }
    }
}

private struct ExpeditionStatus: View {
    let model: AppModel
    let expedition: Expedition

    var body: some View {
        let e = model.engine
        let back = e.isExpeditionBack
        VStack(spacing: 10) {
            Group {
                if back { Image(systemName: "shippingbox.fill").font(.system(size: 28)).foregroundStyle(Theme.bronze) }
                else { PixelIcon(image: VillageArt.sprites[.expeditions]!, scale: 1) }
            }
            Text(back ? "Maggra is back from the \(expedition.name)!" : "Maggra is on the \(e.state.late.followed.map { "trail of the " + $0.name } ?? expedition.name)")
                .font(.system(size: 13, weight: .bold))
            if back {
                Button { model.claimExpedition() } label: {
                    Text("Open the pack").font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 18).frame(minHeight: 28)
                        .foregroundStyle(Theme.onAccent)
                        .background(Theme.brassPlate, in: RoundedRectangle(cornerRadius: 7))
                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.plateEdge))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
            } else {
                let done = 1 - e.state.expeditionRemaining / expedition.length
                ProgressBar(fraction: done).padding(.horizontal, 40)
                Text("Back in \(NumberFormat.duration(e.state.expeditionRemaining)) with \(e.finds(of: expedition)) rare gems\(e.state.late.answer > 0 ? ", and what your answer brings" : "")")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted)
                if e.letterToAnswer != nil {
                    Button { model.card = .letter } label: { Label("Read her letter", systemImage: "envelope.fill") }
                        .buttonStyle(PlateButtonStyle(kind: .primary))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line.opacity(0.5)))
    }
}

/// The rare part of the collection, which feeds the Forge's grades.
private struct CollectionStrip: View {
    let model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Text("Collection").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.gold)
            ForEach([GemType.sapphire, .emerald, .amethyst, .diamond]) { g in
                HStack(spacing: 3) {
                    PixelIcon(image: Sprites.gemIcon(g), scale: 1.2)
                    Text("\(model.engine.state.gemsFound[g, default: 0])").font(.system(size: 10, weight: .bold).monospacedDigit())
                }
            }
            Spacer()
        }
        .padding(.horizontal, 4).frame(height: 18)
    }
}

// MARK: - Shared

struct ProgressBar: View {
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

struct ShardTile: View {
    let model: AppModel
    let node: ShardNode

    var body: some View {
        let e = model.engine
        let l = e.shardLevel(node)
        let maxed = node.isMaxed(level: l)
        let can = e.canBuy(node)
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(node.name).font(.system(size: 11, weight: .bold)).lineLimit(1)
                Spacer(minLength: 2)
                LevelChip(text: node.maxLevel.map { "Lv \(l)/\($0)" } ?? "Lv \(l)")
            }
            HStack(spacing: 6) {
                Text(maxed ? node.effect(level: l) : node.change(from: l))
                    .font(.system(size: 9.5).monospacedDigit()).foregroundStyle(Theme.muted)
                    .lineLimit(2).minimumScaleFactor(0.85)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { model.buyShard(node) } label: { ShardPrice(text: maxed ? "Max" : "\(node.cost(level: l))", can: can, shard: !maxed) }
                .buttonStyle(PressStyle())
                .disabled(!can)
                .accessibilityLabel(maxed ? "\(node.name), maxed" : "Buy \(node.name) for \(node.cost(level: l)) Core Shards")
            }
            .frame(height: 26)
        }
        .padding(.leading, Space.inset).padding(.trailing, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}

/// The plate behind a group of facts (Guild Hall, Museum).
struct GroupPlate: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 10).padding(.vertical, 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}
