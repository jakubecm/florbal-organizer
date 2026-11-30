import Foundation
import Observation

/// State of the team split screen (match or tournament). Balancing runs off the main actor.
@MainActor
@Observable
final class TeamSetupModel {
    let players: [PlayerSnapshot]
    let teamCount: Int
    private(set) var teams: [BalancedTeam]
    private(set) var isBalancing = false
    private let balancer = TeamBalancer()

    init(players: [PlayerSnapshot], teamCount: Int) {
        self.players = players
        self.teamCount = teamCount
        self.teams = Array(repeating: BalancedTeam(), count: teamCount)
    }

    var hasResult: Bool { teams.contains { !$0.members.isEmpty } }
    var cost: Int { balancer.cost(of: teams) }

    func balance() async {
        await run { balancer, players, count, _ in
            var rng = SystemRandomNumberGenerator()
            return balancer.balance(players, teamCount: count, using: &rng)
        }
    }

    func shuffle() async {
        await run { balancer, players, count, current in
            var rng = SystemRandomNumberGenerator()
            return balancer.shuffle(players, teamCount: count, current: current, using: &rng)
        }
    }

    func move(_ playerID: UUID, to team: Int) {
        teams.move(playerID: playerID, toTeam: team)
    }

    func makeGoalie(_ playerID: UUID) {
        teams.makeGoalie(playerID: playerID)
    }

    func moveGoalieToField(_ playerID: UUID) {
        teams.moveGoalieToField(playerID: playerID)
    }

    private func run(_ work: @escaping @Sendable (TeamBalancer, [PlayerSnapshot], Int, [BalancedTeam]) -> [BalancedTeam]) async {
        guard !isBalancing else { return }
        isBalancing = true
        let balancer = balancer, players = players, count = teamCount, current = teams
        let result = await Task.detached(priority: .userInitiated) {
            work(balancer, players, count, current)
        }.value
        teams = result
        isBalancing = false
    }
}
