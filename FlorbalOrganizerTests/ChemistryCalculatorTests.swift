import Foundation
import Testing
@testable import FlorbalOrganizer

/// Hand-computed dataset around player P (team 0 = P's team):
/// M1: P,A,B vs C,X – P (as. A), P (as. A), A (as. P)  → 3:0 win
/// M2: P,A,C vs B,X – P (as. C), X                      → 1:1 draw
/// M3: P,B,C vs A,X – B (as. P), C (as. P), A           → 2:1 win
/// M4: P,A,B vs C,X – X                                 → 0:1 loss
struct ChemistryCalculatorTests {
    let p = UUID(), a = UUID(), b = UUID(), c = UUID(), x = UUID()

    private func match(_ home: [UUID], _ away: [UUID], _ goals: [GoalRecord]) -> MatchRecord {
        MatchRecord(
            id: UUID(), date: .now,
            participants: home.map { .init(playerID: $0, teamIndex: 0, isGoalie: false) }
                + away.map { .init(playerID: $0, teamIndex: 1, isGoalie: false) },
            goals: goals
        )
    }

    private func goal(_ team: Int, _ scorer: UUID?, _ assist: UUID? = nil) -> GoalRecord {
        GoalRecord(teamIndex: team, scorerID: scorer, assistID: assist, minute: 1)
    }

    var records: [MatchRecord] {
        [
            match([p, a, b], [c, x], [goal(0, p, a), goal(0, p, a), goal(0, a, p)]),
            match([p, a, c], [b, x], [goal(0, p, c), goal(1, x)]),
            match([p, b, c], [a, x], [goal(0, b, p), goal(0, c, p), goal(1, a)]),
            match([p, a, b], [c, x], [goal(1, x)]),
        ]
    }

    @Test func whoAssistsThePlayerMost() {
        let result = ChemistryCalculator.topAssisters(to: p, in: records)
        #expect(result == [AssistPartner(partnerID: a, count: 2), AssistPartner(partnerID: c, count: 1)])
    }

    @Test func whomThePlayerAssists() {
        let result = ChemistryCalculator.topScorersAssisted(by: p, in: records)
        #expect(result.count == 3)
        #expect(Set(result.map(\.partnerID)) == [a, b, c])
        #expect(result.allSatisfy { $0.count == 1 })
    }

    @Test func limitCapsResults() {
        #expect(ChemistryCalculator.topScorersAssisted(by: p, in: records, limit: 2).count == 2)
    }

    @Test func teammateRecordsCountOnlySameTeamGames() throws {
        let records = ChemistryCalculator.teammateRecords(of: p, in: records)
        let byID = Dictionary(uniqueKeysWithValues: records.map { ($0.partnerID, $0) })
        let recA = try #require(byID[a]), recB = try #require(byID[b]), recC = try #require(byID[c])
        #expect((recA.games, recA.wins, recA.draws, recA.losses) == (3, 1, 1, 1))
        #expect((recB.games, recB.wins, recB.draws, recB.losses) == (3, 2, 0, 1))
        #expect((recC.games, recC.wins, recC.draws) == (2, 1, 1))
        #expect(byID[x] == nil) // always an opponent
    }

    @Test func bestTeammatesRequireMinimumGames() {
        let result = ChemistryCalculator.bestTeammates(of: p, in: records)
        #expect(result.map(\.partnerID) == [b, a])
        #expect(abs(result[0].winRate - 2.0 / 3.0) < 0.0001)
    }

    @Test func lowerMinimumIncludesShortPartnerships() {
        let result = ChemistryCalculator.bestTeammates(of: p, in: records, minimumGames: 2)
        #expect(result.map(\.partnerID) == [b, c, a])
    }

    @Test func playerWithoutMatchesHasNoChemistry() {
        let stranger = UUID()
        #expect(ChemistryCalculator.topAssisters(to: stranger, in: records).isEmpty)
        #expect(ChemistryCalculator.bestTeammates(of: stranger, in: records).isEmpty)
    }
}
