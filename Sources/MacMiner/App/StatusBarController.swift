import AppKit
import SwiftUI
import MacMinerCore

/// The menu bar item (dwarf + pixels/s) and the popover with the game.
@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let lamp = MenuBarLamp()
    private let notch: NotchController
    private var lastTitle: String?
    private var lastIcon: NSImage?
    private var eventMonitor: Any?

    init(model: AppModel) {
        self.model = model
        notch = NotchController(model: model)
        super.init()

        if let button = item.button {
            lamp.frame = button.bounds
            lamp.autoresizingMask = [.width, .height]
            button.addSubview(lamp)
            button.imagePosition = .imageLeading
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.setAccessibilityLabel("MacMiner")
        }

        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        let host = NSHostingController(rootView: PopoverView(model: model))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host

        model.onBarChange = { [weak self] in self?.updateTitle() }
        model.onNotchChange = { [weak self] in self?.notch.rebuild() }
        model.onRequestClosePopover = { [weak self] in self?.popover.performClose(nil) }
        model.onRequestOpenPopover = { [weak self] in if self?.popover.isShown == false { self?.togglePopover() } }
        updateTitle()
    }

    @objc private func clicked(_ sender: NSStatusBarButton) {
        let ev = NSApp.currentEvent
        if ev?.type == .rightMouseUp || ev?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            togglePopover()
        }
    }

    func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else if let button = item.button {
            notch.close(animated: false)
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverWillShow(_ notification: Notification) {
        model.prepareRecap()
        model.isPopoverOpen = true
    }
    func popoverDidShow(_ notification: Notification) { model.popoverShown() }
    func popoverDidClose(_ notification: Notification) {
        model.isPopoverOpen = false
        model.markLooked()
        model.save()
        updateTitle()
    }

    private func showMenu() {
        let m = NSMenu()
        m.addItem(withTitle: "Open the mine", action: #selector(openFromMenu), keyEquivalent: "").target = self
        m.addItem(withTitle: model.engine.isPaused ? "Resume digging" : "Pause", action: #selector(pauseFromMenu), keyEquivalent: "").target = self
        m.addItem(.separator())
        let e = model.engine
        if e.currentShift == nil {
            for s in WorkShift.allCases {
                let i = m.addItem(withTitle: "Start a \(s.minutes) min shift", action: #selector(startShiftFromMenu(_:)), keyEquivalent: "")
                i.target = self
                i.tag = s.rawValue
            }
        } else {
            let title = e.isShiftOver ? "Collect \(e.shiftFinds) rare gems from the shift"
                : "End the shift (\(NumberFormat.duration(e.state.shiftRemaining)) left)"
            m.addItem(withTitle: title, action: #selector(endShiftFromMenu), keyEquivalent: "").target = self
        }
        m.addItem(.separator())
        m.addItem(withTitle: "Export save…", action: #selector(exportFromMenu), keyEquivalent: "").target = self
        m.addItem(withTitle: "Import save…", action: #selector(importFromMenu), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Quit MacMiner", action: #selector(quit), keyEquivalent: "q").target = self
        item.menu = m
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func openFromMenu() { togglePopover() }
    @objc private func pauseFromMenu() { model.togglePause() }
    @objc private func startShiftFromMenu(_ sender: NSMenuItem) {
        if let s = WorkShift(rawValue: sender.tag) { model.startShift(s) }
    }
    @objc private func endShiftFromMenu() { model.endShift() }
    @objc private func exportFromMenu() { model.exportSave() }
    @objc private func importFromMenu() { model.importSave() }
    @objc private func quit() { NSApp.terminate(nil) }

    private func updateTitle() {
        notch.update()
        let e = model.engine
        let (text, spoken) = BarStat.title(model.barStats, engine: e)
        guard let button = item.button else { return }
        // The lamp lights when something waits to be collected; off while the popover is open.
        // "Auto Spend best" collects everything but the Rebirth, the choices and the pack of a work shift.
        let lit = (model.autoSpend ? e.canRebirth || e.isShiftOver || e.hasChoice : e.needsAttention) && !popover.isShown
        let icon = MenuBarIcon.image(step: MenuBarIcon.step(for: e), lit: lit)
        if icon !== lastIcon {
            lastIcon = icon
            button.image = icon
            lamp.isLit = lit
        }
        let tip = e.isOnShift ? "On shift: \(NumberFormat.duration(e.state.shiftRemaining)) left" : e.isShiftOver ? "Shift over!" : nil
        if button.toolTip != tip { button.toolTip = tip }
        let key = text + (lit ? "•" : "")
        guard key != lastTitle else { return }
        lastTitle = key
        let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .medium)
        button.attributedTitle = NSAttributedString(string: text.isEmpty ? "" : " " + text, attributes: [.font: font])
        let value = [spoken, lit ? "something to collect" : ""].filter { !$0.isEmpty }.joined(separator: ", ")
        button.setAccessibilityValue(value.isEmpty ? nil : value)
    }
}
