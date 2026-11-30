import Foundation

/// Manual adjustments of a balanced split (used by the setup screen). Sizes are not enforced here;
/// the UI shows the difference instead.
extension Array where Element == BalancedTeam {
    func teamIndex(of playerID: UUID) -> Int? {
        firstIndex { team in team.members.contains { $0.id == playerID } }
    }

    /// Moves a player to another team. A goalie stays a goalie if the target team has none
    /// and the player can play goal; otherwise the player joins the field.
    mutating func move(playerID: UUID, toTeam target: Int) {
        guard indices.contains(target), let source = teamIndex(of: playerID), source != target else { return }
        let player: PlayerSnapshot
        if self[source].goalie?.id == playerID {
            player = self[source].goalie!
            self[source].goalie = nil
            if self[target].goalie == nil, player.role.canPlayGoal {
                self[target].goalie = player
                return
            }
        } else {
            guard let fieldIndex = self[source].fieldPlayers.firstIndex(where: { $0.id == playerID }) else { return }
            player = self[source].fieldPlayers.remove(at: fieldIndex)
        }
        self[target].fieldPlayers.append(player)
    }

    /// Puts a field player in goal; the previous goalie of that team moves to the field.
    mutating func makeGoalie(playerID: UUID) {
        guard let team = teamIndex(of: playerID),
              let fieldIndex = self[team].fieldPlayers.firstIndex(where: { $0.id == playerID }),
              self[team].fieldPlayers[fieldIndex].role.canPlayGoal else { return }
        let player = self[team].fieldPlayers.remove(at: fieldIndex)
        if let previous = self[team].goalie {
            self[team].fieldPlayers.append(previous)
        }
        self[team].goalie = player
    }

    /// Moves a team's goalie to the field.
    mutating func moveGoalieToField(playerID: UUID) {
        guard let team = teamIndex(of: playerID), let goalie = self[team].goalie, goalie.id == playerID else { return }
        self[team].goalie = nil
        self[team].fieldPlayers.append(goalie)
    }

    var sizeSpread: Int {
        let sizes = map(\.size)
        return (sizes.max() ?? 0) - (sizes.min() ?? 0)
    }
}
