import Foundation

/// Canadian scoring line of one player, computed from confirmed match events.
struct PlayerStatLine: Hashable, Sendable, Identifiable {
    let playerID: UUID
    var games = 0
    var wins = 0
    var draws = 0
    var losses = 0
    var goals = 0
    var assists = 0

    var id: UUID { playerID }
    var points: Int { goals + assists }
    var pointsPerGame: Double { games == 0 ? 0 : Double(points) / Double(games) }
}

/// Columns the scoring table can be sorted by.
enum StatSortKey: String, CaseIterable, Sendable, Identifiable {
    case name, games, goals, assists, points, pointsPerGame

    var id: String { rawValue }

    /// Short column title (Czech).
    var shortTitle: String {
        switch self {
        case .name: "Hráč"
        case .games: "Z"
        case .goals: "G"
        case .assists: "A"
        case .points: "B"
        case .pointsPerGame: "B/Z"
        }
    }

    var accessibilityTitle: String {
        switch self {
        case .name: "Jméno"
        case .games: "Zápasy"
        case .goals: "Góly"
        case .assists: "Asistence"
        case .points: "Body"
        case .pointsPerGame: "Body na zápas"
        }
    }

    /// Natural first direction when the column is tapped: names A→Z, numbers high→low.
    var defaultAscending: Bool { self == .name }
}

enum StatsCalculator {
    /// Lines for every player in `playerIDs` (zero lines included) plus anyone appearing in the records.
    /// Only pass confirmed matches.
    static func lines(from records: [MatchRecord], playerIDs: [UUID] = []) -> [UUID: PlayerStatLine] {
        var lines: [UUID: PlayerStatLine] = [:]
        for id in playerIDs { lines[id] = PlayerStatLine(playerID: id) }

        for record in records {
            let outcome = record.outcome
            for participant in record.participants {
                var line = lines[participant.playerID] ?? PlayerStatLine(playerID: participant.playerID)
                line.games += 1
                switch outcome {
                case .draw: line.draws += 1
                case .win(let team) where team == participant.teamIndex: line.wins += 1
                case .win: line.losses += 1
                }
                lines[participant.playerID] = line
            }
            for goal in record.goals {
                if let scorer = goal.scorerID {
                    lines[scorer, default: PlayerStatLine(playerID: scorer)].goals += 1
                }
                if let assist = goal.assistID {
                    lines[assist, default: PlayerStatLine(playerID: assist)].assists += 1
                }
            }
        }
        return lines
    }

    /// Sorted table. Ties always fall back to points ↓, goals ↓, name ↑ (Czech collation).
    static func sorted(
        _ lines: [PlayerStatLine],
        by key: StatSortKey = .points,
        ascending: Bool? = nil,
        names: [UUID: String]
    ) -> [PlayerStatLine] {
        let ascending = ascending ?? key.defaultAscending
        func name(_ line: PlayerStatLine) -> String { names[line.playerID] ?? "" }
        func compareNames(_ a: PlayerStatLine, _ b: PlayerStatLine) -> ComparisonResult {
            name(a).compare(name(b), locale: Locale(identifier: "cs_CZ"))
        }

        return lines.sorted { a, b in
            let primary: ComparisonResult
            switch key {
            case .name: primary = compareNames(a, b)
            case .games: primary = compare(a.games, b.games)
            case .goals: primary = compare(a.goals, b.goals)
            case .assists: primary = compare(a.assists, b.assists)
            case .points: primary = compare(a.points, b.points)
            case .pointsPerGame: primary = compare(a.pointsPerGame, b.pointsPerGame)
            }
            if primary != .orderedSame {
                return ascending ? primary == .orderedAscending : primary == .orderedDescending
            }
            if a.points != b.points { return a.points > b.points }
            if a.goals != b.goals { return a.goals > b.goals }
            let byName = compareNames(a, b)
            if byName != .orderedSame { return byName == .orderedAscending }
            return a.playerID.uuidString < b.playerID.uuidString
        }
    }

    private static func compare<T: Comparable>(_ a: T, _ b: T) -> ComparisonResult {
        a < b ? .orderedAscending : (a > b ? .orderedDescending : .orderedSame)
    }
}
