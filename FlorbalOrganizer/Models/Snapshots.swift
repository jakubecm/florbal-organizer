import Foundation

extension Player {
    var snapshot: PlayerSnapshot {
        PlayerSnapshot(id: id, name: name, role: role, skills: skills)
    }
}

extension Match {
    /// Builds a match from balanced teams (team index = position in `teams`).
    convenience init(teams: [BalancedTeam], names: [String], colorHexes: [String], createdAt: Date = .now) {
        let participants = teams.enumerated().flatMap { index, team in
            team.members.map { MatchParticipant(playerID: $0.id, teamIndex: index, isGoalie: $0.id == team.goalie?.id) }
        }
        self.init(createdAt: createdAt, teamNames: names, teamColorHexes: colorHexes, participants: participants)
    }
}

extension Match {
    /// Persisted stopwatch state.
    var clock: MatchClock {
        get { MatchClock(accumulatedSeconds: accumulatedSeconds, runningSince: runningSince) }
        set {
            accumulatedSeconds = newValue.accumulatedSeconds
            runningSince = newValue.runningSince
        }
    }

    /// Goals in the order they were scored.
    var orderedGoals: [Goal] {
        goals.sorted { ($0.createdAt, $0.minute) < ($1.createdAt, $1.minute) }
    }
}

extension Match {
    var record: MatchRecord {
        MatchRecord(
            id: id,
            date: createdAt,
            participants: participants.map { .init(playerID: $0.playerID, teamIndex: $0.teamIndex, isGoalie: $0.isGoalie) },
            goals: orderedGoals.map { GoalRecord(teamIndex: $0.teamIndex, scorerID: $0.scorerID, assistID: $0.assistID, minute: $0.minute) },
            teamCount: max(teamNames.count, 2),
            advancingTeamOverride: winnerOverrideIndex
        )
    }
}
