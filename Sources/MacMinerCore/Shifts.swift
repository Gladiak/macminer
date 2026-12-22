import Foundation

/// A work shift: a timer for the player's own work. When it ends the crew hands over a pack of rare gems.
/// It only ever pays: ending early keeps what was earned, and opening the game changes nothing. Design: workbook §5c.
public enum WorkShift: Int, CaseIterable, Sendable, Identifiable {
    case short = 25, long = 50

    /// Seconds of shift for one rare gem.
    public static let secondsPerFind = 750.0

    public var id: Int { rawValue }
    public var minutes: Int { rawValue }
    /// Seconds.
    public var length: Double { Double(rawValue) * 60 }
    /// Rare gems of a full shift.
    public var finds: Int { Int(length / Self.secondsPerFind) }
}

extension GameEngine {
    /// The shift under way or over, if any.
    public var currentShift: WorkShift? {
        state.shiftLength > 0 ? WorkShift.allCases.first { $0.length == state.shiftLength } : nil
    }

    public var isOnShift: Bool { currentShift != nil && state.shiftRemaining > 0 }
    /// Finished, with the pack still to collect.
    public var isShiftOver: Bool { currentShift != nil && state.shiftRemaining <= 0 }

    /// 0...1.
    public var shiftProgress: Double {
        guard let s = currentShift else { return 0 }
        return min(1, max(0, 1 - state.shiftRemaining / s.length))
    }

    /// Rare gems earned so far.
    public var shiftFinds: Int {
        guard let s = currentShift else { return 0 }
        if isShiftOver { return finds(of: s) }
        return Int(((state.shiftLength - max(0, state.shiftRemaining)) / WorkShift.secondsPerFind + 1e-9).rounded(.down))
    }

    /// The pack the shift is worth right now (nil before the first gem).
    public func shiftLoot() -> ExpeditionLoot? {
        shiftFinds > 0 ? rareLoot(count: shiftFinds, serial: state.shiftSerial, salt: 56) : nil
    }
}
