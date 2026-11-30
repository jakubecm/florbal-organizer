import Foundation

/// Value snapshot of a goal for pure calculations.
struct GoalRecord: Hashable, Sendable {
    var teamIndex: Int
    var scorerID: UUID?
    var assistID: UUID?
    var minute: Int
}

/// Value snapshot of a match (participants + goal events) for summaries and statistics.
struct MatchRecord: Hashable, Sendable, Identifiable {
    struct Participant: Hashable, Sendable {
        var playerID: UUID
        var teamIndex: Int
        var isGoalie: Bool
    }

    enum Outcome: Equatable, Sendable {
        case win(team: Int)
        case draw
    }

    var id: UUID
    var date: Date
    var participants: [Participant]
    var goals: [GoalRecord]
    var teamCount = 2
    /// Team chosen to advance after a draw (tournament). Does not change W/D/L statistics.
    var advancingTeamOverride: Int?

    func score(ofTeam team: Int) -> Int {
        goals.filter { $0.teamIndex == team }.count
    }

    var scores: [Int] { (0..<teamCount).map(score(ofTeam:)) }

    /// Result by goals (draw stays a draw even if a tournament winner was picked).
    var outcome: Outcome {
        let scores = scores
        guard let best = scores.max() else { return .draw }
        let leaders = scores.indices.filter { scores[$0] == best }
        return leaders.count == 1 ? .win(team: leaders[0]) : .draw
    }

    /// Team that advances in a bracket: the winner, or the override after a draw.
    var advancingTeam: Int? {
        if case .win(let team) = outcome { return team }
        return advancingTeamOverride
    }

    func teamIndex(of playerID: UUID) -> Int? {
        participants.first { $0.playerID == playerID }?.teamIndex
    }

    /// Scorers of one team: (player or nil for unknown, goals, assists), sorted by goals then assists.
    func scorerLines(team: Int) -> [ScorerLine] {
        var goalsBy: [UUID?: Int] = [:]
        var assistsBy: [UUID: Int] = [:]
        for goal in goals where goal.teamIndex == team {
            goalsBy[goal.scorerID, default: 0] += 1
            if let assist = goal.assistID { assistsBy[assist, default: 0] += 1 }
        }
        var keys = Set(goalsBy.keys)
        keys.formUnion(assistsBy.keys.map { Optional($0) })
        return keys.map { key in
            ScorerLine(playerID: key, goals: goalsBy[key] ?? 0, assists: key.flatMap { assistsBy[$0] } ?? 0)
        }
        .sorted { lhs, rhs in
            if lhs.goals != rhs.goals { return lhs.goals > rhs.goals }
            if lhs.assists != rhs.assists { return lhs.assists > rhs.assists }
            // Unknown scorer last, then stable by UUID.
            return (lhs.playerID?.uuidString ?? "~") < (rhs.playerID?.uuidString ?? "~")
        }
    }
}

struct ScorerLine: Hashable, Sendable {
    /// `nil` = goals without a recorded scorer.
    var playerID: UUID?
    var goals: Int
    var assists: Int
}
