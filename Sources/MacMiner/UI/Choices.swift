import SwiftUI
import MacMinerCore

/// What can open over the scene. Nothing opens by itself except the moments, and those only with the popover open.
enum SceneCard: Equatable {
    case gift, fork, road(UpgradeID), visit, orders, gifts, trade(Int), letter, ancient, trial
}

/// Big news worth a pause: shown one at a time, until a click.
enum Moment: Equatable {
    case relic(Relic)
    case oath(Oath, shards: Int)
    case shaft(number: Int, shards: Int)
    case collection(FindSet)
    case rank(GuildRank)
    case trial(Trial, depth: Int, record: Bool, medals: Int, shards: Int)
}

/// The buttons at the sides of the shaft: a choice that waits on the left, a visitor on the right. Each side has 140
/// points: the middle stays free for the guardians' faces and the weak spots.
struct SceneActions: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        HStack(spacing: 6) {
            if e.giftOffer != nil {
                button(e.giftsWaiting > 1 ? "\(e.giftsWaiting) gifts to choose" : "A guardian's gift", "gift.fill", .primary) { model.card = .gift }
            } else if e.forkOffer != nil {
                button("The shaft forks", "arrow.triangle.branch", .primary) { model.card = .fork }
            } else if let id = e.pathToChoose {
                button("Choose a road", "signpost.right.fill", .primary) { model.card = .road(id) }
            } else if e.letterToAnswer != nil {
                button("Maggra writes", "envelope.fill", .primary) { model.card = .letter }
            } else if let d = e.tradeToChoose {
                button("A trade for \(d.name)", "hammer.fill", .primary) { model.card = .trade(d.id) }
            } else if e.isMasteryOpen, e.state.late.mastery == nil {
                button("Pick a mastery", "rhombus.fill", .primary) { model.shardPart = .mastery; model.visit(.shards) }
            } else if e.isAncientNear {
                button(e.isAncient ? "Its weak sides" : "Prepare the crew", "shield.lefthalf.filled", .secondary) { model.card = .ancient }
            }
            Spacer(minLength: 0)
            if let v = e.visit {
                button(v == .mole ? "A polite mole" : v.name, v == .mole ? "suitcase.fill" : v == .grotto ? "sparkle" : "lightbulb.fill", .secondary) { model.card = .visit }
            } else if let t = e.trial {
                button("\(t.name) · \(NumberFormat.duration(e.state.late.trialLeft))", "hourglass", .secondary) { model.card = .trial }
            }
        }
    }

    private func button(_ text: String, _ icon: String, _ kind: PlateButtonStyle.Kind, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(text, systemImage: icon) }
            .buttonStyle(PlateButtonStyle(kind: kind, compact: true))
            .transition(.scale(scale: 0.8).combined(with: .opacity))
    }
}

/// The card over the scene, on a plate of its own.
struct SceneCardView: View {
    let model: AppModel
    let card: SceneCard

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch card {
            case .gift: gift
            case .orders: orders
            case .gifts: GiftShelf(model: model, close: { model.card = nil })
            case .fork: fork
            case .road(let id): road(id)
            case .visit: visit
            case .trade(let id): trade(Dwarf.crew[id])
            case .letter: letter
            case .ancient: AncientCard(model: model) { header($0, $1) }
            case .trial: trial
            }
        }
        .padding(12)
        .frame(width: 344)
        .background(Theme.panel.opacity(0.97), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.bronze.opacity(0.7)))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.crust.opacity(0.45).contentShape(Rectangle()).onTapGesture { model.card = nil })
    }

    private func header(_ title: String, _ sub: String) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .bold))
                Text(sub).font(.system(size: 10)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Button { model.card = nil } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.muted)
                    .frame(width: 18, height: 18).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Decide later")
        }
    }

    private func option(_ name: String, good: String, bad: String?, height: CGFloat? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                Text(name).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.brass)
                line("plus.circle.fill", good, Theme.green)
                if let bad { line("minus.circle.fill", bad, Theme.copper) }
                Spacer(minLength: 0)
            }
            .padding(9)
            .frame(maxWidth: .infinity, minHeight: height ?? (bad == nil ? 62 : 98), maxHeight: height ?? (bad == nil ? 62 : 98), alignment: .topLeading)
            .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(name): \(good)\(bad.map { ", but \($0)" } ?? "")")
    }

    private func line(_ icon: String, _ text: String, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: icon).font(.system(size: 8)).foregroundStyle(color)
            Text(text).font(.system(size: 10.5, weight: .medium)).fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var gift: some View {
        let e = model.engine
        if let offer = e.giftOffer {
            header(e.giftsWaiting > 1 ? "Gifts of the guardians · \(e.giftsWaiting) to choose" : "The guardian left something", "Take one. It lasts until the next Rebirth.")
            VStack(spacing: 5) {
                ForEach(offer) { g in
                    Button { model.choose(g) } label: { giftRow(g, height: offer.count > 3 ? 33 : 42) }.buttonStyle(PressStyle()).accessibilityLabel("\(g.name): \(g.effect)")
                }
            }
            if !e.state.gifts.isEmpty {
                HStack(spacing: 3) {
                    Text("You hold").font(.system(size: 10)).foregroundStyle(Theme.muted).padding(.trailing, 3)
                    ForEach(e.state.gifts) { PixelIcon(image: GiftArt.icons[$0]!, scale: 1.15).help("\($0.name): \($0.effect)") }
                }
                .frame(height: 14)
            }
        }
    }

    private func giftRow(_ g: Gift, height: CGFloat) -> some View {
        HStack(spacing: 10) {
            PixelIcon(image: GiftArt.icons[g]!, scale: 2).frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: height > 40 ? 2 : 0) {
                HStack(spacing: 6) {
                    Text(g.name).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.brass)
                    // A pair already in the book: say it before the choice, not after.
                    if let c = model.engine.comboCompleted(by: g) {
                        Label(c.name, systemImage: "link").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.green)
                            .help("With a gift you hold: \(c.effect)")
                    }
                }
                Text(g.effect).font(.system(size: 10.5, weight: .medium))
            }
            .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(height: height)
        .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
        .contentShape(Rectangle())
    }

    private var orders: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Crew orders", "Change them whenever you like, as often as you like.")
            ForEach([[CrewOrder.steady, .dig], [.haul, .prospect]], id: \.self) { row in
                HStack(spacing: 8) { ForEach(row) { orderTile($0) } }
            }
        }
    }

    private func orderTile(_ o: CrewOrder) -> some View {
        let on = model.engine.state.order == o
        return Button { model.give(o) } label: {
            HStack(alignment: .top, spacing: 8) {
                PixelIcon(image: GiftArt.icon(o), scale: 1.8).frame(width: 24, height: 24)
                VStack(alignment: .leading, spacing: 3) {
                    Text(o.name).font(.system(size: 12, weight: .bold)).foregroundStyle(on ? Theme.onAccent : Theme.brass)
                    Text(o.good).fontWeight(.semibold).foregroundStyle(on ? Theme.onAccent : Theme.green)
                    if let bad = o.bad { Text(bad).foregroundStyle(on ? Theme.onAccent : Theme.copper) }
                }
                .font(.system(size: 10.5)).lineLimit(1).minimumScaleFactor(0.9)
                Spacer(minLength: 0)
            }
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 64, maxHeight: 64, alignment: .topLeading)
            .background(on ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.ironPlate), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(o.name): \(o.good)\(o.bad.map { ", " + $0 } ?? "")")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private var fork: some View {
        let e = model.engine
        if let offer = e.forkOffer {
            header("The shaft forks", "\(offer.count == 2 ? "Two" : "Three") tunnels through the \(e.biome.name)\(e.biome.endDepth.map { ", down to \($0) m" } ?? ""). Which way?")
            HStack(spacing: 8) {
                ForEach(offer) { t in option(t.name, good: t.good, bad: t.bad, height: offer.count > 2 ? 112 : nil) { model.choose(t) } }
            }
            Button("Neither: keep to the main shaft") { model.choose(Tunnel.mainShaft) }
                .buttonStyle(PlateButtonStyle(compact: true)).frame(maxWidth: .infinity)
        }
    }

    // MARK: Trades

    private func trade(_ d: Dwarf) -> some View {
        let e = model.engine, now = e.trade(of: d.id)
        return Group {
            header("\(d.name): \(now == nil ? "time for a trade" : "\(now!.name)")",
                   now == nil ? "Fully trained. Now a trade, kept through the Rebirth."
                              : "At the top again: the trade can change now.")
            HStack(spacing: 8) { ForEach(Trade.of(dwarf: d.id)) { t in tradeTile(t, on: now == t) } }
        }
    }

    private func tradeTile(_ t: Trade, on: Bool) -> some View {
        let e = model.engine
        return Button { if on { model.card = nil } else { model.choose(t) } } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(t.name).font(.system(size: 12, weight: .bold)).foregroundStyle(on ? Theme.onAccent : Theme.brass)
                Text(t.effect).font(.system(size: 10.5, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                // Every trade has two friends: lit when they are already in the crew.
                ForEach(TradePair.allCases.filter { $0.trades.0 == t || $0.trades.1 == t }) { p in
                    let friend = p.trades.0 == t ? p.trades.1 : p.trades.0, here = e.has(friend)
                    VStack(alignment: .leading, spacing: 0) {
                        Label("with the \(friend.name)", systemImage: here ? "link" : "link.badge.plus").font(.system(size: 9, weight: .bold))
                        Text(p.effect).font(.system(size: 9)).lineLimit(1).minimumScaleFactor(0.9)
                    }
                    .foregroundStyle(on ? Theme.onAccent : here ? Theme.green : Theme.muted)
                }
            }
            .foregroundStyle(on ? Theme.onAccent : Theme.text)
            .padding(9)
            .frame(maxWidth: .infinity, minHeight: 122, maxHeight: 122, alignment: .topLeading)
            .background(on ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.ironPlate), in: RoundedRectangle(cornerRadius: 7))
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(t.name): \(t.effect)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    // MARK: Letters

    @ViewBuilder private var letter: some View {
        if let l = model.engine.letterToAnswer {
            header("Maggra writes from the \(model.engine.currentExpedition?.name ?? "road")", "No hurry: without an answer she does what she had planned.")
            Text(l.text).font(.system(size: 11.5)).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 9).padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: 7))
            HStack(spacing: 8) {
                ForEach(0..<2, id: \.self) { i in option(l.options[i].name, good: l.options[i].detail, bad: nil) { model.answer(i) } }
            }
        }
    }

    // MARK: Special shafts

    @ViewBuilder private var trial: some View {
        let e = model.engine
        if let t = e.trial {
            let goal = t.goals.first { $0 > max(e.best(t), e.state.maxDepth) }
            header(t.name, "\(t.rule). The real shaft goes on without you, at its own pace.")
            HStack(spacing: 0) {
                fact("Now", "\(e.state.maxDepth) m")
                fact("Record", e.best(t) > 0 ? "\(e.best(t)) m" : "none yet")
                fact(goal == nil ? "Medals" : "Next medal", goal.map { "\($0) m" } ?? "all five")
                fact("Time left", NumberFormat.duration(e.state.late.trialLeft))
            }
            .padding(.vertical, 8).background(Theme.bg, in: RoundedRectangle(cornerRadius: 7))
            HStack(spacing: 8) {
                Button("Keep digging") { model.card = nil }.buttonStyle(PlateButtonStyle(kind: .primary))
                Button("Stop here and write it down") { model.endTrial() }.buttonStyle(PlateButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
            Text(name).font(.system(size: 9.5)).foregroundStyle(Theme.muted)
        }
        .lineLimit(1).frame(maxWidth: .infinity)
    }

    @ViewBuilder private func road(_ id: UpgradeID) -> some View {
        header("\(UpgradeSpec.spec(id).name): two roads", "At level \(ToolPath.level) a tool learns one more thing. It lasts until the next Rebirth.")
        HStack(spacing: 8) {
            ForEach(ToolPath.roads(of: id)) { p in option(p.name, good: p.effect, bad: nil) { model.choose(p) } }
        }
    }

    @ViewBuilder private var visit: some View {
        let e = model.engine
        if let v = e.visit {
            let offer = e.moleOffer
            header(v.name, words(v) + (v == .stranger ? "" : " Here for another \(NumberFormat.duration(e.state.visitRemaining))."))
            HStack(spacing: 8) {
                if v == .mole {
                    PixelIcon(image: Sprites.gemIcon(offer.gem), scale: 2)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(offer.gem.name)\(offer.count > 1 ? " ×\(offer.count)" : "")").font(.system(size: 12, weight: .bold))
                        Text("For the collection at the Forge").font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    Button { model.acceptVisit() } label: {
                        PricePlate(icon: Sprites.gemIcon, text: NumberFormat.short(offer.price), affordable: e.canAcceptVisit,
                                   progress: (e.state.gems / offer.price).doubleValue)
                    }
                    .buttonStyle(PressStyle()).disabled(!e.canAcceptVisit)
                } else {
                    Button(v == .grotto ? "Pick up the gems" : "Wave back") { model.acceptVisit() }
                        .buttonStyle(PlateButtonStyle(kind: .primary)).frame(maxWidth: .infinity)
                }
            }
            if v == .mole {
                Button("Not today, thanks") { model.engine.dismissVisit(); model.card = nil }
                    .buttonStyle(PlateButtonStyle(compact: true)).frame(maxWidth: .infinity)
            }
        }
    }

    private func words(_ v: Visit) -> String {
        switch v {
        case .mole: "It came up through the floor, dusted off its coat and opened the suitcase."
        case .grotto: "The wall gave way to a cave full of mushrooms. Something sparkles on the floor."
        case .stranger: "Someone is standing where nobody digs, holding a lamp. It isn't one of ours."
        }
    }
}

/// The gifts of this run; a click tells what one does.
private struct GiftShelf: View {
    let model: AppModel
    let close: () -> Void
    @State private var chosen: Gift?

    var body: some View {
        let held = model.engine.state.gifts, shown = chosen ?? held.last
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Gifts of this run").font(.system(size: 13, weight: .bold))
                Spacer()
                Text("\(held.count) of \(Gift.allCases.count)").font(.system(size: 10).monospacedDigit()).foregroundStyle(Theme.muted)
                Button(action: close) {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.muted)
                        .frame(width: 18, height: 18).contentShape(Rectangle())
                }
                .buttonStyle(PressStyle()).accessibilityLabel("Close")
            }
            ForEach(Array(stride(from: 0, to: held.count, by: 8)), id: \.self) { i in
                HStack(spacing: 5) {
                    ForEach(held[i..<min(i + 8, held.count)]) { g in
                        Button { chosen = g } label: {
                            PixelIcon(image: GiftArt.icons[g]!, scale: 2).frame(width: 35, height: 35)
                                .background(shown == g ? Theme.raised : Theme.bg, in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle()).accessibilityLabel("\(g.name): \(g.effect)")
                    }
                    Spacer(minLength: 0)
                }
            }
            if let g = shown {
                VStack(alignment: .leading, spacing: 2) {
                    Text(g.name).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.brass)
                    Text(g.effect).font(.system(size: 10.5, weight: .medium))
                    ForEach(GiftCombo.allCases.filter { model.engine.has($0) && ($0.gifts.0 == g || $0.gifts.1 == g) }) { c in
                        Label("\(c.name): \(c.effect)", systemImage: "link").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.green)
                            .lineLimit(1).minimumScaleFactor(0.85)
                    }
                }
            }
        }
    }
}

/// The three phases of an ancient guardian, what each one feels, and the buttons to be ready for it.
private struct AncientCard<Header: View>: View {
    let model: AppModel
    @ViewBuilder let header: (String, String) -> Header

    var body: some View {
        let e = model.engine, depth = Ancient.next(from: e.state.depth), away = depth - e.state.depth
        header(e.guardianName(at: depth) ?? "Ancient guardian",
               away > 0 ? "In \(away) m. Three phases, three weak sides: prepared, it is just another troll."
                        : "Phase \(e.ancientPhase + 1) of \(Ancient.phases). Each phase feels one thing more than the rest.")
        VStack(spacing: 5) {
            ForEach(Array(e.weaknesses(at: depth).enumerated()), id: \.offset) { i, w in row(i, w, fighting: away == 0) }
        }
    }

    private func row(_ i: Int, _ w: Weakness, fighting: Bool) -> some View {
        let e = model.engine, phase = fighting ? e.ancientPhase : -1
        return HStack(spacing: 9) {
            Text("\(i + 1)").font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(phase == i ? Theme.onAccent : Theme.muted)
                .frame(width: 20, height: 20).background(phase == i ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.bg), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(w.name).font(.system(size: 12, weight: .bold)).foregroundStyle(phase == i ? Theme.brass : Theme.text)
                    Text("damage ×\(w.factor.formatted(.number.locale(Locale(identifier: "en_US"))))").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.green)
                }
                Text(phase > i ? "Behind us" : advice(w)).font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            if phase <= i { action(w) }
        }
        .padding(.horizontal, 9).frame(height: 40)
        .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line))
        .opacity(phase > i ? 0.5 : 1)
    }

    private func advice(_ w: Weakness) -> String {
        let e = model.engine
        return switch w {
        case .powder: e.isReady(w) ? "Every charge hurts it more" : "No Dynamite in the Shop yet"
        case .dig: e.isReady(w) ? "The crew is on it" : "The crew has other orders"
        case .ale: e.isReady(w) ? "Flowing" : e.state.aleCooldown > 0 ? "Next round in \(NumberFormat.duration(e.state.aleCooldown))" : "Costs \(NumberFormat.short(e.aleCost)) pixels"
        case .shift: e.isReady(w) ? "Under way" : "Work next to them for a while"
        case .hits: "Click the rock, the weak spots most of all"
        }
    }

    @ViewBuilder private func action(_ w: Weakness) -> some View {
        let e = model.engine
        if w == .hits {
            Image(systemName: "cursorarrow.click").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.brass).frame(width: 24)
        } else if e.isReady(w) {
            Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.green).frame(width: 24)
        } else {
            switch w {
            case .dig: button("Order: Dig", e.areOrdersOpen) { model.engine.give(.dig); model.save() }
            case .ale: button("Pour it", e.canDrinkAle) { model.drinkAle() }
            case .shift: button("Start \(WorkShift.short.minutes) min", e.currentShift == nil) { model.startShift(.short) }
            default: EmptyView()
            }
        }
    }

    private func button(_ text: String, _ can: Bool, action: @escaping () -> Void) -> some View {
        Button(text, action: action).buttonStyle(PlateButtonStyle(kind: can ? .primary : .secondary, compact: true)).disabled(!can).opacity(can ? 1 : 0.5)
    }
}

/// A relic, a kept oath, a new shaft: a dark scene, a slow light, one line of news.
struct MomentView: View {
    let model: AppModel
    let moment: Moment
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var shown = false
    @State private var turning = false

    var body: some View {
        ZStack {
            Theme.crust.opacity(shown ? 0.82 : 0)
            Rays().fill(Theme.brass.opacity(0.13))
                .frame(width: 420, height: 420)
                .rotationEffect(.degrees(turning ? 360 : 0))
                .opacity(shown ? 1 : 0)
                .offset(y: -30)
            VStack(spacing: 7) {
                picture.scaleEffect(shown || calm ? 1 : 0.3).frame(height: 78)
                Text(over).font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.muted)
                Text(title).font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(Theme.brass)
                Text(detail).font(.system(size: 11)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button("Back to digging") { model.nextMoment() }
                    .buttonStyle(PlateButtonStyle(kind: .primary)).keyboardShortcut(.defaultAction).padding(.top, 4)
            }
            .padding(.horizontal, 40)
            .opacity(shown ? 1 : 0)
        }
        .clipped()
        .contentShape(Rectangle())
        .onAppear {
            withAnimation(calm ? nil : .spring(duration: 0.55, bounce: 0.35)) { shown = true }
            if !calm { withAnimation(.linear(duration: 60).repeatForever(autoreverses: false)) { turning = true } }
        }
    }

    @ViewBuilder private var picture: some View {
        switch moment {
        case .relic(let r): PixelIcon(image: GuardianArt.relics[r]!, scale: 6)
        case .oath: PixelIcon(image: VillageArt.sprites[.guildHall]!, scale: 1.3)
        case .shaft: PixelIcon(image: VillageArt.sprites[.shards]!, scale: 1.3)
        case .collection(let s): HStack(spacing: 10) { ForEach(s.finds) { PixelIcon(image: FindArt.icons[$0]!, scale: 4) } }
        case .rank(let r): PixelIcon(image: Sprites.pickaxe(PickaxeLook.allCases[r.rawValue]), scale: 6)
        case .trial(_, _, _, let medals, _): PixelIcon(image: medals > 0 ? Sprites.medal : Sprites.shopIcons[.pickaxe]!, scale: 6)
        }
    }

    private var over: String {
        switch moment {
        case .relic(let r): "Relic \(r.rawValue + 1) of \(Relic.allCases.count)"
        case .oath: "Oath kept"
        case .shaft(_, let shards): "+\(shards) Core Shards"
        case .collection: "Collection complete"
        case .rank: "The Guild has decided"
        case .trial(let t, _, let record, _, _): record ? "\(t.name) · new record" : t.name
        }
    }
    private var title: String {
        switch moment {
        case .relic(let r): r.name
        case .oath(let o, _): o.name
        case .shaft(let n, _): "Shaft number \(n)"
        case .collection(let s): s.name
        case .rank(let r): r.title
        case .trial(_, let depth, _, _, _): "\(depth) m"
        }
    }
    private var detail: String {
        switch moment {
        case .relic(let r): r.effect + ". It stays with the crew for good."
        case .oath(let o, let shards): "A seal for the Guild Hall and +\(shards) Core Shards. \(model.engine.seals(o)) of \(Oath.maxSeals) seals."
        case .shaft: "Fresh grass, clean boots. The same crew, somehow better at it."
        case .collection(let s): s.rule + ". For good."
        case .rank(let r): "Contracts pay \(Int((GuildRank.contractBonus * Double(r.rawValue) * 100).rounded()))% more, and there is a new look for the pickaxes: \(PickaxeLook.allCases[r.rawValue].name)."
        case .trial(_, _, _, let medals, let shards): medals > 0
            ? "\(medals == 1 ? "A medal" : "\(medals) medals") and +\(shards) Core Shards. The real shaft kept going meanwhile."
            : "No medal this time. The real shaft kept going meanwhile, and nobody will mention it."
        }
    }
}

/// Twelve beams from the middle.
private struct Rays: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: r.midX, y: r.midY), l = r.width / 2
        for i in 0..<12 {
            let a = Double(i) * .pi / 6
            p.move(to: c)
            p.addLine(to: CGPoint(x: c.x + cos(a - 0.11) * l, y: c.y + sin(a - 0.11) * l))
            p.addLine(to: CGPoint(x: c.x + cos(a + 0.11) * l, y: c.y + sin(a + 0.11) * l))
            p.closeSubpath()
        }
        return p
    }
}

/// The oath for the next shaft, in the Guild Hall.
struct OathPicker: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(row == 0 ? [nil, .noPowder, .dryTavern] : [.singleLamp, .smallCrew, .oldWay] as [Oath?], id: \.self) { o in chip(o) }
                }
            }
            Text(describe(model.nextOath)).font(.system(size: 10)).foregroundStyle(model.nextOath == nil ? Theme.muted : Theme.brass)
                .lineLimit(1).minimumScaleFactor(0.85)
        }
    }

    private func describe(_ o: Oath?) -> String {
        guard let o else { return "Swear to a rule, reach the goal, earn more shards." }
        let n = model.engine.seals(o)
        return "\(o.rule.prefix(1).uppercased() + o.rule.dropFirst()) until \(o.goal(seals: n)) m: +\(o.prize(seals: n)) shards"
    }

    private func chip(_ o: Oath?) -> some View {
        let e = model.engine
        let on = model.nextOath == o, seals = o.map { e.seals($0) } ?? 0, full = seals >= Oath.maxSeals
        return Button { model.nextOath = o } label: {
            VStack(spacing: 2) {
                Text(o?.name ?? "No oath").font(.system(size: 10.5, weight: .semibold)).lineLimit(1)
                if o != nil {
                    HStack(spacing: 2) {
                        ForEach(0..<Oath.maxSeals, id: \.self) { i in
                            Circle().fill(i < seals ? (on ? Theme.onAccent : Theme.bronze) : (on ? Theme.onAccent.opacity(0.25) : Theme.line)).frame(width: 4, height: 4)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 28)
            .foregroundStyle(on ? Theme.onAccent : full ? Theme.muted : Theme.text)
            .background(on ? AnyShapeStyle(Theme.brassPlate) : AnyShapeStyle(Theme.bg), in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(full)
        .accessibilityLabel(o.map { "\($0.name): \($0.rule), \(seals) of \(Oath.maxSeals) seals" } ?? "No oath")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
