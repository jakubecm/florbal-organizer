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
