import Foundation
import Testing
@testable import FlorbalOrganizer

private func player(
    _ name: String,
    _ role: PlayerRole = .field,
    shooting: Int = 3, passing: Int = 3, technique: Int = 3, speed: Int = 3
) -> PlayerSnapshot {
    PlayerSnapshot(
        name: name,
        role: role,
        skills: SkillRatings([.shooting: shooting, .passing: passing, .technique: technique, .speed: speed])
    )
}

/// Player whose four skills are all `value`.
private func uniform(_ name: String, _ value: Int, _ role: PlayerRole = .field) -> PlayerSnapshot {
    player(name, role, shooting: value, passing: value, technique: value, speed: value)
}

private func randomRoster(count: Int, goalies: Int = 0, both: Int = 0, seed: UInt64) -> [PlayerSnapshot] {
    var rng = SplitMix64(seed: seed)
    return (0..<count).map { index in
        let role: PlayerRole = index < goalies ? .goalie : (index < goalies + both ? .both : .field)
        return player(
            "P\(index)", role,
            shooting: Int.random(in: 0...5, using: &rng),
            passing: Int.random(in: 0...5, using: &rng),
            technique: Int.random(in: 0...5, using: &rng),
            speed: Int.random(in: 0...5, using: &rng)
        )
    }
}

/// Checks that every player is placed exactly once and sizes differ by at most one.
private func expectValidSplit(_ teams: [BalancedTeam], of players: [PlayerSnapshot], teamCount: Int,
                              sourceLocation: SourceLocation = #_sourceLocation) {
    #expect(teams.count == teamCount, sourceLocation: sourceLocation)
    let placed = teams.flatMap(\.members).map(\.id)
    #expect(placed.count == players.count, sourceLocation: sourceLocation)
    #expect(Set(placed) == Set(players.map(\.id)), sourceLocation: sourceLocation)
    let sizes = teams.map(\.size)
    #expect((sizes.max() ?? 0) - (sizes.min() ?? 0) <= 1, sourceLocation: sourceLocation)
    #expect(teams.allSatisfy { $0.goalie == nil || $0.goalie!.role.canPlayGoal }, sourceLocation: sourceLocation)
}

struct TeamBalancerGoalieTests {
    let balancer = TeamBalancer(restarts: 60)

    @Test func noGoaliesMeansNoTeamHasGoalie() {
        var rng = SplitMix64(seed: 1)
        let players = randomRoster(count: 8, seed: 1)
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        expectValidSplit(teams, of: players, teamCount: 2)
        #expect(teams.allSatisfy { $0.goalie == nil })
    }

    @Test func singleGoalieGoesToLargerTeamAndFieldCountsStayEven() {
        var rng = SplitMix64(seed: 2)
        let players = [uniform("G", 2, .goalie)] + randomRoster(count: 8, seed: 2) // 9 players
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        expectValidSplit(teams, of: players, teamCount: 2)
        #expect(teams.compactMap(\.goalie).map(\.name) == ["G"])
        #expect(teams.map(\.fieldPlayers.count).sorted() == [4, 4])
    }

    @Test func twoGoaliesAreSplitOnePerTeam() {
        var rng = SplitMix64(seed: 3)
        let players = [uniform("G1", 1, .goalie), uniform("G2", 1, .goalie)] + randomRoster(count: 8, seed: 3)
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        expectValidSplit(teams, of: players, teamCount: 2)
        #expect(Set(teams.compactMap(\.goalie?.name)) == ["G1", "G2"])
    }

    @Test func thirdGoaliePlaysInTheField() {
        var rng = SplitMix64(seed: 4)
        let goalies = [uniform("G1", 1, .goalie), uniform("G2", 1, .goalie), uniform("G3", 1, .goalie)]
        let players = goalies + randomRoster(count: 7, seed: 4)
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        expectValidSplit(teams, of: players, teamCount: 2)
        #expect(teams.allSatisfy { $0.goalie?.role == .goalie })
        let fieldGoalies = teams.flatMap(\.fieldPlayers).filter { $0.role == .goalie }
        #expect(fieldGoalies.count == 1)
    }

    @Test func dedicatedGoaliesArePreferredOverBothRole() {
        var rng = SplitMix64(seed: 5)
        let players = [uniform("G", 1, .goalie), uniform("B1", 3, .both), uniform("B2", 3, .both)]
            + randomRoster(count: 7, seed: 5)
        for _ in 0..<5 {
            let teams = balancer.balance(players, teamCount: 2, using: &rng)
            expectValidSplit(teams, of: players, teamCount: 2)
            let names = teams.compactMap(\.goalie?.name)
            #expect(names.count == 2)
            #expect(names.contains("G"))
        }
    }

    @Test func bothRoleFillsMissingGoalie() {
        var rng = SplitMix64(seed: 6)
        let players = [uniform("B", 3, .both)] + randomRoster(count: 7, seed: 6)
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        expectValidSplit(teams, of: players, teamCount: 2)
        #expect(teams.compactMap(\.goalie?.name) == ["B"])
    }

    @Test func goalieDoesNotCountTowardsStrength() {
        let team = BalancedTeam(goalie: uniform("G", 5, .goalie), fieldPlayers: [uniform("A", 2)])
        #expect(team.strength.total == 8)
        #expect(team.size == 2)
    }
}

struct TeamBalancerBalanceTests {
    let balancer = TeamBalancer(restarts: 80)

    @Test func clearCaseIsSolvedOptimally() {
        var rng = SplitMix64(seed: 10)
        let players = [uniform("A", 5), uniform("B", 5), uniform("C", 1), uniform("D", 1)]
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        #expect(teams.map(\.strength.total) == [24, 24])
        #expect(balancer.cost(of: teams) == 0)
    }

    @Test func individualSkillsAreBalancedNotJustTotals() {
        var rng = SplitMix64(seed: 11)
        // All totals equal (8); only the skill split differs.
        let players = [
            player("S1", shooting: 5, passing: 1, technique: 1, speed: 1),
            player("S2", shooting: 5, passing: 1, technique: 1, speed: 1),
            player("P1", shooting: 1, passing: 5, technique: 1, speed: 1),
            player("P2", shooting: 1, passing: 5, technique: 1, speed: 1),
        ]
        let teams = balancer.balance(players, teamCount: 2, using: &rng)
        for team in teams {
            #expect(Set(team.fieldPlayers.map { $0.name.prefix(1) }) == ["S", "P"])
        }
        #expect(balancer.cost(of: teams) == 0)
    }

    @Test(arguments: [(2, 10), (2, 11), (3, 12), (3, 13), (4, 12), (4, 14), (5, 17), (6, 20)])
    func splitIntoNTeamsKeepsSizesWithinOne(teamCount: Int, playerCount: Int) {
        var rng = SplitMix64(seed: UInt64(teamCount * 100 + playerCount))
        let players = randomRoster(count: playerCount, goalies: 2, both: 1, seed: UInt64(playerCount))
        let teams = balancer.balance(players, teamCount: teamCount, using: &rng)
        expectValidSplit(teams, of: players, teamCount: teamCount)
        // Local search should get totals close on random rosters.
        let totals = teams.map(\.strength.total)
        #expect(totals.max()! - totals.min()! <= 6)
    }

    @Test func resultIsDeterministicForSameSeed() {
        let players = randomRoster(count: 12, goalies: 2, seed: 42)
        var first = SplitMix64(seed: 7)
        var second = SplitMix64(seed: 7)
        let a = balancer.balance(players, teamCount: 2, using: &first)
        let b = balancer.balance(players, teamCount: 2, using: &second)
        #expect(a.canonicalKey == b.canonicalKey)
    }

    @Test func balancedResultIsNoWorseThanAnyCandidate() {
        var rng = SplitMix64(seed: 12)
        let players = randomRoster(count: 10, goalies: 2, seed: 12)
        let pool = balancer.candidates(players, teamCount: 2, using: &rng)
        #expect(!pool.isEmpty)
        #expect(pool.map(\.cost) == pool.map(\.cost).sorted())
        #expect(Set(pool.map(\.key)).count == pool.count)
    }
}

struct TeamBalancerShuffleTests {
    let balancer = TeamBalancer(restarts: 80)

    @Test func shuffleReturnsDifferentEquallyBalancedSplit() {
        var rng = SplitMix64(seed: 20)
        // Six identical players: many perfectly balanced splits exist.
        let players = (1...6).map { uniform("P\($0)", 3) }
        let current = balancer.balance(players, teamCount: 2, using: &rng)
        let shuffled = balancer.shuffle(players, teamCount: 2, current: current, using: &rng)
        expectValidSplit(shuffled, of: players, teamCount: 2)
        #expect(shuffled.canonicalKey != current.canonicalKey)
        #expect(balancer.cost(of: shuffled) == 0)
    }

    @Test func shuffleFallsBackToNextBestWhenNoEqualSplitExists() {
        var rng = SplitMix64(seed: 21)
        let players = [uniform("A", 5), uniform("B", 4), uniform("C", 1), uniform("D", 0)]
        let current = balancer.balance(players, teamCount: 2, using: &rng)
        let shuffled = balancer.shuffle(players, teamCount: 2, current: current, using: &rng)
        expectValidSplit(shuffled, of: players, teamCount: 2)
        #expect(shuffled.canonicalKey != current.canonicalKey)
        #expect(balancer.cost(of: shuffled) >= balancer.cost(of: current))
    }

    @Test func shuffleWithOnlyOnePossibleSplitReturnsCurrent() {
        var rng = SplitMix64(seed: 22)
        let players = [uniform("A", 5), uniform("B", 1)]
        let current = balancer.balance(players, teamCount: 2, using: &rng)
        let shuffled = balancer.shuffle(players, teamCount: 2, current: current, using: &rng)
        #expect(shuffled.canonicalKey == current.canonicalKey)
    }
}

struct TeamBalancerEdgeCaseTests {
    let balancer = TeamBalancer(restarts: 20)

    @Test func emptyRosterGivesEmptyTeams() {
        var rng = SplitMix64(seed: 30)
        let teams = balancer.balance([], teamCount: 3, using: &rng)
        #expect(teams.count == 3)
        #expect(teams.allSatisfy { $0.members.isEmpty })
    }

    @Test func fewerPlayersThanTeams() {
        var rng = SplitMix64(seed: 31)
        let players = [uniform("A", 3), uniform("G", 2, .goalie)]
        let teams = balancer.balance(players, teamCount: 4, using: &rng)
        expectValidSplit(teams, of: players, teamCount: 4)
        #expect(teams.filter { !$0.members.isEmpty }.count == 2)
    }

    @Test func zeroTeamsReturnsNothing() {
        var rng = SplitMix64(seed: 32)
        #expect(balancer.balance([uniform("A", 3)], teamCount: 0, using: &rng).isEmpty)
    }

    @Test func duplicatePlayersAreIgnored() {
        var rng = SplitMix64(seed: 33)
        let a = uniform("A", 3)
        let teams = balancer.balance([a, a, uniform("B", 3)], teamCount: 2, using: &rng)
        #expect(teams.flatMap(\.members).count == 2)
    }

    @Test(arguments: [(10, 2, [5, 5]), (11, 2, [6, 5]), (13, 4, [4, 3, 3, 3]), (2, 3, [1, 1, 0])])
    func teamSizes(players: Int, teams: Int, expected: [Int]) {
        #expect(TeamBalancer.teamSizes(playerCount: players, teamCount: teams) == expected)
    }

    @Test func balancingTwentyFourPlayersIsFast() {
        var rng = SplitMix64(seed: 34)
        let players = randomRoster(count: 24, goalies: 3, both: 2, seed: 34)
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            _ = TeamBalancer().balance(players, teamCount: 2, using: &rng)
        }
        #expect(elapsed < .seconds(3))
    }
}
