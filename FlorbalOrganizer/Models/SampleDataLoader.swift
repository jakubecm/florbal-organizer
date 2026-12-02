import Foundation
import SwiftData

/// Persists demo data from `SampleDataFactory` ("Načíst ukázková data" in Settings).
@MainActor
enum SampleDataLoader {
    struct Result: Equatable {
        let players: Int
        let matches: Int
    }

    /// True when the store already contains players or matches (Settings then asks before adding).
    static func storeHasData(_ context: ModelContext) -> Bool {
        let players = (try? context.fetchCount(FetchDescriptor<Player>())) ?? 0
        let matches = (try? context.fetchCount(FetchDescriptor<Match>())) ?? 0
        return players + matches > 0
    }

    /// Inserts 14 fictional players and confirmed matches. Existing data is kept.
    @discardableResult
    static func load(
        into context: ModelContext,
        referenceDate: Date = .now,
        teamNames: [String] = TeamSettings.names(),
        teamColors: [String] = TeamSettings.colors(),
        using rng: inout some RandomNumberGenerator
    ) -> Result {
        let data = SampleDataFactory.make(referenceDate: referenceDate, using: &rng)

        for snapshot in data.players {
            context.insert(Player(
                id: snapshot.id,
                name: snapshot.name,
                role: snapshot.role,
                skills: snapshot.skills,
                avatarLook: data.looks[snapshot.id] ?? .random
            ))
        }

        for sample in data.matches {
            let match = Match(teams: sample.teams, names: teamNames, colorHexes: teamColors, createdAt: sample.date)
            context.insert(match)
            for record in sample.goals {
                let goal = Goal(
                    teamIndex: record.teamIndex,
                    scorerID: record.scorerID,
                    assistID: record.assistID,
                    minute: record.minute,
                    createdAt: sample.date.addingTimeInterval(Double(record.minute) * 60)
                )
                context.insert(goal)
                match.goals.append(goal)
            }
            match.accumulatedSeconds = sample.durationSeconds
            match.status = .confirmed
            match.confirmedAt = sample.date.addingTimeInterval(sample.durationSeconds + 300)
        }

        try? context.save()
        return Result(players: data.players.count, matches: data.matches.count)
    }
}
