import Foundation
import Observation
import SwiftData

/// Operations on a running match. Every change is saved immediately,
/// so the match survives the app being closed or killed.
@MainActor
@Observable
final class LiveMatchModel {
    let match: Match
    private let context: ModelContext
    private let now: () -> Date

    init(match: Match, context: ModelContext, now: @escaping () -> Date = Date.init) {
        self.match = match
        self.context = context
        self.now = now
    }

    // MARK: Clock

    var isRunning: Bool { match.clock.isRunning }

    func elapsed(at date: Date) -> TimeInterval { match.clock.elapsed(at: date) }

    func currentMinute() -> Int { match.clock.minute(at: now()) }

    func toggleClock() {
        var clock = match.clock
        if clock.isRunning { clock.pause(at: now()) } else { clock.start(at: now()) }
        match.clock = clock
        save()
    }

    // MARK: Goals

    var goals: [Goal] { match.orderedGoals }

    func score(_ team: Int) -> Int { match.score(ofTeam: team) }

    func playerIDs(inTeam team: Int) -> [UUID] { match.playerIDs(inTeam: team) }

    @discardableResult
    func addGoal(team: Int, draft: GoalDraft, minute: Int? = nil) -> Goal {
        let clean = draft.normalized(teamPlayerIDs: Set(playerIDs(inTeam: team)))
        let goal = Goal(
            teamIndex: team,
            scorerID: clean.scorerID,
            assistID: clean.assistID,
            minute: max(1, minute ?? currentMinute()),
            createdAt: now()
        )
        context.insert(goal)
        match.goals.append(goal)
        save()
        return goal
    }

    func update(_ goal: Goal, draft: GoalDraft, minute: Int) {
        let clean = draft.normalized(teamPlayerIDs: Set(playerIDs(inTeam: goal.teamIndex)))
        goal.scorerID = clean.scorerID
        goal.assistID = clean.assistID
        goal.minute = max(1, minute)
        save()
    }

    func delete(_ goal: Goal) {
        match.goals.removeAll { $0.id == goal.id }
        context.delete(goal)
        save()
    }

    var canUndo: Bool { !match.goals.isEmpty }

    /// Removes the most recently entered goal.
    func undoLastGoal() {
        guard let last = goals.last else { return }
        delete(last)
    }

    // MARK: Lifecycle

    /// Ends play (status `.finished`); the summary screen takes over.
    func finish() {
        MatchLifecycle.finish(match, at: now(), in: context)
    }

    private func save() {
        try? context.save()
    }
}
