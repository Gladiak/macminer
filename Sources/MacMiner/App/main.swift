import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var model: AppModel?
    private var statusBar: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = AppModel()
        self.model = model
        statusBar = StatusBarController(model: model)

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model?.save() }
        }
        ws.addObserver(forName: NSWorkspace.willPowerOffNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.model?.save() }
        }
        // A new player has nothing to look for in the menu bar yet: the mine opens by itself, under its icon.
        if model.isNewGame || model.offlineReport != nil || CommandLine.arguments.contains("--open") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                MainActor.assumeIsolated { self?.statusBar?.togglePopover() }
            }
        }
    }

    /// MacMiner opened again from the Finder or Spotlight while it runs: show the mine.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        model?.onRequestOpenPopover?()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.save()
    }
}

// Developer tools that run without starting the game.
let args = CommandLine.arguments
if let i = args.firstIndex(of: "--render-icon"), i + 1 < args.count {
    MainActor.assumeIsolated { AppIcon.writeIconset(to: URL(fileURLWithPath: args[i + 1])) }
    exit(0)
}
if let i = args.firstIndex(of: "--snapshot"), i + 1 < args.count {
    MainActor.assumeIsolated { DevSnapshot.run(output: URL(fileURLWithPath: args[i + 1]), args: args) }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.run()
