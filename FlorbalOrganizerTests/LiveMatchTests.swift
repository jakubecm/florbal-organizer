import Foundation
import SwiftData
import Testing
@testable import FlorbalOrganizer

struct MatchClockTests {
    let t0 = Date(timeIntervalSinceReferenceDate: 1_000_000)

    @Test func stoppedClockHasNoElapsedTime() {
        let clock = MatchClock(accumulatedSeconds: 0, runningSince: nil)
        #expect(clock.elapsed(at: t0.addingTimeInterval(500)) == 0)
        #expect(clock.minute(at: t0) == 1)
    }

    @Test func startPauseResumeAccumulates() {
        var clock = MatchClock(accumulatedSeconds: 0, runningSince: nil)
        clock.start(at: t0)
        #expect(clock.elapsed(at: t0.addingTimeInterval(90)) == 90)
        clock.pause(at: t0.addingTimeInterval(90))
        #expect(!clock.isRunning)
        #expect(clock.elapsed(at: t0.addingTimeInterval(1_000)) == 90)
        clock.start(at: t0.addingTimeInterval(1_000))
        #expect(clock.elapsed(at: t0.addingTimeInterval(1_030)) == 120)
        #expect(clock.minute(at: t0.addingTimeInterval(1_030)) == 3)
    }

    @Test func startTwiceKeepsOriginalStart() {
        var clock = MatchClock(accumulatedSeconds: 10, runningSince: nil)
        clock.start(at: t0)
        clock.start(at: t0.addingTimeInterval(50))
        #expect(clock.elapsed(at: t0.addingTimeInterval(60)) == 70)
    }

    @Test func clockBeforeStartDateNeverGoesNegative() {
        let clock = MatchClock(accumulatedSeconds: 5, runningSince: t0)
        #expect(clock.elapsed(at: t0.addingTimeInterval(-30)) == 5)
    }

    @Test(arguments: [(0.0, "00:00"), (59.9, "00:59"), (61, "01:01"), (3_725, "1:02:05")])
    func formatting(seconds: Double, expected: String) {
        #expect(MatchClock.format(seconds) == expected)
    }

    @Test(arguments: [(0.0, 1), (59.0, 1), (60.0, 2), (1_199.0, 20)])
    func minuteOfGoal(seconds: Double, expected: Int) {
        #expect(MatchClock(accumulatedSeconds: seconds, runningSince: nil).minute(at: t0) == expected)
    }
}

struct GoalDraftTests {
    let a = UUID(), b = UUID(), outsider = UUID()

    @Test func validDraftIsKept() {
        let draft = GoalDraft(scorerID: a, assistID: b).normalized(teamPlayerIDs: [a, b])
        #expect(draft == GoalDraft(scorerID: a, assistID: b))
    }

    @Test func playersFromOtherTeamAreDropped() {
        #expect(GoalDraft(scorerID: outsider, assistID: a).normalized(teamPlayerIDs: [a, b]) == GoalDraft())
        #expect(GoalDraft(scorerID: a, assistID: outsider).normalized(teamPlayerIDs: [a, b]) == GoalDraft(scorerID: a))
    }

    @Test func assistNeedsScorerAndDiffersFromScorer() {
        #expect(GoalDraft(scorerID: nil, assistID: a).normalized(teamPlayerIDs: [a, b]) == GoalDraft())
        #expect(GoalDraft(scorerID: a, assistID: a).normalized(teamPlayerIDs: [a, b]) == GoalDraft(scorerID: a))
    }
}

@MainActor
struct LiveMatchModelTests {
    let container = AppSchema.makeContainer(inMemory: true)
    let p1 = UUID(), p2 = UUID(), p3 = UUID()

    /// Fake clock advanced manually by the test.
    final class FakeNow {
        var date = Date(timeIntervalSinceReferenceDate: 2_000_000)
    }

    private func makeModel(_ now: FakeNow) -> LiveMatchModel {
        let match = Match(teamNames: ["Žlutí", "Barevní"], teamColorHexes: ["#F5C518", "#7B3FE4"], participants: [
            MatchParticipant(playerID: p1, teamIndex: 0, isGoalie: false),
            MatchParticipant(playerID: p2, teamIndex: 0, isGoalie: false),
            MatchParticipant(playerID: p3, teamIndex: 1, isGoalie: true),
        ])
        container.mainContext.insert(match)
        return LiveMatchModel(match: match, context: container.mainContext, now: { now.date })
    }

    @Test func goalGetsCurrentMinuteAndCountsForTeam() {
        let now = FakeNow()
        let model = makeModel(now)
        model.toggleClock()
        now.date += 125 // 2:05 → 3rd minute
        let goal = model.addGoal(team: 0, draft: GoalDraft(scorerID: p1, assistID: p2))
        #expect(goal.minute == 3)
        #expect(model.score(0) == 1 && model.score(1) == 0)
        #expect(goal.scorerID == p1 && goal.assistID == p2)
    }

    @Test func goalWithoutScorerAndInvalidPlayersIsSanitized() {
        let now = FakeNow()
        let model = makeModel(now)
        let anonymous = model.addGoal(team: 1, draft: GoalDraft())
        #expect(anonymous.scorerID == nil)
        // p1 plays for team 0, so it cannot score for team 1.
        let invalid = model.addGoal(team: 1, draft: GoalDraft(scorerID: p1, assistID: p3))
        #expect(invalid.scorerID == nil && invalid.assistID == nil)
        #expect(model.score(1) == 2)
    }

    @Test func undoRemovesMostRecentGoal() throws {
        let now = FakeNow()
        let model = makeModel(now)
        model.addGoal(team: 0, draft: GoalDraft(scorerID: p1))
        now.date += 10
        model.addGoal(team: 1, draft: GoalDraft(scorerID: p3))
        model.undoLastGoal()
        #expect(model.score(0) == 1 && model.score(1) == 0)
        #expect(try container.mainContext.fetch(FetchDescriptor<Goal>()).count == 1)
        model.undoLastGoal()
        #expect(!model.canUndo)
    }

    @Test func editAndDeleteGoal() {
        let now = FakeNow()
        let model = makeModel(now)
        let goal = model.addGoal(team: 0, draft: GoalDraft(scorerID: p1))
        model.update(goal, draft: GoalDraft(scorerID: p2, assistID: p1), minute: 17)
        #expect(goal.scorerID == p2 && goal.assistID == p1 && goal.minute == 17)
        model.delete(goal)
        #expect(model.goals.isEmpty)
    }

    @Test func runningClockSurvivesReloadFromStore() throws {
        let now = FakeNow()
        let model = makeModel(now)
        model.toggleClock()
        now.date += 300
        model.addGoal(team: 0, draft: GoalDraft(scorerID: p1))

        // Simulate an app restart: fetch the match again in a fresh context.
        let freshContext = ModelContext(container)
        let reloaded = try #require(try freshContext.fetch(FetchDescriptor<Match>()).first)
        #expect(reloaded.status == .live)
        #expect(reloaded.goals.count == 1)
        #expect(reloaded.clock.isRunning)
        #expect(reloaded.clock.elapsed(at: now.date + 60) == 360)
    }

    @Test func pausingStoresAccumulatedTime() {
        let now = FakeNow()
        let model = makeModel(now)
        model.toggleClock()
        now.date += 42
        model.toggleClock()
        #expect(!model.isRunning)
        #expect(model.match.accumulatedSeconds == 42)
        now.date += 1_000
        #expect(model.elapsed(at: now.date) == 42)
    }
}
