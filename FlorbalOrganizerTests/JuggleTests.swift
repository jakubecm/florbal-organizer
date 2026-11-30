import Foundation
import Testing
@testable import FlorbalOrganizer

struct JuggleRulesTests {
    @Test(arguments: [(0, 0), (4, 0), (5, 1), (14, 2), (-3, 0)])
    func levelEveryFiveTouches(touches: Int, level: Int) {
        #expect(JuggleRules.level(forTouches: touches) == level)
    }

    @Test func gravityIncreasesTenPercentPerLevelAndIsCapped() {
        #expect(JuggleRules.gravity(forTouches: 0) == JuggleRules.baseGravity)
        #expect(abs(JuggleRules.gravity(forTouches: 5) - JuggleRules.baseGravity * 1.1) < 0.0001)
        #expect(JuggleRules.gravity(forTouches: 10) < JuggleRules.gravity(forTouches: 5))
        #expect(JuggleRules.gravity(forTouches: 1_000) == JuggleRules.maxGravity)
    }

    @Test func bladeShrinksButNotBelowMinimum() {
        #expect(JuggleRules.bladeWidth(forTouches: 0) == JuggleRules.baseBladeWidth)
        #expect(JuggleRules.bladeWidth(forTouches: 5) < JuggleRules.baseBladeWidth)
        #expect(JuggleRules.bladeWidth(forTouches: 1_000) == JuggleRules.minBladeWidth)
    }

    @Test func launchSpeedReachesRequestedHeight() {
        let gravity = -5.0
        let speed = JuggleRules.launchSpeed(toHeight: 300, gravity: gravity)
        // v² = 2·a·h  →  h = v² / (2·a), with a in points/s².
        let acceleration = abs(gravity) * JuggleRules.pointsPerMeter
        #expect(abs(speed * speed / (2 * acceleration) - 300) < 0.001)
        #expect(JuggleRules.launchSpeed(toHeight: -10, gravity: gravity) == 0)
    }

    @Test func offCentreHitsPushBallSideways() {
        #expect(JuggleRules.horizontalSpeed(offset: 0, stickVelocityX: 0) == 0)
        #expect(JuggleRules.horizontalSpeed(offset: 1, stickVelocityX: 0) > 0)
        #expect(JuggleRules.horizontalSpeed(offset: -1, stickVelocityX: 0) < 0)
        #expect(JuggleRules.horizontalSpeed(offset: 5, stickVelocityX: 0) == JuggleRules.horizontalSpeed(offset: 1, stickVelocityX: 0))
        #expect(JuggleRules.horizontalSpeed(offset: 0, stickVelocityX: 400) == 100)
    }

    @Test func newBestOnlyWhenStrictlyHigher() {
        #expect(JuggleRules.isNewBest(score: 11, best: 10))
        #expect(!JuggleRules.isNewBest(score: 10, best: 10))
    }
}

@MainActor
struct JuggleGameTests {
    @Test func touchesCountOnlyWhilePlaying() {
        let game = JuggleGame()
        game.registerTouch()
        #expect(game.score == 0)
        game.start()
        for _ in 0..<6 { game.registerTouch() }
        #expect(game.score == 6)
        #expect(game.level == 1)
    }

    @Test func endReportsScoreOnce() {
        let game = JuggleGame()
        var reported: [Int] = []
        game.onGameOver = { reported.append($0) }
        game.start()
        game.registerTouch()
        game.end()
        game.end()
        #expect(game.phase == .over)
        #expect(reported == [1])
        game.registerTouch()
        #expect(game.score == 1)
    }

    @Test func resetReturnsToReady() {
        let game = JuggleGame()
        game.start()
        game.registerTouch()
        game.end()
        game.reset()
        #expect(game.phase == .ready && game.score == 0 && game.level == 0)
    }
}
