import Foundation

/// Notices when the scene stops drawing while the popover is on screen.
/// SpriteKit can fail to start again after a long pause: the game goes on, but the dwarves stand still.
struct SceneWatchdog {
    enum Remedy { case none, restart, rebuild }

    /// Seconds without a frame before stepping in.
    static let patience = 0.8
    /// After this many failed remedies it only tries now and then.
    static let eagerTries = 4
    static let slowPatience = 15.0

    private var frames = -1
    private var since = Date.distantPast
    private(set) var tries = 0

    /// The popover has just opened: the first frame may take a moment.
    mutating func opened(at now: Date) {
        frames = -1
        since = now
        tries = 0
    }

    /// `visible`: the window is really on screen (a covered one may rightly stop drawing).
    mutating func check(frames drawn: Int, visible: Bool, at now: Date) -> Remedy {
        guard visible, drawn == frames else {
            if drawn != frames { tries = 0 }
            frames = drawn
            since = now
            return .none
        }
        guard now.timeIntervalSince(since) >= (tries < Self.eagerTries ? Self.patience : Self.slowPatience) else { return .none }
        since = now
        tries += 1
        return tries == 1 ? .restart : .rebuild
    }
}
