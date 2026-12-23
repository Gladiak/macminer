import AppKit
import MacMinerCore

/// The panel around the notch of the Mac (an option, off by default). It opens on the crew's den when the pointer rests
/// on it. The window is for managing the mine; this is for company.
@MainActor
final class NotchController {
    /// The pointer must stay this long: on its way to a menu it only passes by.
    static let dwell = 0.25
    /// …and may leave for this long without closing the den.
    static let grace = 0.35

    private let model: AppModel
    private var panel: NSPanel?
    private(set) var view: NotchView?
    private var screenFrame = NSRect.zero
    /// For the bench: open without a pointer.
    var holdOpen = false
    var panelReport: String { panel.map { "\($0.frame) \($0.occlusionState.contains(.visible) ? "visible" : "hidden")" } ?? "none" }
    private var pending: Task<Void, Never>?
    private var observer: NSObjectProtocol?
    /// Something said or found, and until when to show it; what the pointer is on.
    private var notice: (String, Date)?
    private var hovered: DenThing?
    /// How many times each of them has been spoken to since the den opened.
    private var spoken: [Int: Int] = [:]
    /// The story being told, and the line reached.
    private var telling: (tale: Tale, lines: [String], at: Int)?
    /// A lit lantern asks for a second click before going out.
    private var blowOut = Date.distantPast
    private var lastAsked = -1
    private var playbill = Playbill(now: Date())
    /// Rare gems get one cheer every five minutes: deep down there would be too many.
    private var lastCheer = Date.distantPast

    /// The screen with a notch, if there is one, and the size of the notch.
    static func notch() -> (screen: NSScreen, size: NSSize)? {
        for s in NSScreen.screens where s.safeAreaInsets.top > 0 {
            if let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea, r.minX > l.maxX {
                return (s, NSSize(width: r.minX - l.maxX, height: s.safeAreaInsets.top))
            }
        }
        return nil
    }

    init(model: AppModel) {
        self.model = model
        observer = NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.rebuild() }
        }
        model.engine.addListener { [weak self] in self?.heard($0) }
        rebuild()
    }

    private var calm: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// After the option or the screens change.
    func rebuild() {
        close(animated: false)
        panel?.orderOut(nil)
        (panel, view) = (nil, nil)
        guard model.notch, let (screen, size) = Self.notch() else { return }
        screenFrame = screen.frame
        let v = NotchView(notch: size)
        let p = NSPanel(contentRect: frame(for: v.closedSize, in: v), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 1)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isMovable = false
        p.hidesOnDeactivate = false
        p.becomesKeyOnlyIfNeeded = true
        p.isReleasedWhenClosed = false
        // In every space but the full-screen ones: a film or a presentation stays alone.
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        p.contentView = v
        v.onEnter = { [weak self] in self?.pointerEntered() }
        v.onExit = { [weak self] in self?.pointerLeft() }
        v.onClick = { [weak self] in self?.open() }
        v.onCaption = { [weak self] in self?.answer() }
        v.den.onThing = { [weak self] in self?.touched($0) }
        v.den.onHover = { [weak self] in self?.pointed(at: $0) }
        v.onMenu = { [weak self] in self?.showMenu($0) }
        (panel, view) = (p, v)
        update()
        p.orderFrontRegardless()
    }

    /// The camera stays where it is, whatever hangs on its sides.
    private func frame(for size: NSSize, in v: NotchView) -> NSRect {
        NSRect(x: screenFrame.midX - v.notch.width / 2 - v.notchX(in: size.width), y: screenFrame.maxY - size.height, width: size.width, height: size.height)
    }

    // MARK: Pointer

    /// The top row of the screen counts as inside.
    private var isPointerInside: Bool { panel.map { $0.frame.insetBy(dx: -1, dy: -2).contains(NSEvent.mouseLocation) } ?? false }

    private func after(_ seconds: Double, _ body: @escaping @MainActor () -> Void) {
        pending?.cancel()
        pending = Task { try? await Task.sleep(for: .seconds(seconds)); if !Task.isCancelled { body() } }
    }

    private func pointerEntered() {
        after(Self.dwell) { [weak self] in
            // Somebody dragging a window or a file isn't looking for company.
            guard let self, isPointerInside, NSEvent.pressedMouseButtons == 0 else { return }
            open()
        }
    }

    private func pointerLeft() {
        after(Self.grace) { [weak self] in
            guard let self, !isPointerInside else { return }
            close(animated: true)
        }
    }

    // MARK: Opening

    func open() {
        guard let panel, let view, !view.isOpen, !model.isPopoverOpen else { return }
        model.engine.greetPip()
        (notice, hovered, spoken, telling) = (nil, nil, [:], nil)
        view.den.calm = calm
        panel.setFrame(frame(for: view.openFrameSize, in: view), display: true)
        speak()
        view.setOpen(true, animated: !calm)
    }

    /// Not animated when the popover opens.
    func close(animated: Bool) {
        pending?.cancel()
        guard let view, view.isOpen else { return }
        view.setOpen(false, animated: animated && !calm) { [weak self] in self?.closed() }
    }

    private func closed() {
        guard let panel, let view, !view.isOpen else { return }
        panel.setFrame(frame(for: view.closedSize, in: view), display: true)
    }

    // MARK: The den

    private func say(_ text: String, for seconds: Double = 6) {
        notice = (text, Date().addingTimeInterval(seconds))
        speak()
    }

    private func pointed(at t: DenThing?) {
        hovered = t
        // The pointer may wander during a story, but not over to somebody else.
        if let t, telling.map({ t != .dwarf($0.tale.teller) }) ?? true { (notice, telling) = (nil, nil) }
        speak()
    }

    private func touched(_ t: DenThing) {
        let e = model.engine, hour = Ambience.hour
        switch t {
        case .dwarf(let who) where telling != nil || e.taleWaiting?.tale.teller == who && !Den.isNight(hour): listen(to: who)
        case .dwarf(let who):
            let n = spoken[who, default: 0], day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
            spoken[who] = n + 1
            say("\(Den.name(who)): “\(e.denLine(who, n, hour: hour, day: day))”")
        case .pip: e.petPip()
        case .pack: answer()
        case .door, .mole: model.onRequestOpenPopover?()
        case .lantern(let s): turnLantern(s)
        case .page: readPage()
        case .sheet: break
        case .find, .shelf, .bunk, .fire, .sky, .keep, .feast: NotchCaption.words(t, e, hour: hour).map { say($0) }
        }
    }

    /// One line for each click; the part counts as heard with its last one.
    private func listen(to who: Int) {
        let e = model.engine
        if telling == nil, let t = e.taleWaiting { telling = (t.tale, t.tale.lines(t.part, bird: e.state.pipName), -1) }
        guard var t = telling, t.tale.teller == who else { return }
        t.at += 1
        let last = t.at == t.lines.count - 1
        telling = last ? nil : t
        if last { e.hear(t.tale) }
        say("“\(t.lines[t.at])”" + (last ? "" : " ›"), for: 60)
    }

    private func readPage() {
        guard let p = model.engine.state.late.days.last else { return }
        notice = nil
        view?.den.read(p, bird: model.engine.state.pipName)
        model.engine.seeDayPage()
        speak()
    }

    private func turnLantern(_ s: WorkShift) {
        let e = model.engine
        if e.isShiftOver { return say(NotchCaption.hint(.lantern(s), e, hour: Ambience.hour)) }
        guard e.isOnShift else {
            model.startShift(s)
            update()
            return say("Lit. \(s.minutes) minutes of oil: they work while you do.")
        }
        guard e.currentShift == s else { return say("One lantern at a time") }
        guard blowOut > Date() else {
            blowOut = Date().addingTimeInterval(5)
            return say("Blow it out? Click again. What you earned stays yours.", for: 5)
        }
        blowOut = .distantPast
        model.endShift()
        update()
        if notice.map({ $0.1 < Date() }) ?? true { say("Out. A short one is still a shift.") }
    }

    // MARK: Pip the messenger

    /// The line under the den does what it says: opens a pack on the spot, or the window for everything else.
    private func answer() {
        switch news(inside: true) {
        case .shift: model.endShift()
        case .maggra: model.claimExpedition()
        case .page: readPage()
        case .question, nil: model.onRequestOpenPopover?()
        }
        update()
    }

    private func news(inside: Bool) -> NotchNews? { model.engine.isPaused ? nil : NotchNews.now(model.engine, lit: model.lamp.isLit, inside: inside) }

    private func speak() {
        guard let view else { return }
        let e = model.engine, state = DenState(e)
        view.den.show(state)
        if let (text, until) = notice, until > Date() { return view.say(text, ready: false) }
        (notice, telling) = (nil, nil)
        if let hovered { return view.say(NotchCaption.hint(hovered, e, hour: Ambience.hour), ready: false) }
        let news = self.news(inside: true)
        view.say(NotchCaption.text(e, state, news), ready: news != nil)
    }

    private func heard(_ event: GameEvent) {
        guard let view else { return }
        switch event {
        case let .shiftClaimed(loot), let .expeditionClaimed(loot):
            notice = (AppModel.describe(loot), Date().addingTimeInterval(6))
        case let .guardianFelled(_, _, _, loot):
            if let g = loot.found.keys.max(by: { $0.rawValue < $1.rawValue }) { cheer(g, in: view) }
        case let .layerBroken(_, finds, _):
            if let g = finds.map(\.type).max(by: { $0.rawValue < $1.rawValue }), g.isRare, Date().timeIntervalSince(lastCheer) > 300 { cheer(g, in: view) }
        case .expeditionStarted: playbill.happened(.maggraLeaves, at: Date())
        case .expeditionReturned: playbill.happened(.maggraReturns, at: Date())
        case .shiftOver: playbill.happened(.stretch, at: Date())
        case .visitArrived(.mole): playbill.happened(.mole, at: Date())
        default: break
        }
    }

    private func cheer(_ g: GemType, in view: NotchView) {
        guard !calm, !model.engine.isOnShift, !model.isPopoverOpen else { return }
        lastCheer = Date()
        view.cheer(g)
    }

    /// Once a second with the menu bar item, ten times less than the scene.
    func update() {
        guard let view else { return }
        let e = model.engine, hour = Ambience.hour
        view.dress(tier: PickaxeTier.at(level: e.level(.pickaxe)), look: e.state.late.look, plumage: e.state.plumage,
                   asleep: e.isOnShift || e.isPaused || hour >= 23 || hour < 6, resting: e.isPaused, calm: calm)
        view.show(counter: model.notchCounter, depth: e.state.depth, layer: e.layerProgress, oil: e.isOnShift ? 1 - e.shiftProgress : nil)
        view.furnish(e)
        view.show(news: news(inside: false))
        if view.isOpen {
            speak()
            // If the system forgot to say that the pointer left.
            if !isPointerInside, !holdOpen { pointerLeft() }
        } else {
            if !isClosing, let panel, panel.frame.size != view.closedSize { panel.setFrame(frame(for: view.closedSize, in: view), display: true) }
            // macOS doesn't tell where the other icons are: the ears make room while the pointer is up there.
            let p = NSEvent.mouseLocation
            let onMenuBar = screenFrame.insetBy(dx: -1, dy: -2).contains(p) && p.y >= screenFrame.maxY - view.notch.height && !isPointerInside
            view.setTucked(onMenuBar, animated: !calm)
            curtainUp(view, hour: hour)
            view.live(at: Date(), pace: MinerArt.pace(swings: e.swingsPerSecond.doubleValue))
        }
    }

    /// While the black is still shrinking the panel keeps its size.
    private var isClosing: Bool { view.map { !$0.isOpen && !$0.den.isHidden } ?? false }

    /// The little scenes: never during a work shift, at night, on pause or with the window open.
    private func curtainUp(_ view: NotchView, hour: Double) {
        let e = model.engine
        guard !calm, !e.isPaused, !e.isOnShift, !Den.isNight(hour), !model.isPopoverOpen, !view.isTucked, view.act == nil else { return }
        let day = Calendar.current.ordinality(of: .day, in: .era, for: Date()) ?? 0
        if let act = playbill.due(at: Date(), hour: hour, day: day, fits: view.fits) { view.perform(act, biome: e.biome) }
    }

    /// For the bench and the menu.
    func perform(_ act: NotchAct) { view?.perform(act, biome: model.engine.biome) }

    private func showMenu(_ event: NSEvent) {
        guard let view else { return }
        let m = NSMenu()
        m.addItem(withTitle: "Open the mine", action: #selector(openMine), keyEquivalent: "").target = self
        if !calm, !model.engine.isOnShift { m.addItem(withTitle: "Somebody do something", action: #selector(doSomething), keyEquivalent: "").target = self }
        let next = NSMenu()
        for c in NotchCounter.allCases {
            let i = next.addItem(withTitle: c.name, action: #selector(pickCounter(_:)), keyEquivalent: "")
            (i.target, i.representedObject, i.state) = (self, c.rawValue, c == model.notchCounter ? .on : .off)
        }
        m.addItem(withTitle: "Next to \(model.engine.state.pipName)", action: nil, keyEquivalent: "").submenu = next
        m.addItem(.separator())
        m.addItem(withTitle: "Leave the notch alone", action: #selector(turnOff), keyEquivalent: "").target = self
        NSMenu.popUpContextMenu(m, with: event, for: view)
    }
    @objc private func doSomething() {
        guard let view else { return }
        close(animated: false)
        let acts = NotchAct.allCases.filter(view.fits)
        lastAsked = (lastAsked + 1) % acts.count
        perform(acts[lastAsked])
    }
    @objc private func openMine() { model.onRequestOpenPopover?() }
    @objc private func pickCounter(_ sender: NSMenuItem) { (sender.representedObject as? String).flatMap(NotchCounter.init).map { model.notchCounter = $0 } }
    @objc private func turnOff() { model.notch = false }
}
