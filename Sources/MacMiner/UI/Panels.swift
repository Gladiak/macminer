import SwiftUI
import MacMinerCore

// MARK: - Negozio

struct ShopView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Text("Prezzi in").foregroundStyle(Theme.muted)
                PixelIcon(image: Sprites.gemIcon, scale: 1.3)
                Text("gemme, sempre crescenti").foregroundStyle(Theme.muted)
                Spacer()
                Segmented(options: BuyMode.allCases, selection: $model.buyMode) { $0.label }
            }
            .font(.system(size: 10))
            .padding(.horizontal, 12).padding(.vertical, 7)
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(UpgradeSpec.all, id: \.id) { spec in
                        UpgradeRow(model: model, spec: spec)
                    }
                }
                .padding(.horizontal, 8).padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
    }
}

struct UpgradeRow: View {
    let model: AppModel
    let spec: UpgradeSpec

    var body: some View {
        let e = model.engine
        let level = e.level(spec.id)
        let unlocked = e.isUnlocked(spec.id)
        let n = model.purchaseCount(spec.id)
        let cost = e.cost(spec.id, count: n)
        let affordable = unlocked && e.state.gems >= cost

        HStack(spacing: 9) {
            PixelIcon(image: Sprites.shopIcons[spec.id]!, scale: 2)
                .padding(3)
                .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line))
                .opacity(unlocked ? 1 : 0.35)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(spec.name).font(.system(size: 12, weight: .bold))
                    if unlocked { Text("Lv \(level)").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.copper) }
                }
                Text(unlocked ? Effects.describe(spec.id, level: level) : "Si sblocca a \(spec.unlockDepth) m")
                    .font(.system(size: 10)).foregroundStyle(Theme.muted).lineLimit(1)
            }
            Spacer(minLength: 4)
            Button { model.buy(spec.id) } label: {
                VStack(spacing: 0) {
                    HStack(spacing: 3) {
                        PixelIcon(image: Sprites.gemIcon, scale: 1.2)
                        Text(NumberFormat.short(cost)).font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
                    }
                    if n > 1 { Text("×\(n)").font(.system(size: 9, weight: .semibold)) }
                }
                .frame(minWidth: 66, minHeight: 30)
                .foregroundStyle(affordable ? Color(hex: 0x1A120A) : Theme.muted)
                .background {
                    if affordable {
                        RoundedRectangle(cornerRadius: 7).fill(Theme.brassPlate)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color(hex: 0x5A3D1C), lineWidth: 1))
                            .overlay(alignment: .top) { Rectangle().fill(.white.opacity(0.35)).frame(height: 1).padding(.horizontal, 4).padding(.top, 1) }
                    } else {
                        RoundedRectangle(cornerRadius: 7).fill(Theme.raised)
                            .overlay(RoundedRectangle(cornerRadius: 7).stroke(Theme.line, lineWidth: 1))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!affordable)
            .opacity(unlocked ? 1 : 0.4)
            .accessibilityLabel("Compra \(spec.name) per \(NumberFormat.short(cost)) gemme")
        }
        .padding(7)
        .background(Theme.raised.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line.opacity(0.7)))
    }
}

// MARK: - Statistiche

struct StatsView: View {
    let model: AppModel

    var body: some View {
        let s = model.engine.state
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                    row("Pixel totali", NumberFormat.short(s.totalPixels))
                    row("Gemme trovate in tutto", NumberFormat.short(s.totalGems))
                    row("Strati scavati", "\(s.layersBroken)")
                    row("Profondità massima", "\(s.maxDepth) m")
                    row("Colpi manuali", "\(s.manualHits)")
                    row("Tempo di gioco", NumberFormat.duration(s.playTime))
                    row("Gemme al secondo (stima)", NumberFormat.short(model.engine.expectedGemsPerSecond))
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
            .padding(12)
        }
        .scrollIndicators(.never)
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
        ScrollView {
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
        }
        .scrollIndicators(.never)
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
