import AppKit
import Observation
import ServiceManagement
import SpriteKit
import UniformTypeIdentifiers
import UserNotifications
import MacMinerCore

/// Cosa mostra la voce nella menu bar.
enum BarMode: String, CaseIterable, Identifiable {
    case icon, pixels, pixelsAndGems
    var id: String { rawValue }
    var label: String {
        switch self {
        case .icon: "Solo icona"
        case .pixels: "Pixel/s"
        case .pixelsAndGems: "Pixel/s + gemme"
        }
    }
}

enum BuyMode: String, CaseIterable, Identifiable {
    case one, ten, max
    var id: String { rawValue }
    var label: String {
        switch self {
        case .one: "×1"
        case .ten: "×10"
        case .max: "MAX"
        }
    }
}

struct Toast: Identifiable, Equatable {
    enum Kind: Equatable { case gem(GemType), unlock, biome, vein, contract, info }
    let id = UUID()
    let kind: Kind
    let text: String
}

/// Stato dell'app intorno al motore: tempo, salvataggi, impostazioni, notifiche.
@MainActor
@Observable
final class AppModel {
    let engine: GameEngine
    let store: SaveStore

    var isPopoverOpen = false { didSet { popoverChanged() } }
    var offlineReport: OfflineReport?
    var toast: Toast?
    var buyMode: BuyMode = .one
    var loadError: String?

    var barMode: BarMode { didSet { defaults.set(barMode.rawValue, forKey: "barMode"); onBarChange?() } }
    var quality: GraphicsQuality { didSet { defaults.set(quality.rawValue, forKey: "quality"); scene?.quality = quality } }
    var notifyRareGems: Bool { didSet { defaults.set(notifyRareGems, forKey: "notifyRare"); if notifyRareGems { requestNotifications() } } }
    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                showToast(.info, "Avvio al login non disponibile: \(error.localizedDescription)")
            }
            loginToggle += 1
        }
    }
    private var loginToggle = 0

    @ObservationIgnored var onBarChange: (() -> Void)?
    @ObservationIgnored var onRequestClosePopover: (() -> Void)?
    @ObservationIgnored private(set) var scene: MineScene?
    @ObservationIgnored private(set) var skView: SKView?
    @ObservationIgnored private let defaults = UserDefaults.standard
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var lastTick = Date()
    @ObservationIgnored private var lastSave = Date()
    @ObservationIgnored private var lastNotification = Date.distantPast
    @ObservationIgnored private var toastTask: Task<Void, Never>?

    init(store: SaveStore = SaveStore(directory: SaveStore.defaultDirectory)) {
        self.store = store
        barMode = BarMode(rawValue: UserDefaults.standard.string(forKey: "barMode") ?? "") ?? .pixels
        quality = GraphicsQuality(rawValue: UserDefaults.standard.string(forKey: "quality") ?? "") ?? .high
        notifyRareGems = UserDefaults.standard.object(forKey: "notifyRare") as? Bool ?? false

        var state = GameState()
        var error: String?
        switch store.load() {
        case .success(let s)?: state = s
        case .failure(let e)?:
            error = e.localizedDescription
            try? FileManager.default.copyItem(at: store.saveURL,
                                              to: store.directory.appendingPathComponent("save-illeggibile-\(Int(Date().timeIntervalSince1970)).json"))
        case nil: break
        }
        engine = GameEngine(state: state)
        loadError = error
        if let error { showToast(.info, "Salvataggio non leggibile, nuova partita. (\(error))") }

        if let r = engine.applyOffline(), r.elapsed > 60 { offlineReport = r }
        engine.addListener { [weak self] e in self?.handle(e) }
        lastTick = Date()
        startTimer()
    }

    // MARK: Tempo

    private func startTimer() {
        timer?.invalidate()
        let interval = isPopoverOpen ? 0.1 : 1.0
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = interval * 0.2
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        let now = Date()
        let dt = now.timeIntervalSince(lastTick)
        lastTick = now
        if dt > 5 {
            // Il Mac ha dormito o l'app è rimasta ferma: conta come tempo offline.
            engine.markSaved(now.addingTimeInterval(-dt))
            if let r = engine.applyOffline(now: now), r.elapsed > 60, !engine.isPaused { offlineReport = r }
        } else if dt > 0 {
            engine.tick(dt)
        }
        if now.timeIntervalSince(lastSave) >= 30 { save() }
        onBarChange?()
    }

    private func popoverChanged() {
        startTimer()
        skView?.isPaused = !isPopoverOpen
        if isPopoverOpen { scene?.snapCamera() }
    }

    func togglePause() {
        engine.isPaused.toggle()
        onBarChange?()
    }

    // MARK: Scena

    func makeSceneView() -> SKView {
        if let skView { return skView }
        let v = SKView(frame: NSRect(origin: .zero, size: MineScene.sceneSize))
        v.ignoresSiblingOrder = false
        v.allowsTransparency = false
        v.preferredFramesPerSecond = quality.framesPerSecond
        let s = MineScene(engine: engine)
        s.quality = quality
        v.presentScene(s)
        v.isPaused = !isPopoverOpen
        scene = s
        skView = v
        return v
    }

    // MARK: Eventi

    private func handle(_ e: GameEvent) {
        switch e {
        case let .layerBroken(_, finds, _):
            guard let best = finds.max(by: { $0.type.rawValue < $1.type.rawValue }) else { return }
            let total = finds.reduce(Big.zero) { $0 + $1.value }
            let n = finds.count
            showToast(.gem(best.type), "\(best.type.name)\(n > 1 ? " ×\(n)" : "") trovato! +\(NumberFormat.short(total))")
            if best.type.isRare { notifyRare(best.type, value: total) }
        case let .unlocked(id):
            showToast(.unlock, "Sbloccato: \(UpgradeSpec.spec(id).name)!")
        case let .biomeEntered(b):
            showToast(.biome, "Nuovo strato: \(b.name)")
        case .veinStarted:
            showToast(.vein, "Vena di gemme! Probabilità ×\(Int(Balance.veinChanceMultiplier))")
        case let .dwarfJoined(d):
            showToast(.info, "\(d.name) si unisce alla squadra!")
        case let .contractCompleted(c):
            showToast(.contract, "Contratto completato: \(c.title)")
        default:
            break
        }
    }

    func showToast(_ kind: Toast.Kind, _ text: String) {
        // Le gemme comuni non coprono un avviso più importante ancora visibile.
        if case .gem(let g) = kind, !g.isRare, let current = toast, !current.kind.isGem { return }
        toast = Toast(kind: kind, text: text)
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }

    // MARK: Negozio

    func claim(_ contractID: Int) {
        if engine.claimContract(contractID) { onBarChange?() }
    }

    func purchaseCount(_ id: UpgradeID) -> Int {
        switch buyMode {
        case .one: 1
        case .ten: 10
        case .max: max(1, engine.maxAffordable(id))
        }
    }

    func buy(_ id: UpgradeID) {
        if engine.buy(id, count: purchaseCount(id)) { onBarChange?() }
    }

    // MARK: Salvataggi

    func save() {
        lastSave = Date()
        engine.markSaved(lastSave)
        do {
            try store.save(engine.state)
        } catch {
            showToast(.info, "Salvataggio non riuscito: \(error.localizedDescription)")
        }
    }

    func exportSave() {
        onRequestClosePopover?()
        NSApp.activate()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        panel.nameFieldStringValue = "MacMiner-\(f.string(from: Date())).json"
        panel.title = "Esporta salvataggio"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try SaveCodec.encode(engine.state).write(to: url, options: .atomic)
        } catch {
            alert("Esportazione non riuscita", error.localizedDescription)
        }
    }

    func importSave() {
        onRequestClosePopover?()
        NSApp.activate()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.title = "Importa salvataggio"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            alert("Impossibile leggere il file", url.lastPathComponent)
            return
        }
        switch SaveCodec.decode(data) {
        case .failure(let e):
            alert("Salvataggio non valido", e.localizedDescription)
        case .success(let file):
            let cur = engine.state, new = file.state
            let df = DateFormatter()
            df.dateStyle = .medium
            df.timeStyle = .short
            func line(_ s: GameState) -> String {
                "\(s.depth) m · \(NumberFormat.short(s.gems)) gemme · \(NumberFormat.short(s.totalPixels)) pixel · \(NumberFormat.duration(s.playTime)) di gioco"
            }
            let text = """
            Attuale:  \(line(cur))
            File:       \(line(new))
            Salvato il \(df.string(from: file.savedAt)).

            La partita attuale verrà sostituita. Una copia di sicurezza viene salvata in \
            Application Support/MacMiner/backups.
            """
            let a = NSAlert()
            a.messageText = "Importare questo salvataggio?"
            a.informativeText = text
            a.addButton(withTitle: "Importa")
            a.addButton(withTitle: "Annulla")
            guard a.runModal() == .alertFirstButtonReturn else { return }
            do {
                try store.backup(cur, reason: "prima-import")
            } catch {
                alert("Backup non riuscito", "Importazione annullata: \(error.localizedDescription)")
                return
            }
            engine.replaceState(new)
            engine.markSaved(Date())
            offlineReport = nil
            scene?.snapCamera()
            save()
            showToast(.info, "Salvataggio importato")
        }
    }

    func resetGame() {
        onRequestClosePopover?()
        NSApp.activate()
        let a = NSAlert()
        a.messageText = "Ricominciare da zero?"
        a.informativeText = "Profondità, gemme e potenziamenti verranno azzerati. Una copia di sicurezza viene salvata in Application Support/MacMiner/backups."
        a.alertStyle = .warning
        a.addButton(withTitle: "Ricomincia")
        a.addButton(withTitle: "Annulla")
        guard a.runModal() == .alertFirstButtonReturn else { return }
        do {
            try store.backup(engine.state, reason: "prima-reset")
        } catch {
            alert("Backup non riuscito", "Reset annullato: \(error.localizedDescription)")
            return
        }
        engine.replaceState(GameState())
        offlineReport = nil
        scene?.snapCamera()
        save()
    }

    func revealBackups() {
        try? FileManager.default.createDirectory(at: store.backupDirectory, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([store.backupDirectory])
    }

    private func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }

    // MARK: Notifiche (silenziose)

    private var canNotify: Bool { Bundle.main.bundleIdentifier != nil }

    private func requestNotifications() {
        guard canNotify else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
    }

    private func notifyRare(_ g: GemType, value: Big) {
        guard notifyRareGems, canNotify, !isPopoverOpen, Date().timeIntervalSince(lastNotification) > 600 else { return }
        lastNotification = Date()
        let c = UNMutableNotificationContent()
        c.title = "\(g.name) trovato!"
        c.body = "+\(NumberFormat.short(value)) gemme a \(engine.state.depth) m. La squadra festeggia."
        c.sound = nil
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}

extension Toast.Kind {
    var isGem: Bool { if case .gem = self { true } else { false } }
}
