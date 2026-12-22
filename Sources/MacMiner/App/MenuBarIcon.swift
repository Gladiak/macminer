import AppKit
import MacMinerCore

/// The menu bar icon: a dwarf whose beard is a gem. The beard fills while the layer breaks (or during a
/// work shift, as its timer), the helmet lamp
/// lights up when something waits to be collected.
/// The dwarf is a template image, so macOS colors it for any menu bar; the light is drawn over it by `MenuBarLamp`.
@MainActor
enum MenuBarIcon {
    static let size: CGFloat = 18
    /// Steps of the beard: enough to see it move, few enough to redraw it rarely.
    static let steps = 12
    /// Below this many seconds per layer the beard stays full: at one update per second it would only flicker.
    static let slowLayer = 10.0

    private static var cache: [Int: NSImage] = [:]

    /// The step to show, 0...`steps`.
    static func step(progress: Double, layersPerSecond: Double) -> Int {
        guard layersPerSecond * slowLayer <= 1 else { return steps }
        return step(progress)
    }

    /// During a work shift the beard is its timer, otherwise it follows the layer.
    static func step(for e: GameEngine) -> Int {
        e.currentShift != nil ? step(e.shiftProgress) : step(progress: e.layerProgress, layersPerSecond: e.layersPerSecond)
    }

    private static func step(_ progress: Double) -> Int { min(steps, max(0, Int(progress * Double(steps) + 1e-9))) }

    static func image(step: Int, lit: Bool) -> NSImage {
        let key = step * 2 + (lit ? 1 : 0)
        if let i = cache[key] { return i }
        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            draw(fill: Double(step) / Double(steps), lit: lit)
            return true
        }
        image.isTemplate = true
        cache[key] = image
        return image
    }

    /// The lamp, in the icon's coordinates (origin at the bottom left).
    static func lampRect(radius: CGFloat) -> NSRect {
        NSRect(x: 9 - radius, y: 14.5 - radius, width: 2 * radius, height: 2 * radius)
    }
    static let lightRadius: CGFloat = 1.9

    nonisolated private static func polygon(_ p: [(CGFloat, CGFloat)]) -> NSBezierPath {
        let b = NSBezierPath()
        b.move(to: NSPoint(x: p[0].0, y: p[0].1))
        for q in p.dropFirst() { b.line(to: NSPoint(x: q.0, y: q.1)) }
        b.close()
        b.lineJoinStyle = .round
        b.lineWidth = 0.8
        return b
    }

    private static func draw(fill: Double, lit: Bool) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        // On a layer of its own: the holes must not cut what is behind the icon.
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        defer { ctx.endTransparencyLayer() }
        NSColor.black.set()
        // Helmet
        let dome = NSBezierPath()
        dome.move(to: NSPoint(x: 3.4, y: 11.8))
        dome.curve(to: NSPoint(x: 14.6, y: 11.8), controlPoint1: NSPoint(x: 3.4, y: 19.4), controlPoint2: NSPoint(x: 14.6, y: 19.4))
        dome.close()
        dome.fill()
        NSBezierPath(roundedRect: NSRect(x: 1.2, y: 10.4, width: 15.6, height: 2), xRadius: 1, yRadius: 1).fill()
        // Beard: faint where the layer still holds, solid from the bottom up.
        let beard = polygon([(2.9, 9.0), (15.1, 9.0), (15.6, 6.4), (9, 0.6), (2.4, 6.4)])
        ctx.saveGState()
        ctx.setAlpha(0.35)
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        beard.fill(); beard.stroke()
        ctx.endTransparencyLayer()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.clip(to: CGRect(x: 0, y: 0, width: size, height: 0.2 + 9.2 * fill))
        beard.fill(); beard.stroke()
        ctx.restoreGState()
        // Lamp and face are holes; a lit lamp needs a wider one, to keep the light off the helmet.
        ctx.saveGState()
        ctx.setBlendMode(.destinationOut)
        NSBezierPath(ovalIn: lampRect(radius: lit ? lightRadius + 0.8 : 1.5)).fill()
        polygon([(5.6, 9.8), (12.4, 9.8), (11.7, 7.0), (9, 5.6), (6.3, 7.0)]).fill()
        ctx.restoreGState()
        NSBezierPath(ovalIn: NSRect(x: 7.7, y: 6.9, width: 2.6, height: 2.5)).fill()
    }
}

/// The orange light, over the status item's button: a template image can't hold a color of its own.
final class MenuBarLamp: NSView {
    var isLit = false { didSet { if isLit != oldValue { needsDisplay = true } } }

    /// Clicks belong to the button underneath.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard isLit, let button = superview as? NSButton, let cell = button.cell as? NSButtonCell else { return }
        let icon = cell.imageRect(forBounds: button.bounds)
        var r = MenuBarIcon.lampRect(radius: MenuBarIcon.lightRadius)
        // The button is flipped, this view is not.
        let bottom = button.isFlipped ? button.bounds.height - icon.maxY : icon.minY
        r = r.offsetBy(dx: icon.minX, dy: bottom)
        NSColor.systemOrange.setFill()
        NSBezierPath(ovalIn: r).fill()
    }
}
