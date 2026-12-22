import SwiftUI
import MacMinerCore

/// The crew's journal, a day per page, and the pages of the Ninth Company.
struct JournalView: View {
    let model: AppModel
    enum Part: String, CaseIterable, Identifiable { case days, pages; var id: String { rawValue } }
    @State private var part: Part
    /// Days back from the latest one, and the page shown (nil: the first not read).
    @State private var back = 0
    @State private var number: Int?
    /// Whose pages: every mountain had a company of its own.
    @State private var story: Mine

    init(model: AppModel, part: Part? = nil) {
        self.model = model
        _part = State(initialValue: part ?? (model.engine.newPages > 0 ? .pages : .days))
        let e = model.engine
        _story = State(initialValue: Mine.allCases.first { e.pagesRead(in: $0) < e.pagesFound(in: $0) } ?? .old)
    }

    private var days: [(day: Date, entries: [JournalEntry])] {
        let cal = Calendar.current
        return Dictionary(grouping: model.engine.state.journal) { cal.startOfDay(for: $0.date) }
            .map { ($0.key, $0.value.sorted { $0.at < $1.at }) }.sorted { $0.day > $1.day }
    }

    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Segmented(options: Part.allCases, selection: $part, compact: true) {
                    $0 == .days ? "The crew" : model.engine.newPages > 0 ? "Lost pages · \(model.engine.newPages) new" : "Lost pages"
                }
                Spacer()
                pager
            }
            .frame(height: 22)
            if part == .days { crew } else {
                if model.engine.areMinesOpen {
                    HStack {
                        Segmented(options: Mine.allCases, selection: Binding(get: { story }, set: { story = $0; number = nil }), compact: true) { m in
                            let new = model.engine.pagesFound(in: m) - model.engine.pagesRead(in: m)
                            return m.name + (new > 0 ? " · \(new) new" : "")
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(height: 20)
                }
                lost
            }
        }
        .padding(.horizontal, Space.edge).padding(.bottom, 8)
    }

    // MARK: Turning pages

    private var pager: some View {
        let count = part == .days ? days.count : model.engine.pagesFound(in: story)
        let at = part == .days ? count - 1 - back : shownPage - 1
        return HStack(spacing: 6) {
            turn("chevron.left", "Earlier", at > 0) { if part == .days { back += 1 } else { number = shownPage - 1 } }
            Text(part == .days ? days.indices.contains(back) ? Self.name(days[back].day) : "Today" : "\(shownPage) of \(model.engine.pages(in: story).count)")
                .font(.system(size: 10.5, weight: .semibold).monospacedDigit()).frame(minWidth: 66)
            turn("chevron.right", "Later", at < count - 1) { if part == .days { back -= 1 } else { number = shownPage + 1 } }
        }
    }

    private func turn(_ icon: String, _ name: String, _ can: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(can ? Theme.text : Theme.line)
                .frame(width: 24, height: 22).background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle()).disabled(!can).accessibilityLabel(name)
    }

    static func name(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "Today" }
        if cal.isDateInYesterday(day) { return "Yesterday" }
        return day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "en_US")))
    }

    // MARK: The crew

    @ViewBuilder private var crew: some View {
        if days.indices.contains(back) {
            let entries = days[back].entries
            VStack(alignment: .leading, spacing: 4) {
                ForEach(entries) { e in
                    HStack(alignment: .center, spacing: 8) {
                        let face = Sprites.dwarfFaces[e.author]
                        PixelIcon(image: face, scale: 20 / CGFloat(face.width))
                            .frame(width: 26, height: 26)
                            .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
                        Text(e.text(bird: model.engine.state.pipName))
                            .font(.system(size: 10.5)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .frame(height: 31)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(Dwarf.crew[e.author].name): \(e.text(bird: model.engine.state.pipName))")
                }
                Spacer(minLength: 0)
            }
        } else {
            VStack(spacing: 8) {
                PixelIcon(image: VillageArt.sprites[.journal]!, scale: 1)
                Text("The first page is blank").font(.system(size: 13, weight: .bold))
                Text("They have a pencil and strong opinions. Give them a day.").font(.system(size: 10)).foregroundStyle(Theme.muted)
            }
            .frame(maxHeight: .infinity)
        }
    }

    // MARK: The Ninth Company

    private var shownPage: Int {
        let e = model.engine
        let found = e.pagesFound(in: story), read = e.pagesRead(in: story)
        return max(1, min(found, number ?? (read < found ? read + 1 : found)))
    }

    @ViewBuilder private var lost: some View {
        let e = model.engine, found = e.pagesFound(in: story), all = e.pages(in: story)
        VStack(alignment: .leading, spacing: 8) {
            if found > 0 {
                let p = all[shownPage - 1]
                HStack(alignment: .firstTextBaseline) {
                    Text(p.title).font(.system(size: 15, weight: .bold, design: .serif)).foregroundStyle(Theme.brass)
                    Spacer()
                    Text("found at \(p.depth) m").font(.system(size: 10)).foregroundStyle(Theme.muted)
                }
                // The only serif in the popover: these words are not the crew's.
                Text(p.text(bird: e.state.pipName)).font(.system(size: 13, design: .serif)).lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(author + (shownPage < found ? "" : found < all.count ? " · the next page lies deeper" : " · the last page"))
                    .font(.system(size: 10, design: .serif)).italic().foregroundStyle(Theme.muted)
            } else {
                Spacer()
                Text(story == .old ? "Nothing yet. Somebody dug here before us: keep an eye on the rubble." : "Nothing yet. Open a shaft at \(story.name) and keep an eye on the rubble.")
                    .font(.system(size: 13, design: .serif)).italic().multilineTextAlignment(.center).foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                Spacer()
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
        // Read when seen, one page at a time.
        .onAppear { read() }
        .onChange(of: shownPage) { read() }
    }

    private var author: String {
        switch story {
        case .old: "Ninth Company, the clerk"
        case .frozen: "Fourth Company, the cook"
        case .sunken: "The bell ringer of the Sunken Mine"
        }
    }

    private func read() {
        // Pin the page first: reading it would move "the first not read" on.
        let n = shownPage
        number = n
        model.engine.readPages(in: story, upTo: n)
    }
}

/// Settings: Pip's name and plumage.
struct PipRow: View {
    let model: AppModel
    @State private var name = ""

    var body: some View {
        let e = model.engine
        let own = Plumage.allCases.filter { e.canWear($0) }
        let i = own.firstIndex(of: e.state.plumage) ?? 0
        HStack(spacing: 6) {
            TextField("Pip", text: $name)
                .textFieldStyle(.plain).font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center)
                .frame(width: 84, height: 24).background(Theme.bg, in: RoundedRectangle(cornerRadius: 6))
                .onSubmit { rename() }.onDisappear { rename() }
                .accessibilityLabel("The canary's name")
            arrow("chevron.left", "Previous plumage", own.count > 1) { e.wear(own[(i + own.count - 1) % own.count]) }
            PixelIcon(image: PipArt.image(e.state.plumage, .perch), scale: 1).frame(width: 30, height: 28)
                .help("\(e.state.plumage.name) · \(own.count) of \(Plumage.allCases.count) plumages")
            arrow("chevron.right", "Next plumage", own.count > 1) { e.wear(own[(i + 1) % own.count]) }
        }
        .onAppear { name = e.state.pipName }
    }

    private func rename() {
        model.engine.renamePip(name)
        name = model.engine.state.pipName
    }

    private func arrow(_ icon: String, _ label: String, _ can: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 10, weight: .bold)).foregroundStyle(can ? Theme.text : Theme.line)
                .frame(width: 20, height: 24).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle()).disabled(!can).accessibilityLabel(label)
    }
}
