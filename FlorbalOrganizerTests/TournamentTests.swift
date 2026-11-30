import Foundation
import SwiftData
import Testing
@testable import FlorbalOrganizer

struct TournamentTeamTests {
    @Test func makeKeepsPlayersGoalieAndFallsBackToDefaults() {
        let goalie = PlayerSnapshot(name: "G", role: .goalie)
        let field = PlayerSnapshot(name: "F")
        let teams = TournamentTeam.make(
            from: [BalancedTeam(goalie: goalie, fieldPlayers: [field]), BalancedTeam(fieldPlayers: [])],
            names: ["  Draci ", "  "],
            colorHexes: ["#000000"]
        )
        #expect(teams[0].name == "Draci")
        #expect(teams[0].playerIDs == [goalie.id, field.id])
        #expect(teams[0].goalieID == goalie.id)
        #expect(teams[1].name == "Fialoví")
        #expect(teams[1].colorHex == "#7B3FE4")
        #expect(teams[0].id != teams[1].id)
    }

    @Test func defaultNamesRepeatWithNumberAfterPalette() {
        #expect(TournamentTeam.defaultName(at: 0) == "Žlutí")
        #expect(TournamentTeam.defaultName(at: 8) == "Žlutí 2")
    }

    @Test(arguments: [(4, 2), (12, 6), (20, 8), (3, 2)])
    func maxTeamCount(players: Int, expected: Int) {
        #expect(TournamentTeam.maxTeamCount(forPlayers: players) == expected)
    }
}

@MainActor
struct TournamentProgressTests {
    let container = AppSchema.makeContainer(inMemory: true)
    var context: ModelContext { container.mainContext }

    private func makeTeams(_ count: Int) -> [TournamentTeam] {
        (0..<count).map { index in
            TournamentTeam(id: UUID(), name: "T\(index)", colorHex: "#000000",
                           playerIDs: [UUID(), UUID()], goalieID: nil)
        }
    }

    private func makeTournament(teams count: Int, thirdPlace: Bool = false) -> Tournament {
        var rng = SplitMix64(seed: UInt64(count))
        return TournamentProgress.create(name: " ", teams: makeTeams(count), includeThirdPlace: thirdPlace,
                                         createdAt: Date(timeIntervalSinceReferenceDate: 0), using: &rng, in: context)
    }

    /// Plays a ready bracket match to the end with the given score and confirms it.
    @discardableResult
    private func play(_ slot: BracketMatch, in tournament: Tournament, home: Int, away: Int, advancing: Int? = nil) throws -> Match {
        let match = try TournamentProgress.startMatch(slot.id, in: tournament, context: context)
        for (team, goals) in [(0, home), (1, away)] {
            for minute in 0..<goals {
                let goal = Goal(teamIndex: team, minute: minute + 1)
                context.insert(goal)
                match.goals.append(goal)
            }
        }
        MatchLifecycle.finish(match, in: context)
        match.winnerOverrideIndex = advancing
        MatchLifecycle.confirm(match, in: context)
        return match
    }

    @Test func createdTournamentHasBracketAndDefaultName() {
        let tournament = makeTournament(teams: 5, thirdPlace: true)
        #expect(tournament.status == .active)
        #expect(tournament.name.hasPrefix("Turnaj"))
        #expect(tournament.bracket.teamCount == 5)
        #expect(tournament.bracket.thirdPlace != nil)
        #expect(Set(tournament.bracket.rounds[0].flatMap(\.teamIDs)) == Set(tournament.teams.map(\.id)))
    }

    @Test func startMatchCopiesTeamsAndLinksBracket() throws {
        let tournament = makeTournament(teams: 4)
        let slot = try #require(tournament.bracket.playableMatches.first)
        let match = try TournamentProgress.startMatch(slot.id, in: tournament, context: context)
        let home = try #require(tournament.team(id: slot.homeTeamID))

        #expect(match.tournamentID == tournament.id)
        #expect(match.bracketMatchID == slot.id)
        #expect(match.tournamentTeamIDs == [slot.homeTeamID!, slot.awayTeamID!])
        #expect(match.teamNames[0] == home.name)
        #expect(Set(match.playerIDs(inTeam: 0)) == Set(home.playerIDs))
        #expect(tournament.bracket.match(id: slot.id)?.matchID == match.id)
        #expect(throws: BracketError.alreadyStarted) {
            try TournamentProgress.startMatch(slot.id, in: tournament, context: context)
        }
    }

    @Test func confirmedWinAdvancesWinner() throws {
        let tournament = makeTournament(teams: 4)
        let slot = try #require(tournament.bracket.playableMatches.first)
        try play(slot, in: tournament, home: 1, away: 3)
        #expect(tournament.bracket.match(id: slot.id)?.winnerTeamID == slot.awayTeamID)
        #expect(tournament.bracket.final?.homeTeamID == slot.awayTeamID)
    }

    @Test func drawNeedsChosenTeamBeforeConfirming() throws {
        let tournament = makeTournament(teams: 2)
        let slot = try #require(tournament.bracket.playableMatches.first)
        let match = try TournamentProgress.startMatch(slot.id, in: tournament, context: context)
        MatchLifecycle.finish(match, in: context)

        #expect(TournamentProgress.needsAdvancingTeam(match))
        #expect(!MatchLifecycle.canConfirm(match))
        MatchLifecycle.confirm(match, in: context)
        #expect(match.status == .finished)

        match.winnerOverrideIndex = 1
        #expect(MatchLifecycle.canConfirm(match))
        MatchLifecycle.confirm(match, in: context)
        #expect(match.status == .confirmed)
        #expect(match.record.outcome == .draw) // statistics keep the draw
        #expect(tournament.status == .finished)
        #expect(tournament.winnerTeamID == slot.awayTeamID)
    }

    @Test func wholeTournamentFinishesWithPlacings() throws {
        let tournament = makeTournament(teams: 5, thirdPlace: true)
        var guardCount = 0
        while let next = tournament.bracket.playableMatches.first, guardCount < 10 {
            try play(next, in: tournament, home: 2, away: 1)
            guardCount += 1
        }
        #expect(guardCount == 5) // 4 knockout matches + third place
        #expect(tournament.status == .finished)
        #expect(tournament.finishedAt != nil)
        let bracket = tournament.bracket
        #expect(Set([bracket.champion, bracket.runnerUp, bracket.thirdPlaceTeam]).count == 3)
    }

    @Test func discardingUnconfirmedMatchFreesBracketSlot() throws {
        let tournament = makeTournament(teams: 4)
        let slot = try #require(tournament.bracket.playableMatches.first)
        let match = try TournamentProgress.startMatch(slot.id, in: tournament, context: context)
        MatchLifecycle.finish(match, in: context)
        MatchLifecycle.discard(match, in: context)
        #expect(tournament.bracket.match(id: slot.id)?.matchID == nil)
        #expect(tournament.bracket.match(id: slot.id)?.isReady == true)
    }

    @Test func deletingTournamentKeepsConfirmedMatches() throws {
        let tournament = makeTournament(teams: 4)
        let first = try #require(tournament.bracket.playableMatches.first)
        try play(first, in: tournament, home: 1, away: 0)
        let second = try #require(tournament.bracket.playableMatches.first)
        _ = try TournamentProgress.startMatch(second.id, in: tournament, context: context)

        TournamentProgress.delete(tournament, in: context)
        #expect(try context.fetch(FetchDescriptor<Tournament>()).isEmpty)
        let remaining = try context.fetch(FetchDescriptor<Match>())
        #expect(remaining.count == 1)
        #expect(remaining.first?.status == .confirmed)
    }

    @Test func bracketSurvivesReload() throws {
        let tournament = makeTournament(teams: 6, thirdPlace: true)
        let slot = try #require(tournament.bracket.playableMatches.first)
        try play(slot, in: tournament, home: 0, away: 2)
        try context.save()

        let reloaded = try #require(try ModelContext(container).fetch(FetchDescriptor<Tournament>()).first)
        #expect(reloaded.bracket == tournament.bracket)
        #expect(reloaded.teams == tournament.teams)
    }
}
