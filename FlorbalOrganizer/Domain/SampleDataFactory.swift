import Foundation

/// Generates fictional demo data (players and played matches) as plain values.
/// Deterministic for a given RNG, so it is testable; persistence is done by `SampleDataLoader`.
enum SampleDataFactory {
    struct SampleMatch: Sendable {
        let date: Date
        let teams: [BalancedTeam]
        let goals: [GoalRecord]
        let durationSeconds: Double
    }

    struct SampleData: Sendable {
        let players: [PlayerSnapshot]
        /// Avatar look per player (the fictional names are clearly male or female).
        let looks: [UUID: AvatarLook]
        let matches: [SampleMatch]
    }

    /// 14 fictional players: 2 goalies, 1 "both", 11 field players. Skills: shooting, passing, technique, speed.
    static let roster: [(name: String, role: PlayerRole, look: AvatarLook, skills: [Int])] = [
        ("Adam Rychlý", .field, .masculine, [4, 3, 4, 5]),
        ("Bára Přesná", .field, .feminine, [5, 4, 3, 3]),
        ("Cyril Lapač", .goalie, .masculine, [1, 2, 2, 2]),
        ("David Tvrdý", .field, .masculine, [3, 2, 2, 4]),
        ("Eva Kličková", .field, .feminine, [3, 4, 5, 3]),
        ("Filip Univerzál", .both, .masculine, [3, 3, 3, 3]),
        ("Gustav Chytač", .goalie, .masculine, [1, 1, 2, 1]),
        ("Hana Střelkyně", .field, .feminine, [5, 2, 3, 4]),
        ("Igor Pomalý", .field, .masculine, [2, 3, 2, 1]),
        ("Jana Nahrávačka", .field, .feminine, [2, 5, 4, 3]),
        ("Karel Nováček", .field, .masculine, [1, 1, 1, 2]),
        ("Lucie Sprinterka", .field, .feminine, [3, 2, 3, 5]),
        ("Marek Obránce", .field, .masculine, [2, 3, 3, 3]),
        ("Nela Kanonýrka", .field, .feminine, [4, 3, 3, 3]),
    ]

    static func make(
        matchCount: Int = 6,
        referenceDate: Date = .now,
        using rng: inout some RandomNumberGenerator
    ) -> SampleData {
        let players = roster.map { entry in
            PlayerSnapshot(
                name: entry.name,
                role: entry.role,
                skills: SkillRatings(Dictionary(uniqueKeysWithValues: zip(Skill.allCases, entry.skills).map { ($0, $1) }))
            )
        }
        let balancer = TeamBalancer(restarts: 40)
        var matches: [SampleMatch] = []

        for index in 0..<matchCount {
            // Not everyone comes every week: 10–14 players.
            let attendees = Array(players.shuffled(using: &rng).prefix(Int.random(in: 10...14, using: &rng)))
            let teams = balancer.balance(attendees, teamCount: 2, using: &rng)
            // Weekly matches going back in time, newest last week.
            let weeksAgo = matchCount - index
            let date = Calendar.current.date(byAdding: .day, value: -7 * weeksAgo, to: referenceDate) ?? referenceDate
            let duration = Double(Int.random(in: 40...60, using: &rng) * 60)
            let goals = makeGoals(for: teams, durationSeconds: duration, using: &rng)
            matches.append(SampleMatch(date: date, teams: teams, goals: goals, durationSeconds: duration))
        }
        let looks = Dictionary(uniqueKeysWithValues: zip(players.map(\.id), roster.map(\.look)))
        return SampleData(players: players, looks: looks, matches: matches)
    }

    /// 3–10 goals; the stronger team scores more often, good shooters score and good passers assist more.
    static func makeGoals(for teams: [BalancedTeam], durationSeconds: Double, using rng: inout some RandomNumberGenerator) -> [GoalRecord] {
        let strengths = teams.map { Double(max($0.strength.total, 1)) }
        let totalMinutes = max(Int(durationSeconds / 60), 1)
        let count = Int.random(in: 3...10, using: &rng)

        let minutes = (0..<count).map { _ in Int.random(in: 1...totalMinutes, using: &rng) }.sorted()
        return minutes.map { minute in
            let team = weightedIndex(strengths, using: &rng)
            let field = teams[team].fieldPlayers
            guard !field.isEmpty else { return GoalRecord(teamIndex: team, scorerID: nil, assistID: nil, minute: minute) }

            // About 1 in 12 goals without a recorded scorer, like real sloppy score sheets.
            let scorer: PlayerSnapshot? = Int.random(in: 0..<12, using: &rng) == 0
                ? nil
                : field[weightedIndex(field.map { Double($0.skills[.shooting] + 1) }, using: &rng)]
            var assist: PlayerSnapshot?
            if let scorer, field.count > 1, Double.random(in: 0..<1, using: &rng) < 0.7 {
                let candidates = field.filter { $0.id != scorer.id }
                assist = candidates[weightedIndex(candidates.map { Double($0.skills[.passing] + 1) }, using: &rng)]
            }
            return GoalRecord(teamIndex: team, scorerID: scorer?.id, assistID: assist?.id, minute: minute)
        }
    }

    private static func weightedIndex(_ weights: [Double], using rng: inout some RandomNumberGenerator) -> Int {
        let total = weights.reduce(0, +)
        guard total > 0 else { return 0 }
        var pick = Double.random(in: 0..<total, using: &rng)
        for (index, weight) in weights.enumerated() {
            if pick < weight { return index }
            pick -= weight
        }
        return weights.count - 1
    }
}
