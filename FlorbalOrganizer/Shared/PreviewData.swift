import SwiftData
import SwiftUI

/// In-memory container with a few players for SwiftUI previews.
@MainActor
enum PreviewData {
    static let container: ModelContainer = {
        let container = AppSchema.makeContainer(inMemory: true)
        let samples: [(String, PlayerRole, [Skill: Int])] = [
            ("Jan Novák", .field, [.shooting: 4, .passing: 3, .technique: 4, .speed: 5]),
            ("Petr Svoboda", .goalie, [.shooting: 1, .passing: 2, .technique: 2, .speed: 2]),
            ("Tomáš Dvořák", .both, [.shooting: 3, .passing: 3, .technique: 3, .speed: 3]),
        ]
        for (name, role, skills) in samples {
            container.mainContext.insert(Player(name: name, role: role, skills: SkillRatings(skills)))
        }
        return container
    }()
}
