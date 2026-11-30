import Foundation

/// Rules of the stick-juggling mini game, kept pure so they can be tested.
/// Physics follow SpriteKit conventions: gravity in m/s², 1 m = 150 points.
enum JuggleRules {
    static let pointsPerMeter = 150.0
    static let touchesPerLevel = 5
    static let baseGravity = -5.0
    static let maxGravity = -14.0
    static let baseBladeWidth = 120.0
    static let minBladeWidth = 56.0
    /// Ignore repeated contacts within this time (one hit = one touch).
    static let hitCooldown = 0.15

    /// 0 for the first 5 touches, then +1 every 5 touches.
    static func level(forTouches touches: Int) -> Int {
        max(0, touches) / touchesPerLevel
    }

    /// Gravity grows by 10 % per level, capped.
    static func gravity(forTouches touches: Int) -> Double {
        max(maxGravity, baseGravity * pow(1.1, Double(level(forTouches: touches))))
    }

    /// The blade shrinks by 5 % per level, down to a minimum.
    static func bladeWidth(forTouches touches: Int) -> Double {
        max(minBladeWidth, baseBladeWidth * pow(0.95, Double(level(forTouches: touches))))
    }

    /// Upward speed (points/s) needed to rise `height` points under `gravity` (m/s²).
    static func launchSpeed(toHeight height: Double, gravity: Double) -> Double {
        sqrt(2 * abs(gravity) * pointsPerMeter * max(0, height))
    }

    /// Sideways speed after a hit: hitting off-centre pushes the ball that way,
    /// and part of the stick's own movement is transferred.
    /// - Parameter offset: contact point relative to blade centre, −1 (left edge) … 1 (right edge).
    static func horizontalSpeed(offset: Double, stickVelocityX: Double) -> Double {
        let clamped = min(max(offset, -1), 1)
        return clamped * 220 + stickVelocityX * 0.25
    }

    static func isNewBest(score: Int, best: Int) -> Bool {
        score > best
    }
}
