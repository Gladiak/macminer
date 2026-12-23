import AppKit
import MacMinerCore
import SpriteKit

/// Pip in the scene: a swing on two ropes that goes down with the crew, and a bird with its own mind on it.
/// It sleeps during work shifts and at night, cheers for good finds, and now and then lands on a dwarf's helmet.
@MainActor
final class PipActor {
    private enum Act: Equatable { case perch, look, preen, sing, hop, cheer, scared, sleep, fly }

    /// Middle of the swing and top of its plank, in scene points from the top left.
    private static let home = CGPoint(x: 82, y: 74)
    /// Where the ropes leave the screen.
    private static let pivot: CGFloat = -40

    private let node = SKNode()
    private let bird = SKSpriteNode()
    private let plank = SKSpriteNode()
    private let ropes = [SKSpriteNode(), SKSpriteNode()]
    private var textures: [String: SKTexture] = [:]

    private var act = Act.perch
    /// Seconds the current act has gone on, and seconds it lasts.
    private var time = 0.0, length = 3.0
    private var blink = 2.0
    private var swing = 0.0, swingSpeed = 0.12
    private var facingLeft = false
    private var signIn = 0.0
    /// The helmet it sits on (nil: the swing), and the flight under way.
    private var seat: Int?
    private var flight: (from: CGPoint, to: Int?)?
    private var nextTrip = 35.0
    private(set) var position = home

    var isAsleep: Bool { act == .sleep }
    var calm = false

    func attach(to world: SKNode) {
        node.zPosition = 1.55
        world.addChild(node)
        for r in ropes {
            r.texture = texture("rope", PipArt.rope)
            r.anchorPoint = CGPoint(x: 0.5, y: 0)
            node.addChild(r)
        }
        plank.texture = texture("swing", PipArt.swing)
        plank.size = CGSize(width: PipArt.swing.width, height: PipArt.swing.height)
        plank.anchorPoint = CGPoint(x: 0.5, y: 1)
        node.addChild(plank)
        bird.size = CGSize(width: PipArt.width, height: PipArt.height)
        bird.anchorPoint = CGPoint(x: CGFloat(PipArt.feetX + 1) / CGFloat(PipArt.width), y: CGFloat(PipArt.height - PipArt.feetY) / CGFloat(PipArt.height))
        bird.zPosition = 0.05
        node.addChild(bird)
    }

    private func texture(_ key: String, _ image: @autoclosure () -> PixelImage) -> SKTexture {
        if let t = textures[key] { return t }
        let t = SKTexture(cgImage: image().cgImage())
        t.filteringMode = .nearest
        textures[key] = t
        return t
    }

    // MARK: What happens around it

    private func begin(_ a: Act, _ seconds: Double) { act = a; time = 0; length = seconds; signIn = 0 }

    func cheer() { if act != .fly { begin(.cheer, 2.6) } }
    func startle() {
        swingSpeed += 0.5
        if act != .fly { begin(.scared, 0.9) }
    }
    /// A layer broke: the winch gives a small jerk.
    func nudge() { swingSpeed += swingSpeed >= 0 ? 0.05 : -0.05 }
    func petted() {
        if act != .fly { begin(.cheer, 1.6) }
        pop(PipArt.heart, "heart", dx: 6)
        pop(PipArt.heart, "heart", dx: -6, delay: 0.25)
    }

    /// Whether a click lands on it (scene points from the top left).
    func contains(_ p: CGPoint) -> Bool { abs(p.x - position.x) < 17 && p.y > position.y - 30 && p.y < position.y + 7 }

    // MARK: Every frame

    /// `helmets`: tops of the dwarves' heads, in scene points from the top left. `drowsy`: a shift or the night.
    func update(_ dt: Double, plumage: Plumage, helmets: [Int: CGPoint], drowsy: Bool, clock: Double) {
        // A pendulum with a little breeze.
        swingSpeed += (-swing * 3.2 - swingSpeed * 0.35 + (calm ? 0 : sin(clock * 0.7) * 0.03)) * dt
        swing = max(-0.16, min(0.16, swing + swingSpeed * dt))
        let H = MineScene.sceneSize.height
        func onSwing(_ dy: CGFloat = 0) -> CGPoint {
            let r = Self.home.y - Self.pivot - dy
            return CGPoint(x: Self.home.x + sin(swing) * r, y: Self.pivot + cos(swing) * r)
        }
        let seatPoint = onSwing()
        plank.position = CGPoint(x: seatPoint.x.rounded(), y: H - seatPoint.y.rounded())
        plank.zRotation = CGFloat(swing)
        for (i, r) in ropes.enumerated() {
            let x = CGFloat(i == 0 ? -13 : 13)
            r.size = CGSize(width: 2, height: Self.home.y - Self.pivot)
            r.position = CGPoint(x: plank.position.x + x, y: plank.position.y + x * CGFloat(swing))
            r.zRotation = CGFloat(swing)
        }

        time += dt
        blink -= dt
        if blink < -0.13 { blink = .random(in: 1.8...5) }
        nextTrip -= dt
        if time >= length { next(drowsy: drowsy, helmets: helmets) }
        if drowsy, act == .perch || act == .look, seat == nil { begin(.sleep, 6) }

        func place(_ s: Int?) -> CGPoint { s.flatMap { helmets[$0] } ?? seatPoint }
        var lift: CGFloat = 0
        let pose: PipArt.Pose
        switch act {
        case .perch: pose = blink < 0 ? .blink : .perch
        case .look: pose = .back
        case .preen: pose = .preen
        case .sing:
            pose = sin(time * 9) > -0.2 ? .sing : .perch
            sign(every: 0.7, dt) { pop(PipArt.note, "note", dx: 9) }
        case .hop:
            lift = CGFloat(abs(sin(time / length * .pi * 2))) * 4
            pose = .perch
        case .cheer:
            lift = calm ? 0 : CGFloat(abs(sin(time * 9))) * 6
            pose = Int(time * 11) % 2 == 0 ? .wingsUp : .wingsDown
        case .scared:
            lift = CGFloat(max(0, 1 - time * 2)) * 8
            pose = time < 0.35 ? .wingsUp : .blink
        case .sleep:
            pose = .sleep
            sign(every: 2.4, dt) { pop(PipArt.sleepy, "z", dx: 9) }
        case .fly: pose = Int(time * 13) % 2 == 0 ? .wingsUp : .wingsDown
        }
        if act == .fly, let f = flight {
            let k = min(1, time / length), e = CGFloat(k * k * (3 - 2 * k)), to = place(f.to)
            let was = position.x
            position = CGPoint(x: f.from.x + (to.x - f.from.x) * e, y: f.from.y + (to.y - f.from.y) * e - CGFloat(sin(k * .pi)) * 26)
            if abs(position.x - was) > 0.05 { facingLeft = position.x < was }
            if k >= 1 { seat = f.to; flight = nil; begin(.hop, 0.35); if f.to == nil { swingSpeed += 0.1 } }
        } else {
            if let s = seat, helmets[s] == nil { seat = nil }
            position = place(seat)
            position.y -= lift
        }
        // Breathing: one pixel, slowly.
        bird.yScale = act == .sleep ? 1 + CGFloat(sin(clock * 1.6)) * 0.03 : 1
        bird.texture = texture("\(plumage.rawValue)-\(pose)-\(PipArt.cap)", PipArt.image(plumage, pose))
        bird.xScale = facingLeft ? -1 : 1
        bird.zRotation = seat == nil && act != .fly ? CGFloat(swing) : 0
        bird.position = CGPoint(x: position.x.rounded(), y: H - position.y.rounded())
    }

    private func sign(every seconds: Double, _ dt: Double, _ body: () -> Void) {
        signIn -= dt
        if signIn <= 0 { signIn = seconds; body() }
    }

    /// Chooses what to do next.
    private func next(drowsy: Bool, helmets: [Int: CGPoint]) {
        if seat != nil {
            // Ten seconds on a helmet are enough, or less if it is bedtime.
            if drowsy || Double.random(in: 0...1) < 0.35 { return fly(to: nil) }
        } else if drowsy {
            return begin(.sleep, 6)
        } else if nextTrip <= 0, !calm, let who = helmets.keys.randomElement() {
            nextTrip = .random(in: 45...100)
            return fly(to: who)
        }
        if act != .perch { return begin(.perch, .random(in: 1.5...4)) }
        switch Double.random(in: 0...1) {
        case ..<0.3: begin(.look, .random(in: 0.8...2))
        case ..<0.5: begin(.hop, 0.5); if Bool.random() { facingLeft.toggle() }
        case ..<0.75: begin(.preen, 1.4)
        default: begin(.sing, 1.6)
        }
    }

    private func fly(to s: Int?) {
        flight = (position, s)
        begin(.fly, 1.5)
    }

    /// For the snapshot tool: starts an act at once.
    func rehearse(_ name: String) {
        switch name {
        case "sing": begin(.sing, 9)
        case "cheer": begin(.cheer, 9)
        case "trip": nextTrip = 0; begin(.perch, 0.1)
        case "pet": petted()
        default: break
        }
    }

    private func pop(_ image: PixelImage, _ key: String, dx: CGFloat, delay: Double = 0) {
        let n = SKSpriteNode(texture: texture(key, image), size: CGSize(width: image.width, height: image.height))
        n.position = CGPoint(x: bird.position.x + dx, y: bird.position.y + 26)
        n.alpha = 0
        n.zPosition = 0.1
        node.addChild(n)
        n.run(.sequence([.wait(forDuration: delay), .fadeIn(withDuration: 0.12),
                         .group([.moveBy(x: dx / 2, y: 14, duration: 1.3), .sequence([.wait(forDuration: 0.8), .fadeOut(withDuration: 0.5)])]),
                         .removeFromParent()]))
    }
}
