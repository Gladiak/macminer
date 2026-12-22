import SwiftUI
import MacMinerCore

/// What can open over the scene. Nothing opens by itself except the moments, and those only with the popover open.
enum SceneCard: Equatable {
    case gift, fork, road(UpgradeID), visit, orders, gifts
}

/// Big news worth a pause: shown one at a time, until a click.
enum Moment: Equatable {
    case relic(Relic)
    case oath(Oath, shards: Int)
    case shaft(number: Int, shards: Int)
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
            }
            Spacer(minLength: 0)
            if let v = e.visit {
                button(v == .mole ? "A polite mole" : v.name, v == .mole ? "suitcase.fill" : v == .grotto ? "sparkle" : "lightbulb.fill", .secondary) { model.card = .visit }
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

    private func option(_ name: String, good: String, bad: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                Text(name).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.brass)
                line("plus.circle.fill", good, Theme.green)
                if let bad { line("minus.circle.fill", bad, Theme.copper) }
                Spacer(minLength: 0)
            }
            .padding(9)
            .frame(maxWidth: .infinity, minHeight: bad == nil ? 62 : 98, maxHeight: bad == nil ? 62 : 98, alignment: .topLeading)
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
                Text(g.name).font(.system(size: 12, weight: .bold)).foregroundStyle(Theme.brass)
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
            header("The shaft forks", "Two tunnels through the \(e.biome.name)\(e.biome.endDepth.map { ", down to \($0) m" } ?? ""). Which way?")
            HStack(spacing: 8) {
                ForEach(offer) { t in option(t.name, good: t.good, bad: t.bad) { model.choose(t) } }
            }
            Button("Neither: keep to the main shaft") { model.choose(Tunnel.mainShaft) }
                .buttonStyle(PlateButtonStyle(compact: true)).frame(maxWidth: .infinity)
        }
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
                }
            }
        }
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
        }
    }

    private var over: String {
        switch moment {
        case .relic(let r): "Relic \(r.rawValue + 1) of \(Relic.allCases.count)"
        case .oath: "Oath kept"
        case .shaft(_, let shards): "+\(shards) Core Shards"
        }
    }
    private var title: String {
        switch moment {
        case .relic(let r): r.name
        case .oath(let o, _): o.name
        case .shaft(let n, _): "Shaft number \(n)"
        }
    }
    private var detail: String {
        switch moment {
        case .relic(let r): r.effect + ". It stays with the crew for good."
        case .oath(let o, let shards): "A seal for the Guild Hall and +\(shards) Core Shards. \(model.engine.seals(o)) of \(Oath.maxSeals) seals."
        case .shaft: "Fresh grass, clean boots. The same crew, somehow better at it."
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
        let e = model.engine
        VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text("Oath for the next shaft").font(.system(size: 11, weight: .bold))
                Spacer()
                Text("\(e.sealsEarned)/\(Oath.allCases.count * Oath.maxSeals) seals").font(.system(size: 10).monospacedDigit()).foregroundStyle(Theme.muted)
            }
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
