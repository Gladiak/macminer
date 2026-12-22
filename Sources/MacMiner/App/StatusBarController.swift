import AppKit
import SwiftUI
import MacMinerCore

/// La voce nella menu bar (piccone + pixel/s) e il popover con il gioco.
@MainActor
final class StatusBarController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var lastTitle = ""
    private var eventMonitor: Any?

    init(model: AppModel) {
        self.model = model
        super.init()

        if let button = item.button {
            button.image = Sprites.menuPick(RGBA(0x000000)).nsImage(pointScale: 1, template: true)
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
        model.onRequestClosePopover = { [weak self] in self?.popover.performClose(nil) }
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
            NSApp.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func popoverWillShow(_ notification: Notification) { model.isPopoverOpen = true }
    func popoverDidClose(_ notification: Notification) {
        model.isPopoverOpen = false
        model.save()
    }

    private func showMenu() {
        let m = NSMenu()
        m.addItem(withTitle: "Apri la miniera", action: #selector(openFromMenu), keyEquivalent: "").target = self
        m.addItem(withTitle: model.engine.isPaused ? "Riprendi lo scavo" : "Metti in pausa", action: #selector(pauseFromMenu), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Esporta salvataggio…", action: #selector(exportFromMenu), keyEquivalent: "").target = self
        m.addItem(withTitle: "Importa salvataggio…", action: #selector(importFromMenu), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Esci da MacMiner", action: #selector(quit), keyEquivalent: "q").target = self
        item.menu = m
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func openFromMenu() { togglePopover() }
    @objc private func pauseFromMenu() { model.togglePause() }
    @objc private func exportFromMenu() { model.exportSave() }
    @objc private func importFromMenu() { model.importSave() }
    @objc private func quit() { NSApp.terminate(nil) }

    private func updateTitle() {
        let e = model.engine
        var text: String
        switch model.barMode {
        case .icon: text = ""
        case .pixels: text = e.isPaused ? "pausa" : NumberFormat.short(e.pixelsPerSecond) + "/s"
        case .pixelsAndGems:
            text = (e.isPaused ? "pausa" : NumberFormat.short(e.pixelsPerSecond) + "/s") + "  ◆ " + NumberFormat.short(e.state.gems)
        }
        guard text != lastTitle, let button = item.button else { return }
        lastTitle = text
        button.attributedTitle = NSAttributedString(string: text.isEmpty ? "" : " " + text, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize - 1, weight: .medium),
        ])
        button.setAccessibilityValue(text.isEmpty ? nil : "\(text) pixel al secondo")
    }
}
