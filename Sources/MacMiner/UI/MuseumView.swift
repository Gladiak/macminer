import SwiftUI
import MacMinerCore

enum MuseumPart: String, CaseIterable, Identifiable {
    case finds, relics, pairs, numbers
    var id: String { rawValue }
}

/// The Museum: what the rock gave back, the guardians' relics, the book of gift pairs, and the numbers.
struct MuseumView: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Segmented(options: MuseumPart.allCases, selection: $model.museumPart, compact: true) {
                    switch $0 {
                    case .finds: "Finds"
                    case .relics: "Relics"
                    case .pairs: "Gift pairs"
                    case .numbers: "Numbers"
                    }
                }
                Spacer(minLength: 4)
                Text(note).font(.system(size: 10, weight: .semibold).monospacedDigit()).foregroundStyle(Theme.muted)
            }
            .frame(height: 22)
            switch model.museumPart {
            case .finds: FindCases(model: model)
            case .relics: RelicShelf(model: model)
            case .pairs: PairBook(model: model)
            case .numbers: NumbersPart(model: model)
            }
        }
        .padding(.horizontal, Space.edge).padding(.bottom, 8)
    }

    private var note: String {
        let e = model.engine
        return switch model.museumPart {
        case .finds: "\(e.findsOwned) of \(Find.allCases.count)"
        case .relics: "\(e.relicsFound) of \(Relic.allCases.count)"
        case .pairs: "\(e.state.late.combos.count) of \(GiftCombo.allCases.count)"
        case .numbers: (e.state.deepestEver < 10_000 ? "Best " : "") + "\(e.state.deepestEver) m"
        }
    }
}

/// Seven cases of four finds; a click tells about one, or swaps three spares for it.
private struct FindCases: View {
    let model: AppModel
    @State private var chosen: Find?

    var body: some View {
        let e = model.engine
        let shown = chosen ?? Find.allCases.first { e.canSwap(for: $0) } ?? Find.allCases.last { e.copies($0) > 0 } ?? .lostBoot
        VStack(spacing: 3) {
            ForEach(FindSet.allCases) { row($0, shown: shown) }
            label(shown).padding(.top, 3)
        }
    }

    private func row(_ s: FindSet, shown: Find) -> some View {
        let e = model.engine, full = e.has(s), open = e.openSets.contains(s)
        return HStack(spacing: 3) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 4) {
                    Text(open ? s.name : "Another mountain").font(.system(size: 10, weight: .bold))
                    if full { Image(systemName: "checkmark").font(.system(size: 8, weight: .heavy)).foregroundStyle(Theme.green) }
                }
                Text(open ? s.rule : "Opens at \(Mine.depth) m").font(.system(size: 9)).foregroundStyle(full ? Theme.green : Theme.muted)
            }
            .lineLimit(1).minimumScaleFactor(0.9)
            Spacer(minLength: 2)
            ForEach(s.finds) { f in
                Button { chosen = f } label: {
                    PixelIcon(image: e.copies(f) > 0 ? FindArt.icons[f]! : FindArt.shadows[f]!, scale: 1.75)
                        .opacity(e.copies(f) > 0 || open ? 1 : 0.4)
                        .frame(width: 28, height: 24)
                        .background(f == shown ? Theme.iron : Theme.bg, in: RoundedRectangle(cornerRadius: 5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(e.copies(f) > 0 ? "\(f.name), \(e.copies(f))" : "A find of the \(s.place), missing")
            }
        }
        .padding(.leading, 4).frame(maxHeight: .infinity)
    }

    private func label(_ f: Find) -> some View {
        let e = model.engine, n = e.copies(f)
        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(n > 0 ? f.name + (n > 1 ? " ×\(n)" : "") : "An empty place").font(.system(size: 10.5, weight: .bold)).foregroundStyle(n > 0 ? Theme.brass : Theme.text)
                Text(n > 0 ? f.label : "It lies somewhere in the \(f.set.place). \(FindSet.swap) spare finds can be swapped for it; you have \(e.spareFinds).")
                    .font(.system(size: 9.5)).foregroundStyle(Theme.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if e.canSwap(for: f) {
                Button("Swap \(FindSet.swap) spares") { model.swapFinds(for: f) }.buttonStyle(PlateButtonStyle(kind: .primary, compact: true))
            }
        }
        .padding(.horizontal, 8).frame(height: 46)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
    }
}

/// The relics of the guardians on three shelves; a click tells what one does.
private struct RelicShelf: View {
    let model: AppModel
    @State private var chosen: Relic?

    var body: some View {
        let e = model.engine
        let shown = chosen ?? Relic.allCases.last { e.has($0) } ?? .knuckle
        VStack(spacing: Space.gap) {
            ForEach(0..<3, id: \.self) { shelf in
                HStack(spacing: Space.gap) {
                    ForEach(Relic.allCases[shelf * 5..<min(shelf * 5 + 5, Relic.allCases.count)]) { r in
                        Button { chosen = r } label: {
                            PixelIcon(image: e.has(r) ? GuardianArt.relics[r]! : GuardianArt.shadows[r]!, scale: 3)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(r == shown ? Theme.iron : Theme.bg, in: RoundedRectangle(cornerRadius: 6))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(e.has(r) ? "\(r.name): \(r.effect)" : "Relic at \(r.depth) m, not found yet")
                    }
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(e.has(shown) ? shown.name : "Relic at \(shown.depth) m").font(.system(size: 11, weight: .bold))
                Text(e.has(shown) ? shown.effect : "Held by the \(Guardian.at(shown.depth)?.name ?? "guardian")")
                    .font(.system(size: 10)).foregroundStyle(e.has(shown) ? Theme.brass : Theme.muted)
            }
            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8).frame(height: 38)
            .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
        }
    }
}

/// The book of gift pairs: what was discovered, and how much is still blank.
private struct PairBook: View {
    let model: AppModel
    @State private var chosen: GiftCombo?

    var body: some View {
        let e = model.engine, shown = chosen ?? e.state.late.combos.last
        VStack(spacing: Space.gap) {
            ForEach(Array(stride(from: 0, to: GiftCombo.allCases.count, by: 2)), id: \.self) { i in
                HStack(spacing: Space.gap) { ForEach(GiftCombo.allCases[i..<i + 2]) { tile($0, on: $0 == shown) } }
            }
            VStack(alignment: .leading, spacing: 2) {
                if let c = shown, e.knows(c) {
                    Text("\(c.gifts.0.name) with \(c.gifts.1.name)").font(.system(size: 10.5, weight: .bold))
                    Text(c.effect).font(.system(size: 10)).foregroundStyle(Theme.green)
                } else {
                    Text("Some gifts get along").font(.system(size: 10.5, weight: .bold))
                    Text("Hold two that do and the pair is written here, for good.").font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
            }
            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8).frame(height: 38)
            .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
        }
    }

    private func tile(_ c: GiftCombo, on: Bool) -> some View {
        let e = model.engine, known = e.knows(c), active = e.has(c)
        return Button { chosen = c } label: {
            HStack(spacing: 5) {
                if known {
                    PixelIcon(image: GiftArt.icons[c.gifts.0]!, scale: 1.3)
                    PixelIcon(image: GiftArt.icons[c.gifts.1]!, scale: 1.3)
                    Text(c.name).font(.system(size: 10.5, weight: .bold)).foregroundStyle(active ? Theme.green : Theme.text)
                } else {
                    Text("?").font(.system(size: 13, weight: .heavy, design: .rounded)).frame(width: 36)
                    Text("Blank page").font(.system(size: 10))
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(known ? Theme.text : Theme.iron)
            .lineLimit(1).minimumScaleFactor(0.85)
            .padding(.horizontal, 7).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(on && known ? Theme.iron : Theme.bg, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(known ? "\(c.name): \(c.effect)" : "A pair not discovered yet")
    }
}

private struct NumbersPart: View {
    let model: AppModel

    var body: some View {
        let e = model.engine, s = e.state, gemRate = e.expectedGemsPerSecond
        VStack(spacing: Space.gap) {
            HStack(spacing: 18) {
                column([("Deepest", "\(s.deepestEver) m"), ("Frostpeak", place(.frozen)), ("Layers dug", "\(s.layersBroken)"), ("Rebirths", "\(s.rebirths)"),
                        ("Total pixels", NumberFormat.short(s.totalPixels)), ("Play time", NumberFormat.duration(s.playTime)), ("Lode", s.lode > 0 ? NumberFormat.multiplier(e.lodeMultiplier) : "–"),
                        ("Ancients felled", "\(s.late.ancients)")])
                column([("This run", "\(s.maxDepth) m"), ("Sunken Mine", place(.sunken)), ("Hits landed", "\(s.manualHits)"), ("Lifetime shards", "\(s.lifetimeShards)"),
                        ("Total gems", NumberFormat.short(s.totalGems)),
                        ("Gems/s (est.)", !gemRate.isZero && gemRate.doubleValue < 0.001 ? "< 0.001" : NumberFormat.rate(gemRate)),
                        ("Full shifts", s.shiftsDone > 0 ? "\(s.shiftsDone) in \(NumberFormat.duration(s.shiftSeconds))" : "0"), ("Contracts", "\(s.contractsDone)")])
            }
            .modifier(GroupPlate())
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18), GridItem(.flexible())], spacing: 6) {
                ForEach(GemType.allCases) { g in
                    HStack(spacing: 5) {
                        PixelIcon(image: Sprites.gemIcon(g), scale: 1.3)
                        Text(g.name).font(.system(size: 10)).foregroundStyle(Theme.muted)
                        Spacer(minLength: 0)
                        Text("\(s.gemsFound[g] ?? 0)").font(.system(size: 10, weight: .bold).monospacedDigit())
                    }
                    .lineLimit(1)
                }
            }
            .padding(.horizontal, 10).frame(height: 48)
            .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.line.opacity(0.5)))
        }
    }

    private func place(_ m: Mine) -> String { model.engine.deepest(in: m) > 0 ? "\(model.engine.deepest(in: m)) m" : "–" }

    private func column(_ rows: [(String, String)]) -> some View {
        VStack(spacing: 6) {
            ForEach(rows, id: \.0) { row in
                HStack(spacing: 4) {
                    Text(row.0).foregroundStyle(Theme.muted)
                    Spacer(minLength: 0)
                    Text(row.1).fontWeight(.bold).monospacedDigit()
                }
                .font(.system(size: 10.5)).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
