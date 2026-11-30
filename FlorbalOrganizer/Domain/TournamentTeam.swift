import Foundation

/// A team in a tournament: name, color and players (UUID references).
struct TournamentTeam: Codable, Hashable, Sendable, Identifiable {
    let id: UUID
    var name: String
    var colorHex: String
    var playerIDs: [UUID]
    var goalieID: UUID?

    /// Default names and colors for up to 8 teams (then repeats with a number).
    static let palette: [(name: String, hex: String)] = [
        ("Žlutí", "#F5C518"),
        ("Fialoví", "#7B3FE4"),
        ("Modří", "#1E6FD9"),
        ("Zelení", "#2FA84F"),
        ("Červení", "#E03131"),
        ("Oranžoví", "#F08C00"),
        ("Tyrkysoví", "#12B5B0"),
        ("Růžoví", "#E64980"),
    ]

    static func defaultName(at index: Int) -> String {
        let base = palette[index % palette.count].name
        return index < palette.count ? base : "\(base) \(index / palette.count + 1)"
    }

    static func defaultColor(at index: Int) -> String {
        palette[index % palette.count].hex
    }

    /// Builds tournament teams from a balanced split, keeping the goalie designation.
    static func make(from teams: [BalancedTeam], names: [String], colorHexes: [String]) -> [TournamentTeam] {
        teams.enumerated().map { index, team in
            let name = names.indices.contains(index) ? names[index].trimmingCharacters(in: .whitespaces) : ""
            return TournamentTeam(
                id: UUID(),
                name: name.isEmpty ? defaultName(at: index) : name,
                colorHex: colorHexes.indices.contains(index) ? colorHexes[index] : defaultColor(at: index),
                playerIDs: team.members.map(\.id),
                goalieID: team.goalie?.id
            )
        }
    }

    /// Largest sensible team count for a number of players (at least 2 players per team, at most 8 teams).
    static func maxTeamCount(forPlayers players: Int) -> Int {
        max(2, min(8, players / 2))
    }
}
