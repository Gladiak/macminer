import Foundation

/// When the crew calls. Something waits for an answer nearly all day long, and a lamp that is always lit says nothing:
/// questions are kept together and asked a few times a day. Design: workbook §5h.
public struct Lamp: Sendable, Equatable {
    /// Seconds of peace between two calls, and how long a call lasts when nobody looks.
    public static let peace: Double = 10800, glow: Double = 1800

    public private(set) var isLit = false
    /// Since when it is lit, and since when it rests.
    private var since = Date.distantPast
    public private(set) var rested: Date

    public init(rested: Date = .distantPast) { self.rested = rested }

    /// `looking`: the window is open. The end of a work shift always calls: the player asked for it, and it is the
    /// right moment for everything else too.
    public mutating func update(waiting: Bool, shiftOver: Bool, onShift: Bool, looking: Bool, at now: Date) {
        if rested > now { rested = now }
        if looking || onShift || !(waiting || shiftOver) {
            if looking || isLit { rested = now }
            isLit = false
        } else if shiftOver {
            (isLit, since) = (true, now)
        } else if isLit {
            if now.timeIntervalSince(since) >= Self.glow { (isLit, rested) = (false, now) }
        } else if now.timeIntervalSince(rested) >= Self.peace {
            (isLit, since) = (true, now)
        }
    }
}
