import SwiftUI
import MacMinerCore

/// The crew's journal, the album of the days, the stories told by the fire, and the pages of the Ninth Company.
struct JournalView: View {
    let model: AppModel
    enum Part: String, CaseIterable, Identifiable { case days, album, tales, pages; var id: String { rawValue } }
    @State private var part: Part
    /// Days back from the latest one, and the page shown (nil: the first not read).
    @State private var back = 0
    @State private var number: Int?
    /// Screens of the album back from the latest, the sheet picked, and parts of stories back from the last one heard.
    @State private var screen = 0
    @State private var picked: Int?
    @State private var tale = 0
    /// Whose pages: every mountain had a company of its own.
    @State private var story: Mine

    init(model: AppModel, part: Part? = nil) {
        self.model = model
        _part = State(initialValue: part ?? model.journalPart ?? (model.engine.newPages > 0 ? .pages : model.engine.newDayPage != nil ? .album : .days))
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
                    switch $0 {
                    // A dot for something new; there is no room for more words.
                    case .days: "Crew"
                    case .album: model.engine.newDayPage == nil ? "Album" : "Album •"
                    case .tales: model.engine.taleWaiting == nil ? "Stories" : "Stories •"
                    case .pages: model.engine.newPages > 0 ? "Pages •" : "Pages"
                    }
                }
                Spacer()
                pager
            }
            .frame(height: 22)
            switch part {
            case .days: crew
            case .album: album
            case .tales: tales
            case .pages:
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
        let e = model.engine
        // Where we are, how many there are, and the step towards older things.
        let (at, count, label): (Int, Int, String) = switch part {
        case .days: (back, days.count, days.indices.contains(back) ? Self.name(days[back].day) : "Today")
        case .album: (screen, screens, sheets.first.map { $0.date.formatted(Date.FormatStyle(locale: Locale(identifier: "en_US"), timeZone: .gmt).month(.abbreviated).year()) } ?? "–")
        case .tales: (tale, max(1, e.talesHeard.count), "\(e.talesHeard.count - tale) of \(Tale.allCases.count * Tale.parts)")
        case .pages: (e.pagesFound(in: story) - shownPage, e.pagesFound(in: story), "\(shownPage) of \(e.pages(in: story).count)")
        }
        func move(_ by: Int) {
            switch part {
            case .days: back += by
            case .album: (screen, picked) = (screen + by, nil)
            case .tales: tale += by
            case .pages: number = shownPage - by
            }
        }
        return HStack(spacing: 5) {
            turn("chevron.left", "Earlier", at < count - 1) { move(1) }
            Text(label).font(.system(size: 10.5, weight: .semibold).monospacedDigit()).lineLimit(1).frame(width: 62)
            turn("chevron.right", "Later", at > 0) { move(-1) }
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

    // MARK: The album

    private static let perScreen = 8
    private var screens: Int { max(1, (model.engine.state.late.days.count + Self.perScreen - 1) / Self.perScreen) }
    /// Newest first.
    private var sheets: [DayPage] { Array(model.engine.state.late.days.reversed().dropFirst(screen * Self.perScreen).prefix(Self.perScreen)) }

    @ViewBuilder private var album: some View {
        if let p = sheets.first(where: { $0.day == picked }) ?? sheets.first {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 12) {
                    PixelIcon(image: DayArt.drawing(p), scale: 2).padding(.top, 5)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(SheetView.name(p, short: true)) · \(p.depth) m").lineLimit(1).font(.system(size: 10, weight: .semibold)).opacity(0.75)
                        ForEach(Array(p.lines(bird: model.engine.state.pipName).enumerated()), id: \.offset) { _, l in
                            Text(l).font(.system(size: SheetView.points, weight: .medium)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .foregroundStyle(Color(nsColor: DayArt.lead.ns))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading).frame(height: 112)
                .background(Color(nsColor: DayArt.paper.ns), in: RoundedRectangle(cornerRadius: 4))
                .accessibilityElement(children: .combine)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 3) {
                    ForEach(sheets) { d in
                        Button { picked = d.day } label: {
                            VStack(spacing: 1) {
                                PixelIcon(image: DayArt.drawing(d), scale: 1).clipShape(RoundedRectangle(cornerRadius: 3))
                                Text(d.date.formatted(Date.FormatStyle(locale: Locale(identifier: "en_US"), timeZone: .gmt).day().month(.abbreviated)))
                                    .font(.system(size: 9, weight: .semibold).monospacedDigit()).foregroundStyle(d == p ? Theme.brass : Theme.muted)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle()).accessibilityLabel(SheetView.name(d))
                    }
                }
                Spacer(minLength: 0)
            }
            .onAppear { model.engine.seeDayPage() }
        } else {
            empty("The album is empty", "In the evening somebody draws the day. The first page comes tonight.")
        }
    }

    private func empty(_ title: String, _ text: String) -> some View {
        VStack(spacing: 8) {
            PixelIcon(image: VillageArt.sprites[.journal]!, scale: 1)
            Text(title).font(.system(size: 13, weight: .bold))
            Text(text).font(.system(size: 10)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Stories

    @ViewBuilder private var tales: some View {
        let e = model.engine, heard = e.talesHeard
        VStack(alignment: .leading, spacing: 8) {
            if let next = e.taleWaiting {
                HStack(spacing: 8) {
                    face(next.tale.teller, 26)
                    Text("\(Den.name(next.tale.teller)) has a story to tell").font(.system(size: 11.5, weight: .semibold))
                    Spacer()
                    Button("Listen") { e.hear(next.tale); tale = max(0, e.talesHeard.count - 1 - (e.talesHeard.lastIndex { $0 == (next.tale, next.part) } ?? 0)) }
                        .buttonStyle(PlateButtonStyle(compact: true))
                }
                .padding(.horizontal, Space.inset).frame(height: 34)
                .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            }
            if let t = heard.reversed().dropFirst(tale).first {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        face(t.tale.teller, 26)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(t.tale.heading(t.part)).font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.brass)
                            Text("\(t.tale.title) · part \(t.part + 1) of \(Tale.parts)").font(.system(size: 10)).foregroundStyle(Theme.muted)
                        }
                    }
                    ForEach(Array(t.tale.lines(t.part, bird: e.state.pipName).enumerated()), id: \.offset) { _, l in
                        Text(l).font(.system(size: 12)).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if e.taleWaiting == nil {
                        Text(heard.count == Tale.allCases.count * Tale.parts ? "That was the last one. They will deny all of it." : "The next part comes in a day or two. It waits for you.")
                            .font(.system(size: 10)).foregroundStyle(Theme.muted)
                    }
                }
                .padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Theme.raised.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
            } else {
                empty("No story yet", "They tell one part at a time, by the fire. What you heard stays here.")
            }
        }
    }

    private func face(_ who: Int, _ side: CGFloat) -> some View {
        let f = MinerArt.portrait(who)
        return PixelIcon(image: f, scale: 20 / CGFloat(f.width)).frame(width: side, height: side)
            .background(Theme.ironPlate, in: RoundedRectangle(cornerRadius: 5))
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
