import Foundation
import Testing

@testable import MacMiner

@Suite("Scene watchdog")
struct SceneWatchdogTests {
    let start = Date(timeIntervalSince1970: 0)

    /// Checks every 0.1 s, as the app does; returns the remedies asked for.
    private func run(_ dog: inout SceneWatchdog, from: Double, seconds: Double, visible: Bool = true, frames: (Double) -> Int) -> [SceneWatchdog.Remedy] {
        stride(from: from, to: from + seconds, by: 0.1).compactMap {
            let r = dog.check(frames: frames($0), visible: visible, at: start.addingTimeInterval($0))
            return r == .none ? nil : r
        }
    }

    @Test("A scene that draws is left alone")
    func healthy() {
        var dog = SceneWatchdog()
        dog.opened(at: start)
        #expect(run(&dog, from: 0, seconds: 20) { Int($0 * 40) }.isEmpty)
    }

    @Test("A still scene is restarted, then rebuilt, then left mostly in peace")
    func stuck() {
        var dog = SceneWatchdog()
        dog.opened(at: start)
        let first = run(&dog, from: 0, seconds: 2) { _ in 7 }
        #expect(first == [.restart, .rebuild])
        #expect(run(&dog, from: 2, seconds: 60) { _ in 7 }.count <= 6)
        #expect(run(&dog, from: 62, seconds: 5) { Int($0 * 40) }.isEmpty && dog.tries == 0)
    }

    @Test("A covered window may stop drawing")
    func covered() {
        var dog = SceneWatchdog()
        dog.opened(at: start)
        #expect(run(&dog, from: 0, seconds: 20, visible: false) { _ in 7 }.isEmpty)
    }
}
