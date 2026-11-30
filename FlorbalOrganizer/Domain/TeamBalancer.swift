import Foundation

/// Splits players into N balanced teams.
///
/// Rules (see PLAN.md, step 5):
/// 1. Goalies: dedicated goalies first, then "both" players fill the remaining slots; at most one per team.
///    Goalies do not count towards strength but do count towards team size. Players not chosen
///    as goalies (extra goalies included) are balanced as field players by their field skills.
/// 2. Team sizes differ by at most one (goalies included). Larger teams are the ones with a goalie,
///    so field-player counts stay as even as possible.
/// 3. Cost = `totalWeight * (max − min of team totals) + Σ_skill skillWeight * (max − min of skill sums)`.
/// 4. Search: randomized greedy + best-improvement pairwise swaps, repeated `restarts` times.
///    Distinct local optima form the pool used by "Zamíchat".
struct TeamBalancer: Sendable {
    var restarts = 300
    var totalWeight = 3
    var skillWeight = 1
    /// Solutions whose cost is within `tolerance` of the best count as "equally balanced" for shuffling.
    var tolerance = 1

    struct Candidate: Sendable {
        let teams: [BalancedTeam]
        let cost: Int
        var key: String { teams.canonicalKey }
    }

    // MARK: - Public API

    /// Best split found.
    func balance(
        _ players: [PlayerSnapshot],
        teamCount: Int,
        using rng: inout some RandomNumberGenerator
    ) -> [BalancedTeam] {
        candidates(players, teamCount: teamCount, using: &rng).first?.teams
            ?? Array(repeating: BalancedTeam(), count: max(teamCount, 0))
    }

    /// Another split that is as balanced as possible but differs from `current` ("Zamíchat").
    /// 1. A random distinct local optimum within `tolerance` of the best cost.
    /// 2. Otherwise the cheapest distinct split among local optima and single-swap neighbours of `current`.
    /// Returns `current` when no other split exists.
    func shuffle(
        _ players: [PlayerSnapshot],
        teamCount: Int,
        current: [BalancedTeam],
        using rng: inout some RandomNumberGenerator
    ) -> [BalancedTeam] {
        let pool = candidates(players, teamCount: teamCount, using: &rng)
        guard let best = pool.first else { return current }
        let currentKey = current.canonicalKey
        let others = pool.filter { $0.key != currentKey }

        let nearOptimal = others.filter { $0.cost <= best.cost + tolerance }
        if let pick = nearOptimal.randomElement(using: &rng) {
            return pick.teams
        }

        // Unique optimum: fall back to the next best split. Local search only finds optima,
        // so also consider neighbours of the current split.
        let fallback = others + swapNeighbours(of: current).filter { $0.key != currentKey }
        guard let lowest = fallback.map(\.cost).min() else { return current }
        return fallback.filter { $0.cost == lowest }.randomElement(using: &rng)?.teams ?? current
    }

    /// Splits reachable from `teams` by swapping two field players of different teams.
    private func swapNeighbours(of teams: [BalancedTeam]) -> [Candidate] {
        var result: [String: Candidate] = [:]
        for i in teams.indices {
            for j in teams.indices where j > i {
                for a in teams[i].fieldPlayers.indices {
                    for b in teams[j].fieldPlayers.indices {
                        var neighbour = teams
                        let playerA = neighbour[i].fieldPlayers[a]
                        neighbour[i].fieldPlayers[a] = neighbour[j].fieldPlayers[b]
                        neighbour[j].fieldPlayers[b] = playerA
                        let candidate = Candidate(teams: neighbour, cost: cost(of: neighbour))
                        result[candidate.key] = candidate
                    }
                }
            }
        }
        return Array(result.values)
    }

    /// All distinct local optima, sorted by cost (best first).
    func candidates(
        _ players: [PlayerSnapshot],
        teamCount: Int,
        using rng: inout some RandomNumberGenerator
    ) -> [Candidate] {
        guard teamCount > 0 else { return [] }
        let players = uniqued(players)
        guard !players.isEmpty else {
            return [Candidate(teams: Array(repeating: BalancedTeam(), count: teamCount), cost: 0)]
        }

        var byKey: [String: Candidate] = [:]
        for _ in 0..<max(restarts, 1) {
            let candidate = runOnce(players, teamCount: teamCount, rng: &rng)
            if byKey[candidate.key] == nil {
                byKey[candidate.key] = candidate
            }
        }
        // Stable order: cost, then key, so results are deterministic for a seeded RNG.
        return byKey.values.sorted { ($0.cost, $0.key) < ($1.cost, $1.key) }
    }

    /// Cost of an arbitrary split (also used by the UI after manual moves).
    func cost(of teams: [BalancedTeam]) -> Int {
        guard teams.count > 1 else { return 0 }
        let strengths = teams.map(\.strength)
        var cost = totalWeight * spread(strengths.map(\.total))
        for skill in Skill.allCases {
            cost += skillWeight * spread(strengths.map { $0[skill] })
        }
        return cost
    }

    /// Target team sizes: differ by at most one, larger teams first.
    static func teamSizes(playerCount: Int, teamCount: Int) -> [Int] {
        guard teamCount > 0 else { return [] }
        let base = playerCount / teamCount
        let extra = playerCount % teamCount
        return (0..<teamCount).map { base + ($0 < extra ? 1 : 0) }
    }

    // MARK: - Search

    private func runOnce(_ players: [PlayerSnapshot], teamCount: Int, rng: inout some RandomNumberGenerator) -> Candidate {
        // 1. Goalies (random among equals, dedicated goalies preferred).
        let dedicated = players.filter { $0.role == .goalie }.shuffled(using: &rng)
        let flexible = players.filter { $0.role == .both }.shuffled(using: &rng)
        let goalies = Array((dedicated + flexible).prefix(teamCount))
        let goalieIDs = Set(goalies.map(\.id))
        let field = players.filter { !goalieIDs.contains($0.id) }

        // 2. Capacities. Goalies go to the first (larger) teams.
        let sizes = Self.teamSizes(playerCount: players.count, teamCount: teamCount)
        let capacities = sizes.indices.map { sizes[$0] - ($0 < goalies.count ? 1 : 0) }

        // 3. Greedy + local search over field players.
        var state = SearchState(players: field, teamCount: teamCount, totalWeight: totalWeight, skillWeight: skillWeight)
        state.greedyFill(capacities: capacities, rng: &rng)
        state.improveBySwaps()

        let teams = (0..<teamCount).map { index in
            BalancedTeam(
                goalie: index < goalies.count ? goalies[index] : nil,
                fieldPlayers: state.members(of: index).sorted { $0.skills.total > $1.skills.total }
            )
        }
        return Candidate(teams: teams, cost: state.cost())
    }

    private func uniqued(_ players: [PlayerSnapshot]) -> [PlayerSnapshot] {
        var seen = Set<UUID>()
        return players.filter { seen.insert($0.id).inserted }
    }

    private func spread(_ values: [Int]) -> Int {
        guard let min = values.min(), let max = values.max() else { return 0 }
        return max - min
    }
}

/// Mutable working state with per-team sums for fast cost evaluation.
private struct SearchState {
    let players: [PlayerSnapshot]
    /// `vectors[p][0]` = total, `vectors[p][1...]` = skills in `Skill.allCases` order.
    let vectors: [[Int]]
    let weights: [Int]
    let teamCount: Int
    var assignment: [Int]
    /// `sums[team][dimension]`
    var sums: [[Int]]

    init(players: [PlayerSnapshot], teamCount: Int, totalWeight: Int, skillWeight: Int) {
        self.players = players
        self.teamCount = teamCount
        self.vectors = players.map { player in
            [player.skills.total] + Skill.allCases.map { player.skills[$0] }
        }
        self.weights = [totalWeight] + Array(repeating: skillWeight, count: Skill.allCases.count)
        self.assignment = Array(repeating: -1, count: players.count)
        self.sums = Array(repeating: Array(repeating: 0, count: Skill.allCases.count + 1), count: teamCount)
    }

    func members(of team: Int) -> [PlayerSnapshot] {
        players.indices.filter { assignment[$0] == team }.map { players[$0] }
    }

    /// Strongest players first (with ±0.5 noise for variety), each into the currently weakest team with room.
    mutating func greedyFill(capacities: [Int], rng: inout some RandomNumberGenerator) {
        var remaining = capacities
        let order = players.indices
            .map { ($0, Double(vectors[$0][0]) + Double.random(in: -0.5...0.5, using: &rng)) }
            .sorted { $0.1 > $1.1 }
            .map(\.0)

        for player in order {
            let open = (0..<teamCount).filter { remaining[$0] > 0 }
            guard !open.isEmpty else { break } // Cannot happen: capacities sum to player count.
            let weakest = open.map { sums[$0][0] }.min()!
            let team = open.filter { sums[$0][0] == weakest }.randomElement(using: &rng)!
            place(player, in: team)
            remaining[team] -= 1
        }
    }

    /// Best-improvement pairwise swaps between teams until no swap lowers the cost.
    /// Swaps keep team sizes, so the size constraint stays satisfied.
    mutating func improveBySwaps() {
        guard teamCount > 1, players.count > 1 else { return }
        var current = cost()
        while true {
            var bestDelta = 0
            var bestPair: (Int, Int)?
            for a in players.indices {
                for b in (a + 1)..<players.count where assignment[a] != assignment[b] {
                    swap(a, b)
                    let candidate = cost()
                    swap(a, b)
                    if candidate - current < bestDelta {
                        bestDelta = candidate - current
                        bestPair = (a, b)
                    }
                }
            }
            guard let (a, b) = bestPair else { return }
            swap(a, b)
            current += bestDelta
        }
    }

    func cost() -> Int {
        guard teamCount > 1 else { return 0 }
        var cost = 0
        for dimension in weights.indices {
            var low = Int.max
            var high = Int.min
            for team in 0..<teamCount {
                low = min(low, sums[team][dimension])
                high = max(high, sums[team][dimension])
            }
            cost += weights[dimension] * (high - low)
        }
        return cost
    }

    private mutating func place(_ player: Int, in team: Int) {
        assignment[player] = team
        for dimension in vectors[player].indices {
            sums[team][dimension] += vectors[player][dimension]
        }
    }

    private mutating func swap(_ a: Int, _ b: Int) {
        let teamA = assignment[a]
        let teamB = assignment[b]
        for dimension in vectors[a].indices {
            let diff = vectors[b][dimension] - vectors[a][dimension]
            sums[teamA][dimension] += diff
            sums[teamB][dimension] -= diff
        }
        assignment[a] = teamB
        assignment[b] = teamA
    }
}
