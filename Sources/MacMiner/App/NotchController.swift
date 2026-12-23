import AppKit
import MacMinerCore

/// The panel around the notch of the Mac (an option, off by default). It opens when the pointer rests on it and
/// borrows the scene of the popover: there is only ever one.
@MainActor
final class NotchController {
    /// The pointer must stay this long: on its way to a menu it only passes by.
    static let dwell = 0.25
    /// …and may leave for this long without closing the mine.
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
    /// What was in a pack just opened, and until when to say it.
    private var notice: (String, Date)?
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
            // Somebody dragging a window or a file isn't looking for the mine.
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
        panel.setFrame(frame(for: view.openFrameSize, in: view), display: true)
        speak()
        view.host(model.sceneForNotch())
        model.isNotchOpen = true
        view.setOpen(true, animated: !calm)
    }

    /// Not animated when the popover opens: it wants the scene at once, even from a notch still closing.
    func close(animated: Bool) {
        pending?.cancel()
        guard let view, view.isOpen || model.isNotchOpen else { return }
        view.setOpen(false, animated: animated && !calm) { [weak self] in self?.closed() }
    }

    private func closed() {
        guard let panel, let view, !view.isOpen else { return }
        if model.isNotchOpen {
            model.isNotchOpen = false
            model.returnScene()
        }
        panel.setFrame(frame(for: view.closedSize, in: view), display: true)
    }

    // MARK: Pip the messenger

    /// The line under the crew does what it says: opens a pack on the spot, or the window for everything else.
    private func answer() {
        switch model.engine.isPaused ? nil : NotchNews.now(model.engine) {
        case .shift: model.endShift()
        case .maggra: model.claimExpedition()
        case .question, nil: model.onRequestOpenPopover?()
        }
        update()
    }

    private func speak() {
        guard let view else { return }
        if let (text, until) = notice, until > Date() { return view.say(text, ready: false) }
        notice = nil
        view.say(NotchCaption.text(model.engine), ready: !model.engine.isPaused && NotchNews.now(model.engine) != nil)
    }

    private func heard(_ event: GameEvent) {
        guard let view else { return }
        switch event {
        case let .shiftClaimed(loot), let .expeditionClaimed(loot):
            notice = (AppModel.describe(loot), Date().addingTimeInterval(5))
        case let .guardianFelled(_, _, _, loot):
            if let g = loot.found.keys.max(by: { $0.rawValue < $1.rawValue }) { cheer(g, in: view) }
        case let .layerBroken(_, finds, _):
            if let g = finds.map(\.type).max(by: { $0.rawValue < $1.rawValue }), g.isRare, Date().timeIntervalSince(lastCheer) > 300 { cheer(g, in: view) }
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
        let counter = model.notchCounter
        view.show(counter: counter, depth: e.state.depth, value: counter == .shift ? 1 - e.shiftProgress : e.layerProgress, onShift: e.isOnShift)
        view.furnish(e)
        view.show(news: e.isPaused ? nil : NotchNews.now(e))
        if view.isOpen {
            speak()
            // If the system forgot to say that the pointer left.
            if !isPointerInside, !holdOpen { pointerLeft() }
        } else {
            if !model.isNotchOpen, let panel, panel.frame.size != view.closedSize { panel.setFrame(frame(for: view.closedSize, in: view), display: true) }
            // macOS doesn't tell where the other icons are: the ears make room while the pointer is up there.
            let p = NSEvent.mouseLocation
            let onMenuBar = screenFrame.insetBy(dx: -1, dy: -2).contains(p) && p.y >= screenFrame.maxY - view.notch.height && !isPointerInside
            view.setTucked(onMenuBar, animated: !calm)
            view.live(at: Date(), pace: MinerArt.pace(swings: e.swingsPerSecond.doubleValue))
        }
    }

    private func showMenu(_ event: NSEvent) {
        guard let view else { return }
        let m = NSMenu()
        m.addItem(withTitle: "Open the mine", action: #selector(openMine), keyEquivalent: "").target = self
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
    @objc private func openMine() { model.onRequestOpenPopover?() }
    @objc private func pickCounter(_ sender: NSMenuItem) { (sender.representedObject as? String).flatMap(NotchCounter.init).map { model.notchCounter = $0 } }
    @objc private func turnOff() { model.notch = false }
}
