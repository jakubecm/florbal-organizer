import Foundation
import Testing
@testable import FlorbalOrganizer

/// Hand-computed dataset:
/// M1: A,B (0) vs C,D (1) – A (as. B), A, C → 2:1
/// M2: A,C (0) vs B,D (1) – B (as. D)        → 0:1
/// M3: A,B (0) vs C,D (1) – no goals          → 0:0
/// F has never played.
struct StatsCalculatorTests {
    let a = UUID(), b = UUID(), c = UUID(), d = UUID(), f = UUID()

    var names: [UUID: String] { [a: "Adam", b: "Bára", c: "Cyril", d: "David", f: "Čeněk"] }

    private func participant(_ id: UUID, _ team: Int) -> MatchRecord.Participant {
        .init(playerID: id, teamIndex: team, isGoalie: false)
    }

    var records: [MatchRecord] {
        [
            MatchRecord(id: UUID(), date: .now,
                        participants: [participant(a, 0), participant(b, 0), participant(c, 1), participant(d, 1)],
                        goals: [GoalRecord(teamIndex: 0, scorerID: a, assistID: b, minute: 1),
                                GoalRecord(teamIndex: 0, scorerID: a, minute: 4),
                                GoalRecord(teamIndex: 1, scorerID: c, minute: 9)]),
            MatchRecord(id: UUID(), date: .now,
                        participants: [participant(a, 0), participant(c, 0), participant(b, 1), participant(d, 1)],
                        goals: [GoalRecord(teamIndex: 1, scorerID: b, assistID: d, minute: 2)]),
            MatchRecord(id: UUID(), date: .now,
                        participants: [participant(a, 0), participant(b, 0), participant(c, 1), participant(d, 1)],
                        goals: []),
        ]
    }

    var lines: [UUID: PlayerStatLine] { StatsCalculator.lines(from: records, playerIDs: [a, b, c, d, f]) }

    @Test func gamesAndResults() throws {
        let la = try #require(lines[a]), lb = try #require(lines[b]), lc = try #require(lines[c]), ld = try #require(lines[d])
        #expect((la.games, la.wins, la.draws, la.losses) == (3, 1, 1, 1))
        #expect((lb.games, lb.wins, lb.draws, lb.losses) == (3, 2, 1, 0))
        #expect((lc.games, lc.wins, lc.draws, lc.losses) == (3, 0, 1, 2))
        #expect((ld.games, ld.wins, ld.draws, ld.losses) == (3, 1, 1, 1))
    }

    @Test func goalsAssistsPoints() throws {
        let la = try #require(lines[a]), lb = try #require(lines[b]), ld = try #require(lines[d])
        #expect((la.goals, la.assists, la.points) == (2, 0, 2))
        #expect((lb.goals, lb.assists, lb.points) == (1, 1, 2))
        #expect((ld.goals, ld.assists, ld.points) == (0, 1, 1))
        #expect(abs(la.pointsPerGame - 2.0 / 3.0) < 0.0001)
    }

    @Test func playerWithoutGamesHasZeroLine() throws {
        let lf = try #require(lines[f])
        #expect(lf.games == 0 && lf.points == 0 && lf.pointsPerGame == 0)
    }

    @Test func goalWithoutScorerCountsForNobody() {
        let record = MatchRecord(id: UUID(), date: .now, participants: [participant(a, 0)],
                                 goals: [GoalRecord(teamIndex: 0, scorerID: nil, minute: 1)])
        let result = StatsCalculator.lines(from: [record])
        #expect(result[a]?.goals == 0)
        #expect(result.count == 1)
    }

    @Test func defaultSortIsPointsThenGoals() {
        let order = StatsCalculator.sorted(Array(lines.values), names: names).map { names[$0.playerID]! }
        #expect(order == ["Adam", "Bára", "Cyril", "David", "Čeněk"])
    }

    @Test func sortByAssistsFallsBackToPoints() {
        let order = StatsCalculator.sorted(Array(lines.values), by: .assists, names: names).map { names[$0.playerID]! }
        #expect(Array(order.prefix(2)) == ["Bára", "David"])
    }

    @Test func sortByNameUsesCzechCollation() {
        let order = StatsCalculator.sorted(Array(lines.values), by: .name, names: names).map { names[$0.playerID]! }
        #expect(order == ["Adam", "Bára", "Cyril", "Čeněk", "David"])
        let reversed = StatsCalculator.sorted(Array(lines.values), by: .name, ascending: false, names: names)
        #expect(names[reversed.first!.playerID] == "David")
    }

    @Test func ascendingNumericSortPutsLowestFirst() {
        let order = StatsCalculator.sorted(Array(lines.values), by: .points, ascending: true, names: names)
        #expect(names[order.first!.playerID] == "Čeněk")
    }

    @Test func sortKeysHaveCzechTitles() {
        #expect(StatSortKey.allCases.map(\.shortTitle) == ["Hráč", "Z", "G", "A", "B", "B/Z"])
    }
}
