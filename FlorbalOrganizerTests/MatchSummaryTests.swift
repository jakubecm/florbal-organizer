import Foundation
import SwiftData
import Testing
@testable import FlorbalOrganizer

struct MatchRecordTests {
    let a = UUID(), b = UUID(), c = UUID(), d = UUID()

    private func record(_ goals: [GoalRecord], override: Int? = nil) -> MatchRecord {
        MatchRecord(
            id: UUID(),
            date: .now,
            participants: [
                .init(playerID: a, teamIndex: 0, isGoalie: false),
                .init(playerID: b, teamIndex: 0, isGoalie: false),
                .init(playerID: c, teamIndex: 1, isGoalie: false),
                .init(playerID: d, teamIndex: 1, isGoalie: true),
            ],
            goals: goals,
            advancingTeamOverride: override
        )
    }

    @Test func outcomeWinAndDraw() {
        let win = record([GoalRecord(teamIndex: 1, scorerID: c, minute: 3)])
        #expect(win.outcome == .win(team: 1))
        #expect(win.scores == [0, 1])
        #expect(record([]).outcome == .draw)
        let draw = record([GoalRecord(teamIndex: 0, minute: 1), GoalRecord(teamIndex: 1, minute: 2)])
        #expect(draw.outcome == .draw)
    }

    @Test func advancingTeamUsesOverrideOnlyAfterDraw() {
        #expect(record([], override: 1).advancingTeam == 1)
        #expect(record([], override: 1).outcome == .draw)
        #expect(record([GoalRecord(teamIndex: 0, minute: 1)], override: 1).advancingTeam == 0)
        #expect(record([]).advancingTeam == nil)
    }

    @Test func scorerLinesCombineGoalsAndAssists() {
        let match = record([
            GoalRecord(teamIndex: 0, scorerID: a, assistID: b, minute: 1),
            GoalRecord(teamIndex: 0, scorerID: a, minute: 5),
            GoalRecord(teamIndex: 0, scorerID: b, assistID: a, minute: 8),
            GoalRecord(teamIndex: 0, scorerID: nil, minute: 9),
            GoalRecord(teamIndex: 1, scorerID: c, minute: 10),
        ])
        let lines = match.scorerLines(team: 0)
        #expect(lines == [
            ScorerLine(playerID: a, goals: 2, assists: 1),
            ScorerLine(playerID: b, goals: 1, assists: 1),
            ScorerLine(playerID: nil, goals: 1, assists: 0),
        ])
        #expect(match.scorerLines(team: 1) == [ScorerLine(playerID: c, goals: 1, assists: 0)])
    }

    @Test func assistOnlyPlayerHasLine() {
        let match = record([GoalRecord(teamIndex: 1, scorerID: nil, assistID: d, minute: 1)])
        #expect(match.scorerLines(team: 1).contains(ScorerLine(playerID: d, goals: 0, assists: 1)))
        #expect(match.teamIndex(of: d) == 1)
    }
}

@MainActor
struct MatchLifecycleTests {
    let container = AppSchema.makeContainer(inMemory: true)
    let t0 = Date(timeIntervalSinceReferenceDate: 3_000_000)

    private func liveMatch() -> Match {
        let match = Match(teamNames: ["A", "B"], teamColorHexes: ["#000000", "#FFFFFF"], participants: [])
        match.runningSince = t0
        container.mainContext.insert(match)
        return match
    }

    @Test func finishStopsClockAndWaitsForConfirmation() {
        let match = liveMatch()
        MatchLifecycle.finish(match, at: t0.addingTimeInterval(600), in: container.mainContext)
        #expect(match.status == .finished)
        #expect(!match.clock.isRunning)
        #expect(match.accumulatedSeconds == 600)
        #expect(match.confirmedAt == nil)
    }

    @Test func reopenOnlyFromFinished() {
        let match = liveMatch()
        MatchLifecycle.finish(match, at: t0, in: container.mainContext)
        MatchLifecycle.reopen(match, in: container.mainContext)
        #expect(match.status == .live)
        MatchLifecycle.finish(match, at: t0, in: container.mainContext)
        MatchLifecycle.confirm(match, at: t0, in: container.mainContext)
        MatchLifecycle.reopen(match, in: container.mainContext)
        #expect(match.status == .confirmed)
    }

    @Test func confirmRequiresFinishedMatch() {
        let match = liveMatch()
        MatchLifecycle.confirm(match, at: t0, in: container.mainContext)
        #expect(match.status == .live)
        MatchLifecycle.finish(match, at: t0.addingTimeInterval(60), in: container.mainContext)
        MatchLifecycle.confirm(match, at: t0.addingTimeInterval(120), in: container.mainContext)
        #expect(match.status == .confirmed)
        #expect(match.confirmedAt == t0.addingTimeInterval(120))
    }

    @Test func discardDeletesMatchAndGoals() throws {
        let match = liveMatch()
        let goal = Goal(teamIndex: 0, minute: 1)
        container.mainContext.insert(goal)
        match.goals.append(goal)
        MatchLifecycle.discard(match, in: container.mainContext)
        #expect(try container.mainContext.fetch(FetchDescriptor<Match>()).isEmpty)
        #expect(try container.mainContext.fetch(FetchDescriptor<Goal>()).isEmpty)
    }

    @Test func recordSnapshotMirrorsMatch() {
        let p = UUID()
        let match = Match(teamNames: ["A", "B"], teamColorHexes: ["#000000", "#FFFFFF"], participants: [
            MatchParticipant(playerID: p, teamIndex: 1, isGoalie: true),
        ])
        container.mainContext.insert(match)
        let goal = Goal(teamIndex: 1, scorerID: p, minute: 7)
        container.mainContext.insert(goal)
        match.goals.append(goal)
        let record = match.record
        #expect(record.id == match.id)
        #expect(record.participants == [.init(playerID: p, teamIndex: 1, isGoalie: true)])
        #expect(record.goals == [GoalRecord(teamIndex: 1, scorerID: p, assistID: nil, minute: 7)])
        #expect(record.outcome == .win(team: 1))
    }
}
