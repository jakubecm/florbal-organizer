import Foundation
import Testing
@testable import FlorbalOrganizer

private func teams(_ count: Int) -> [UUID] { (0..<count).map { _ in UUID() } }

/// Plays every ready match, the home team always wins. Returns the number of matches played.
@discardableResult
private func playOut(_ state: inout BracketState, homeWins: Bool = true) throws -> Int {
    var played = 0
    while let next = state.playableMatches.first {
        let winner = homeWins ? next.homeTeamID! : next.awayTeamID!
        try BracketEngine.start(next.id, withMatch: UUID(), in: &state)
        try BracketEngine.recordResult(next.id, winner: winner, in: &state)
        played += 1
    }
    return played
}

struct BracketStructureTests {
    @Test(arguments: [(2, 2, 0, 1), (3, 4, 1, 2), (4, 4, 0, 2), (5, 8, 3, 3), (6, 8, 2, 3), (8, 8, 0, 3)])
    func sizeByesAndRounds(teamCount: Int, size: Int, byes: Int, rounds: Int) {
        let state = BracketEngine.create(seededTeamIDs: teams(teamCount), includeThirdPlace: false)
        #expect(BracketEngine.bracketSize(for: teamCount) == size)
        #expect(BracketEngine.byeCount(for: teamCount) == byes)
        #expect(state.rounds.count == rounds)
        #expect(state.rounds[0].count == size / 2)
        #expect(state.rounds[0].filter(\.isBye).count == byes)
        #expect(state.teamCount == teamCount)
    }

    @Test func standardSeedPositions() {
        #expect(BracketEngine.seedPositions(size: 2) == [1, 2])
        #expect(BracketEngine.seedPositions(size: 4) == [1, 4, 2, 3])
        #expect(BracketEngine.seedPositions(size: 8) == [1, 8, 4, 5, 2, 7, 3, 6])
    }

    @Test(arguments: [3, 5, 6, 7])
    func byesGoToTopSeedsAndNeverMeetEachOther(teamCount: Int) {
        let ids = teams(teamCount)
        let state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: false)
        let byeTeams = state.rounds[0].filter(\.isBye).compactMap(\.winnerTeamID)
        #expect(Set(byeTeams) == Set(ids.prefix(BracketEngine.byeCount(for: teamCount))))
        #expect(state.rounds[0].allSatisfy { !$0.teamIDs.isEmpty })
        // Bye winners already sit in round two.
        let roundTwoTeams = Set(state.rounds[1].flatMap(\.teamIDs))
        #expect(Set(byeTeams).isSubset(of: roundTwoTeams))
    }

    @Test func fewerThanTwoTeamsGivesEmptyBracket() {
        #expect(BracketEngine.create(seededTeamIDs: teams(1), includeThirdPlace: true).rounds.isEmpty)
        #expect(BracketEngine.create(seededTeamIDs: [], includeThirdPlace: false).final == nil)
    }

    @Test func roundNamesInCzech() {
        let state = BracketEngine.create(seededTeamIDs: teams(8), includeThirdPlace: false)
        #expect((0..<3).map(state.roundName) == ["Čtvrtfinále", "Semifinále", "Finále"])
    }
}

struct BracketProgressionTests {
    @Test func twoTeamsPlayOnlyTheFinal() throws {
        let ids = teams(2)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: true)
        #expect(state.thirdPlace == nil) // not possible with 2 teams
        let final = try #require(state.final)
        try BracketEngine.recordResult(final.id, winner: ids[1], in: &state)
        #expect(state.isFinished)
        #expect(state.champion == ids[1])
        #expect(state.runnerUp == ids[0])
    }

    @Test func threeTeamsHaveOneByeAndNoThirdPlace() throws {
        var state = BracketEngine.create(seededTeamIDs: teams(3), includeThirdPlace: true)
        #expect(state.thirdPlace == nil)
        #expect(try playOut(&state) == 2)
        #expect(state.isFinished)
    }

    @Test func winnerAdvancesToCorrectSlot() throws {
        let ids = teams(4) // seeds: (1 v 4), (2 v 3)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: false)
        let top = state.rounds[0][0], bottom = state.rounds[0][1]
        try BracketEngine.recordResult(top.id, winner: ids[3], in: &state)
        try BracketEngine.recordResult(bottom.id, winner: ids[1], in: &state)
        #expect(state.final?.homeTeamID == ids[3])
        #expect(state.final?.awayTeamID == ids[1])
    }

    @Test func semifinalLosersMeetForThirdPlace() throws {
        let ids = teams(4)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: true)
        let semis = state.rounds[0]
        try BracketEngine.recordResult(semis[0].id, winner: ids[0], in: &state)
        try BracketEngine.recordResult(semis[1].id, winner: ids[2], in: &state)
        #expect(state.thirdPlace?.homeTeamID == ids[3])
        #expect(state.thirdPlace?.awayTeamID == ids[1])
        // Third place is played before the final.
        #expect(state.playableMatches.first?.isThirdPlace == true)

        try BracketEngine.recordResult(state.thirdPlace!.id, winner: ids[1], in: &state)
        #expect(!state.isFinished)
        try BracketEngine.recordResult(state.final!.id, winner: ids[0], in: &state)
        #expect(state.isFinished)
        #expect((state.champion, state.runnerUp, state.thirdPlaceTeam) == (ids[0], ids[2], ids[1]))
    }

    @Test(arguments: [4, 5, 6, 8])
    func fullTournamentFinishesWithExpectedMatchCount(teamCount: Int) throws {
        var state = BracketEngine.create(seededTeamIDs: teams(teamCount), includeThirdPlace: true)
        let played = try playOut(&state, homeWins: teamCount % 2 == 0)
        // N − 1 knockout matches + third place.
        #expect(played == teamCount - 1 + 1)
        #expect(state.isFinished)
        #expect(state.champion != nil && state.thirdPlaceTeam != nil)
        #expect(Set([state.champion, state.runnerUp, state.thirdPlaceTeam]).count == 3)
    }

    @Test func topSeedWinsWhenFavouritesAlwaysWin() throws {
        let ids = teams(6)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: false)
        while let next = state.playableMatches.first {
            let favourite = next.teamIDs.min { ids.firstIndex(of: $0)! < ids.firstIndex(of: $1)! }!
            try BracketEngine.recordResult(next.id, winner: favourite, in: &state)
        }
        #expect(state.champion == ids[0])
        #expect(state.runnerUp == ids[1])
    }
}

struct BracketValidationTests {
    @Test func cannotRecordUnknownOrInvalidWinner() throws {
        let ids = teams(4)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: false)
        let first = state.rounds[0][0]
        #expect(throws: BracketError.invalidWinner) {
            try BracketEngine.recordResult(first.id, winner: ids[1], in: &state)
        }
        #expect(throws: BracketError.unknownMatch) {
            try BracketEngine.recordResult(UUID(), winner: ids[0], in: &state)
        }
        #expect(throws: BracketError.notReady) {
            try BracketEngine.recordResult(state.final!.id, winner: ids[0], in: &state)
        }
    }

    @Test func byeMatchCannotBePlayed() throws {
        let ids = teams(3)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: false)
        let bye = try #require(state.rounds[0].first { $0.isBye })
        #expect(throws: BracketError.notReady) {
            try BracketEngine.recordResult(bye.id, winner: ids[0], in: &state)
        }
        #expect(!state.playableMatches.contains { $0.id == bye.id })
    }

    @Test func resultCanBeCorrectedBeforeNextMatchStarts() throws {
        let ids = teams(4)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: true)
        let semi = state.rounds[0][0] // seeds 1 v 4
        try BracketEngine.recordResult(semi.id, winner: ids[0], in: &state)
        #expect(BracketEngine.canChangeResult(of: semi.id, in: state))
        try BracketEngine.recordResult(semi.id, winner: ids[3], in: &state)
        #expect(state.final?.homeTeamID == ids[3])
        #expect(state.thirdPlace?.homeTeamID == ids[0])
    }

    @Test func resultIsLockedOnceFollowingMatchStarted() throws {
        let ids = teams(4)
        var state = BracketEngine.create(seededTeamIDs: ids, includeThirdPlace: false)
        try BracketEngine.recordResult(state.rounds[0][0].id, winner: ids[0], in: &state)
        try BracketEngine.recordResult(state.rounds[0][1].id, winner: ids[1], in: &state)
        try BracketEngine.start(state.final!.id, withMatch: UUID(), in: &state)

        #expect(!BracketEngine.canChangeResult(of: state.rounds[0][0].id, in: state))
        #expect(throws: BracketError.followingMatchStarted) {
            try BracketEngine.recordResult(state.rounds[0][0].id, winner: ids[3], in: &state)
        }
    }

    @Test func cannotStartMatchTwice() throws {
        var state = BracketEngine.create(seededTeamIDs: teams(4), includeThirdPlace: false)
        let first = state.rounds[0][0]
        try BracketEngine.start(first.id, withMatch: UUID(), in: &state)
        #expect(throws: BracketError.alreadyStarted) {
            try BracketEngine.start(first.id, withMatch: UUID(), in: &state)
        }
    }

    @Test func cannotStartMatchWithMissingTeam() {
        var state = BracketEngine.create(seededTeamIDs: teams(4), includeThirdPlace: false)
        #expect(throws: BracketError.notReady) {
            try BracketEngine.start(state.final!.id, withMatch: UUID(), in: &state)
        }
    }

    @Test func stateRoundTripsThroughCodable() throws {
        var state = BracketEngine.create(seededTeamIDs: teams(5), includeThirdPlace: true)
        try playOut(&state)
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(BracketState.self, from: data)
        #expect(decoded == state)
    }
}
