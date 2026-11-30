import Foundation

/// How often a partner was involved in a player's goals (as assister or as scorer).
struct AssistPartner: Hashable, Sendable {
    let partnerID: UUID
    let count: Int
}

/// Results of games where the player and the partner were on the same team.
struct TeammateRecord: Hashable, Sendable {
    let partnerID: UUID
    let games: Int
    let wins: Int
    let draws: Int

    var losses: Int { games - wins - draws }
    var winRate: Double { games == 0 ? 0 : Double(wins) / Double(games) }
}

/// Player chemistry derived from confirmed match events (pass confirmed records only).
enum ChemistryCalculator {
    static let defaultMinimumGames = 3

    /// Who assists the player's goals most often.
    static func topAssisters(to playerID: UUID, in records: [MatchRecord], limit: Int = 3) -> [AssistPartner] {
        var counts: [UUID: Int] = [:]
        for goal in records.flatMap(\.goals) where goal.scorerID == playerID {
            if let assist = goal.assistID, assist != playerID { counts[assist, default: 0] += 1 }
        }
        return ranked(counts, limit: limit)
    }

    /// Whose goals the player assists most often.
    static func topScorersAssisted(by playerID: UUID, in records: [MatchRecord], limit: Int = 3) -> [AssistPartner] {
        var counts: [UUID: Int] = [:]
        for goal in records.flatMap(\.goals) where goal.assistID == playerID {
            if let scorer = goal.scorerID, scorer != playerID { counts[scorer, default: 0] += 1 }
        }
        return ranked(counts, limit: limit)
    }

    /// Teammates with the highest win rate together, only pairs with at least `minimumGames` shared games.
    /// Ties: win rate ↓, games together ↓, wins ↓.
    static func bestTeammates(
        of playerID: UUID,
        in records: [MatchRecord],
        minimumGames: Int = defaultMinimumGames,
        limit: Int = 3
    ) -> [TeammateRecord] {
        teammateRecords(of: playerID, in: records)
            .filter { $0.games >= minimumGames }
            .sorted { a, b in
                if a.winRate != b.winRate { return a.winRate > b.winRate }
                if a.games != b.games { return a.games > b.games }
                if a.wins != b.wins { return a.wins > b.wins }
                return a.partnerID.uuidString < b.partnerID.uuidString
            }
            .prefix(limit)
            .map { $0 }
    }

    /// All teammates with their shared results (no minimum).
    static func teammateRecords(of playerID: UUID, in records: [MatchRecord]) -> [TeammateRecord] {
        var games: [UUID: Int] = [:], wins: [UUID: Int] = [:], draws: [UUID: Int] = [:]
        for record in records {
            guard let team = record.teamIndex(of: playerID) else { continue }
            let outcome = record.outcome
            let teammates = record.participants.filter { $0.teamIndex == team && $0.playerID != playerID }
            for mate in teammates {
                games[mate.playerID, default: 0] += 1
                switch outcome {
                case .win(let winner) where winner == team: wins[mate.playerID, default: 0] += 1
                case .draw: draws[mate.playerID, default: 0] += 1
                case .win: break
                }
            }
        }
        return games.map { id, count in
            TeammateRecord(partnerID: id, games: count, wins: wins[id] ?? 0, draws: draws[id] ?? 0)
        }
    }

    private static func ranked(_ counts: [UUID: Int], limit: Int) -> [AssistPartner] {
        counts
            .map { AssistPartner(partnerID: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.partnerID.uuidString < $1.partnerID.uuidString }
            .prefix(limit)
            .map { $0 }
    }
}
