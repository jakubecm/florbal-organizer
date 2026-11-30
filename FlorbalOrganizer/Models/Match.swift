import Foundation
import SwiftData

enum MatchStatus: String, Codable, Sendable {
    /// Being played (or paused); survives app restarts.
    case live
    /// Ended, waiting for "Uložit do statistik".
    case finished
    /// Saved to statistics. Only confirmed matches count.
    case confirmed
}

/// Who played in which team. Player references are UUIDs, not relationships (see CLAUDE.md).
struct MatchParticipant: Codable, Hashable, Sendable {
    var playerID: UUID
    var teamIndex: Int
    var isGoalie: Bool
}

@Model
final class Match {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var statusRaw: String
    var teamNames: [String]
    var teamColorHexes: [String]
    var participants: [MatchParticipant]
    /// Elapsed playing time before the current running period.
    var accumulatedSeconds: Double
    /// Start of the current running period; `nil` while paused.
    var runningSince: Date?
    @Relationship(deleteRule: .cascade, inverse: \Goal.match) var goals: [Goal]
    var confirmedAt: Date?

    // Tournament link (step 12/13).
    var tournamentID: UUID?
    var bracketMatchID: UUID?
    var tournamentTeamIDs: [UUID]?
    /// Team chosen to advance after a tournament draw (e.g. after penalty shots).
    var winnerOverrideIndex: Int?

    init(
        id: UUID = UUID(),
        createdAt: Date = .now,
        teamNames: [String],
        teamColorHexes: [String],
        participants: [MatchParticipant]
    ) {
        self.id = id
        self.createdAt = createdAt
        self.statusRaw = MatchStatus.live.rawValue
        self.teamNames = teamNames
        self.teamColorHexes = teamColorHexes
        self.participants = participants
        self.accumulatedSeconds = 0
        self.runningSince = nil
        self.goals = []
    }

    var status: MatchStatus {
        get { MatchStatus(rawValue: statusRaw) ?? .live }
        set { statusRaw = newValue.rawValue }
    }

    func playerIDs(inTeam index: Int) -> [UUID] {
        participants.filter { $0.teamIndex == index }.map(\.playerID)
    }

    func score(ofTeam index: Int) -> Int {
        goals.filter { $0.teamIndex == index }.count
    }
}

@Model
final class Goal {
    @Attribute(.unique) var id: UUID
    var teamIndex: Int
    var scorerID: UUID?
    var assistID: UUID?
    var minute: Int
    var createdAt: Date
    var match: Match?

    init(id: UUID = UUID(), teamIndex: Int, scorerID: UUID? = nil, assistID: UUID? = nil, minute: Int, createdAt: Date = .now) {
        self.id = id
        self.teamIndex = teamIndex
        self.scorerID = scorerID
        self.assistID = assistID
        self.minute = minute
        self.createdAt = createdAt
    }
}
