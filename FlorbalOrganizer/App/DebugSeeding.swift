#if DEBUG
import Foundation
import SwiftData

/// DEBUG-only helper: launching with `-seedDebugRoster` fills an empty store with an account
/// and 12 fictional players, so screens can be checked in the simulator.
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
        for (name, role, values) in roster {
            let skills = SkillRatings(Dictionary(uniqueKeysWithValues: zip(Skill.allCases, values).map { ($0, $1) }))
            context.insert(Player(name: name, role: role, skills: skills))
        }
        if AccountStore.current(in: context) == nil {
            context.insert(UserAccount(name: "Organizátor"))
        }
        try? context.save()
    }
}
#endif
