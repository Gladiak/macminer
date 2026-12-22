import Foundation

/// After many Rebirths Brunilda knows what the player would pick, and picks it when asked to: gifts, tunnels and roads
/// taken often enough, and the Dig order in front of a guardian. What she has not seen often stays for the player.
/// Design: workbook §5f.
public enum Foreman {
    public static let rebirths = 8
    /// Times something must have been taken before she takes it.
    static let sure = 2
}

extension GameEngine {
    public var isForemanOpen: Bool { state.rebirths >= Foreman.rebirths }

    /// The player's own choices teach her.
    func learn(_ taken: String, among offered: [String]) {
        for o in offered { state.late.habits["?" + o, default: 0] += 1 }
        state.late.habits[taken, default: 0] += 1
    }

    /// How often the player takes `key` when it is there, or nil when she has not seen enough.
    func liking(_ key: String) -> Double? {
        let taken = state.late.habits[key, default: 0]
        return taken < Foreman.sure ? nil : Double(taken) / Double(max(1, state.late.habits["?" + key, default: 0]))
    }

    private func favorite<T: RawRepresentable>(_ offer: [T]) -> T? where T.RawValue == String {
        offer.compactMap { o in liking(o.rawValue).map { (o, $0) } }.max { $0.1 < $1.1 }?.0
    }

    /// Makes the choices she is sure about. Returns the names of what she took.
    @discardableResult
    public func foremanRound() -> [String] {
        guard isForemanOpen, !isPaused else { return [] }
        var made: [String] = []
        while let offer = giftOffer, let g = favorite(offer), choose(g, byForeman: true) { made.append(g.name) }
        if let offer = forkOffer, let t = favorite(offer + [.mainShaft]), choose(t, byForeman: true) { made.append(t.name) }
        while let id = pathToChoose, let p = favorite(ToolPath.roads(of: id)), choose(p, byForeman: true) { made.append(p.name) }
        if guardian != nil, areOrdersOpen, state.order != .dig, state.late.usualOrder == nil {
            state.late.usualOrder = state.order
            state.order = .dig
        } else if guardian == nil, let usual = state.late.usualOrder {
            state.order = usual
            state.late.usualOrder = nil
        }
        return made
    }
}
