import Foundation
import SwiftData

/// Glue between tournaments (bracket state) and played matches.
@MainActor
enum TournamentProgress {
    /// Creates and inserts a tournament. Seeding is random (teams are already balanced).
    @discardableResult
    static func create(
        name: String,
        teams: [TournamentTeam],
        includeThirdPlace: Bool,
        createdAt: Date = .now,
        using rng: inout some RandomNumberGenerator,
        in context: ModelContext
    ) -> Tournament {
        let seeds = teams.map(\.id).shuffled(using: &rng)
        let bracket = BracketEngine.create(seededTeamIDs: seeds, includeThirdPlace: includeThirdPlace)
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let tournament = Tournament(
            name: trimmed.isEmpty ? defaultName(for: createdAt) : trimmed,
            createdAt: createdAt,
            teams: teams,
            bracket: bracket
        )
        context.insert(tournament)
        try? context.save()
        return tournament
    }

    static func defaultName(for date: Date) -> String {
        "Turnaj \(date.formatted(.dateTime.day().month().year()))"
    }

    /// Creates the live `Match` for a ready bracket match and links it to the bracket.
    static func startMatch(_ bracketMatchID: UUID, in tournament: Tournament, at date: Date = .now, context: ModelContext) throws -> Match {
        var bracket = tournament.bracket
        guard let slot = bracket.match(id: bracketMatchID) else { throw BracketError.unknownMatch }
        guard slot.matchID == nil else { throw BracketError.alreadyStarted }
        guard slot.isReady,
              let home = tournament.team(id: slot.homeTeamID),
              let away = tournament.team(id: slot.awayTeamID) else {
            throw BracketError.notReady
        }

        let participants = [home, away].enumerated().flatMap { index, team in
            team.playerIDs.map { MatchParticipant(playerID: $0, teamIndex: index, isGoalie: $0 == team.goalieID) }
        }
        let match = Match(
            createdAt: date,
            teamNames: [home.name, away.name],
            teamColorHexes: [home.colorHex, away.colorHex],
            participants: participants
        )
        match.tournamentID = tournament.id
        match.bracketMatchID = bracketMatchID
        match.tournamentTeamIDs = [home.id, away.id]

        try BracketEngine.start(bracketMatchID, withMatch: match.id, in: &bracket)
        tournament.bracket = bracket
        context.insert(match)
        try? context.save()
        return match
    }

    static func tournament(for match: Match, in context: ModelContext) -> Tournament? {
        guard let tournamentID = match.tournamentID else { return nil }
        var descriptor = FetchDescriptor<Tournament>(predicate: #Predicate { $0.id == tournamentID })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    /// A tournament match that ended in a draw needs a team chosen to advance before it can be saved.
    static func needsAdvancingTeam(_ match: Match) -> Bool {
        match.tournamentID != nil && match.record.advancingTeam == nil
    }

    /// Advances the winner in the bracket after the match was confirmed; finishes the tournament after the last match.
    static func applyResult(of match: Match, in context: ModelContext, at date: Date = .now) throws {
        guard match.status == .confirmed,
              let bracketMatchID = match.bracketMatchID,
              let tournament = tournament(for: match, in: context),
              let teamIDs = match.tournamentTeamIDs,
              let advancing = match.record.advancingTeam,
              teamIDs.indices.contains(advancing) else { return }

        var bracket = tournament.bracket
        try BracketEngine.recordResult(bracketMatchID, winner: teamIDs[advancing], in: &bracket)
        tournament.bracket = bracket
        if bracket.isFinished {
            tournament.status = .finished
            tournament.winnerTeamID = bracket.champion
            tournament.finishedAt = date
        }
        try? context.save()
    }

    /// Frees the bracket slot when an unconfirmed tournament match is discarded, so it can be played again.
    static func unlink(_ match: Match, in context: ModelContext) {
        guard match.status != .confirmed,
              let bracketMatchID = match.bracketMatchID,
              let tournament = tournament(for: match, in: context) else { return }
        var bracket = tournament.bracket
        for round in bracket.rounds.indices {
            for slot in bracket.rounds[round].indices where bracket.rounds[round][slot].id == bracketMatchID {
                bracket.rounds[round][slot].matchID = nil
            }
        }
        if bracket.thirdPlace?.id == bracketMatchID {
            bracket.thirdPlace?.matchID = nil
        }
        tournament.bracket = bracket
        try? context.save()
    }

    /// Deletes a tournament together with its unconfirmed matches. Confirmed matches stay in statistics.
    static func delete(_ tournament: Tournament, in context: ModelContext) {
        let tournamentID = tournament.id
        let matches = (try? context.fetch(FetchDescriptor<Match>(predicate: #Predicate { $0.tournamentID == tournamentID }))) ?? []
        for match in matches where match.status != .confirmed {
            context.delete(match)
        }
        context.delete(tournament)
        try? context.save()
    }
}
