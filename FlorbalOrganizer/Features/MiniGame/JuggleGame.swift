import Foundation
import Observation

/// UI-facing state of the juggling game; the SpriteKit scene reports into it.
@MainActor
@Observable
final class JuggleGame {
    enum Phase: Equatable {
        case ready
        case playing
        case over
    }

    private(set) var phase: Phase = .ready
    private(set) var score = 0
    private(set) var level = 0
    /// Called once per finished game with the final score.
    var onGameOver: ((Int) -> Void)?

    func start() {
        score = 0
        level = 0
        phase = .playing
    }

    func registerTouch() {
        guard phase == .playing else { return }
        score += 1
        level = JuggleRules.level(forTouches: score)
    }

    func end() {
        guard phase == .playing else { return }
        phase = .over
        onGameOver?(score)
    }

    func reset() {
        score = 0
        level = 0
        phase = .ready
    }
}
