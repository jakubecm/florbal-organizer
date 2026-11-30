import Foundation
import SwiftData

enum TournamentStatus: String, Codable, Sendable {
    case active
    case finished
}

@Model
final class Tournament {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date
    var statusRaw: String
    var teams: [TournamentTeam]
    /// JSON-encoded `BracketState` (kept as Data to avoid deep nested Codable attributes).
    var bracketData: Data
    var winnerTeamID: UUID?
    var finishedAt: Date?

    init(id: UUID = UUID(), name: String, createdAt: Date = .now, teams: [TournamentTeam], bracket: BracketState) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.statusRaw = TournamentStatus.active.rawValue
        self.teams = teams
        self.bracketData = (try? JSONEncoder().encode(bracket)) ?? Data()
    }

    var status: TournamentStatus {
        get { TournamentStatus(rawValue: statusRaw) ?? .active }
        set { statusRaw = newValue.rawValue }
    }

    var bracket: BracketState {
        get {
            (try? JSONDecoder().decode(BracketState.self, from: bracketData))
                ?? BracketState(rounds: [], thirdPlace: nil, teamCount: teams.count)
        }
        set { bracketData = (try? JSONEncoder().encode(newValue)) ?? bracketData }
    }

    func team(id: UUID?) -> TournamentTeam? {
        guard let id else { return nil }
        return teams.first { $0.id == id }
    }
}
