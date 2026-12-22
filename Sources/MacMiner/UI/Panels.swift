import SwiftUI
import MacMinerCore

// MARK: - Negozio

struct ShopView: View {
    @Bindable var model: AppModel
    /// Il potenziamento di cui la barra in basso mostra i dettagli (sotto il mouse).
    @State private var hovered: UpgradeID?

    /// Sbloccati, più il prossimo da sbloccare: niente righe inutili, niente scroll.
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
                Text("scavo").foregroundStyle(Theme.muted)
                PixelIcon(image: Sprites.gemIcon, scale: 1.2).padding(.leading, 4)
                Text("speciali").foregroundStyle(Theme.muted)
                Spacer()
                Segmented(options: BuyMode.allCases, selection: $model.buyMode) { $0.label }
                    .scaleEffect(0.85, anchor: .trailing)
            }
            .font(.system(size: 10))
            .frame(height: 22)
            .padding(.horizontal, 12).padding(.top, 3).padding(.bottom, 1)
            // Le righe si dividono tutta l'altezza disponibile: niente vuoto sotto la lista.
            // Con poche righe (inizio partita) diventano più alte e mostrano anche la conseguenza concreta.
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

/// Una riga del negozio: tutto su una linea, i dettagli sono nella barra in basso.
struct UpgradeRow: View {
    let model: AppModel
    let spec: UpgradeSpec
    let focused: Bool
    /// Righe alte: icona più grande e seconda riga con la conseguenza concreta.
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
        let coin = spec.currency == .gems ? Sprites.gemIcon : Sprites.pixelIcon

        HStack(spacing: 6) {
            PixelIcon(image: Sprites.shopIcons[spec.id]!, scale: roomy ? 2 : 1.4)
                .frame(width: roomy ? 30 : 22, height: roomy ? 30 : 22)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(best ? Theme.ember : Theme.line, lineWidth: best ? 1.5 : 1))
                .opacity(unlocked ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    HStack(spacing: 4) {
                        Text(spec.name == "Squadra di nani" ? "Squadra" : spec.name)
                            .font(.system(size: roomy ? 12 : 11, weight: .bold)).lineLimit(1)
                        if unlocked { Text("\(level)").font(.system(size: roomy ? 10 : 9, weight: .bold).monospacedDigit()).foregroundStyle(Theme.copper) }
                    }
                    .frame(width: 92, alignment: .leading)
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
                    } else {
                        Text("a \(spec.unlockDepth) m").font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                }
                if roomy {
                    Text(unlocked ? (p.note ?? p.stat) : "Si sblocca raggiungendo \(spec.unlockDepth) m")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1)
                }
            }
            Spacer(minLength: 2)
            Button { model.buy(spec.id) } label: {
                HStack(spacing: 3) {
                    PixelIcon(image: coin, scale: 1.1)
                    Text(NumberFormat.short(cost) + (n > 1 ? " ×\(n)" : ""))
                        .font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
                }
                .frame(minWidth: 64, minHeight: roomy ? 28 : 20)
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
            .accessibilityLabel("Compra \(spec.name) per \(NumberFormat.short(cost)) \(spec.currency == .gems ? "gemme" : "pixel")")
        }
        .padding(.horizontal, 5).padding(.vertical, 1)
        .frame(maxHeight: .infinity)
        .background((focused ? Theme.raised : Theme.raised.opacity(0.45)), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(focused ? Theme.bronze.opacity(0.8) : Theme.line.opacity(0.5)))
    }
}

/// Barra fissa in fondo alla bottega: cosa cambia davvero con l'acquisto sotto il mouse
/// (o con quello consigliato).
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
                    Text("Conviene!").font(.system(size: 9, weight: .heavy)).foregroundStyle(Color(hex: 0x1A120A))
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
                Text("Si sblocca raggiungendo \(spec.unlockDepth) m.").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 5)
        .background(Theme.bg)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

// MARK: - Contratti

/// Contratti della gilda: tre obiettivi brevi, con premio da riscuotere.
struct ContractsView: View {
    let model: AppModel

    var body: some View {
        let e = model.engine
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "scroll.fill").foregroundStyle(Theme.bronze)
                Text("Contratti della gilda").font(.system(size: 12, weight: .bold))
                Spacer()
                Text("riscossi: \(e.state.contractsDone)").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
            Text("Obiettivi di pochi minuti. Completali e riscuoti gemme e pixel; ne arriva subito uno nuovo.")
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
                Text(done ? "Completato!" : (c.kind == .reachDepth ? "\(e.state.maxDepth) / \(c.target) m" : "\(c.progress(e.state)) / \(c.target)"))
                    .font(.system(size: 10).monospacedDigit()).foregroundStyle(done ? Theme.brass : Theme.muted)
            }
            Button { model.claim(c.id) } label: {
                VStack(spacing: 1) {
                    Text(done ? "Riscuoti" : "Premio").font(.system(size: 9, weight: .heavy))
                    HStack(spacing: 2) {
                        PixelIcon(image: Sprites.gemIcon, scale: 1.1)
                        Text("+\(c.rewardGems)").font(.system(size: 11, weight: .bold, design: .rounded))
                        PixelIcon(image: Sprites.pixelIcon, scale: 1).padding(.leading, 2)
                        Text("+" + NumberFormat.short(e.pixelReward(c))).font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                }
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

// MARK: - Statistiche

struct StatsView: View {
    let model: AppModel

    var body: some View {
        let s = model.engine.state
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                    row("Pixel totali", NumberFormat.short(s.totalPixels))
                    row("Gemme trovate in tutto", NumberFormat.short(s.totalGems))
                    row("Strati scavati", "\(s.layersBroken)")
                    row("Profondità massima", "\(s.maxDepth) m")
                    row("Colpi manuali", "\(s.manualHits)")
                    row("Tempo di gioco", NumberFormat.duration(s.playTime))
                    row("Gemme al secondo (stima)", NumberFormat.rate(model.engine.expectedGemsPerSecond))
                }
                .font(.system(size: 11))

                Text("La squadra").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.gold)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(Dwarf.crew) { d in
                        let on = model.engine.level(.squad) >= d.joinsAtSquadLevel
                        HStack(spacing: 6) {
                            PixelIcon(image: Sprites.dwarfFaces[d.id], scale: 2)
                                .saturation(on ? 1 : 0).opacity(on ? 1 : 0.4)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(d.name).font(.system(size: 10, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                                Text(on ? d.role : "Squadra Lv \(d.joinsAtSquadLevel)")
                                    .font(.system(size: 9)).foregroundStyle(Theme.muted)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }

                Text("Gemme").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.gold)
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

// MARK: - Opzioni

struct OptionsView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                option("Barra dei menu", "Cosa mostrare accanto al piccone") {
                    Segmented(options: BarMode.allCases, selection: $model.barMode) {
                        switch $0 {
                        case .icon: "Icona"
                        case .pixels: "px/s"
                        case .pixelsAndGems: "px/s + ◆"
                        }
                    }
                }
                option("Qualità grafica", "HD-2D completo o risparmio batteria") {
                    Segmented(options: GraphicsQuality.allCases, selection: $model.quality) { $0.label }
                }
                option("Avvia al login", nil) {
                    Toggle("", isOn: Binding(get: { model.launchAtLogin }, set: { model.launchAtLogin = $0 }))
                        .toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Notifiche gemme rare", "Smeraldo o superiore, senza suoni") {
                    Toggle("", isOn: $model.notifyRareGems).toggleStyle(.switch).labelsHidden().controlSize(.small).tint(Theme.bronze)
                }
                option("Salvataggio", "File .json, per backup o per passare a un altro Mac") { EmptyView() }
                HStack(spacing: 6) {
                    Button("Esporta…") { model.exportSave() }
                    Button("Importa…") { model.importSave() }
                    Button("Backup") { model.revealBackups() }
                    Spacer()
                    Button("Ricomincia…", role: .destructive) { model.resetGame() }
                }
                .controlSize(.small)
                .padding(.vertical, 6)
                HStack {
                    Text("MacMiner \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")")
                        .font(.system(size: 10)).foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Esci") { NSApp.terminate(nil) }.controlSize(.small)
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
