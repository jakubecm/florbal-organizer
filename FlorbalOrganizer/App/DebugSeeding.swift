#if DEBUG
import Foundation
import SwiftData

/// DEBUG-only helper: launching with `-seedDebugRoster` fills an empty store with an account
/// 12 fictional players and 3 confirmed matches, so screens can be checked in the simulator.
/// (`xcrun simctl launch <device> cz.florbalorganizer.FlorbalOrganizer -seedDebugRoster`)
/// Superseded by the sample data loader in Settings (step 11).
@MainActor
enum DebugSeeding {
    static func seedIfRequested(_ context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-seedDebugRoster") else { return }
        let existing = (try? context.fetchCount(FetchDescriptor<Player>())) ?? 0
        guard existing == 0 else { return }

        let roster: [(String, PlayerRole, [Int])] = [
            ("Adam Rychlý", .field, [4, 3, 4, 5]),
            ("Bára Přesná", .field, [5, 4, 3, 3]),
            ("Cyril Brankář", .goalie, [1, 2, 2, 2]),
            ("David Tvrdý", .field, [3, 2, 2, 4]),
            ("Eva Kličková", .field, [3, 4, 5, 3]),
            ("Filip Univerzál", .both, [3, 3, 3, 3]),
            ("Gustav Chytač", .goalie, [1, 1, 2, 1]),
            ("Hana Střelkyně", .field, [5, 2, 3, 4]),
            ("Igor Pomalý", .field, [2, 3, 2, 1]),
            ("Jana Nahrávačka", .field, [2, 5, 4, 3]),
            ("Karel Nováček", .field, [1, 1, 1, 2]),
            ("Lucie Sprinterka", .field, [3, 2, 3, 5]),
        ]
        var players: [Player] = []
        for (name, role, values) in roster {
            let skills = SkillRatings(Dictionary(uniqueKeysWithValues: zip(Skill.allCases, values).map { ($0, $1) }))
            let player = Player(name: name, role: role, skills: skills)
            context.insert(player)
            players.append(player)
        }

        // Three confirmed matches (balanced split with a fixed seed) so stats screens have data.
        var rng = SplitMix64(seed: 2026)
        let balancer = TeamBalancer(restarts: 40)
        for day in 0..<3 {
            let teams = balancer.balance(players.map(\.snapshot), teamCount: 2, using: &rng)
            let match = Match(teams: teams, names: TeamSettings.defaultNames, colorHexes: TeamSettings.defaultColors,
                              createdAt: Date.now.addingTimeInterval(Double(day - 3) * 86_400))
            context.insert(match)
            for minute in stride(from: 2, through: 20, by: 3) {
                let team = Int.random(in: 0...1, using: &rng)
                let field = teams[team].fieldPlayers.shuffled(using: &rng)
                let goal = Goal(teamIndex: team, scorerID: field.first?.id,
                                assistID: Bool.random(using: &rng) ? field.dropFirst().first?.id : nil,
                                minute: minute, createdAt: match.createdAt.addingTimeInterval(Double(minute) * 60))
                context.insert(goal)
                match.goals.append(goal)
            }
            match.accumulatedSeconds = 20 * 60
            match.status = .confirmed
            match.confirmedAt = match.createdAt.addingTimeInterval(1_500)
        }
        if AccountStore.current(in: context) == nil {
            context.insert(UserAccount(name: "Organizátor"))
        }
        try? context.save()
    }
}
#endif
