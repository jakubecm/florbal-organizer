import Foundation
import SwiftData
import Testing
@testable import FlorbalOrganizer

struct SampleDataFactoryTests {
    let reference = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func make(seed: UInt64 = 1) -> SampleDataFactory.SampleData {
        var rng = SplitMix64(seed: seed)
        return SampleDataFactory.make(referenceDate: reference, using: &rng)
    }

    @Test func rosterHasFourteenPlayersWithGoalies() {
        let players = make().players
        #expect(players.count == 14)
        #expect(players.filter { $0.role == .goalie }.count == 2)
        #expect(players.filter { $0.role == .both }.count == 1)
        #expect(Set(players.map(\.name)).count == 14)
        #expect(players.allSatisfy { $0.skills.total > 0 })
    }

    @Test func matchesArePastAndInChronologicalOrder() {
        let matches = make().matches
        #expect(matches.count == 6)
        #expect(matches.allSatisfy { $0.date < reference })
        #expect(matches.map(\.date) == matches.map(\.date).sorted())
    }

    @Test func goalsRespectTeamsAndRules() {
        for sample in make(seed: 7).matches {
            #expect((3...10).contains(sample.goals.count))
            #expect(sample.teams.count == 2)
            for goal in sample.goals {
                let teamIDs = Set(sample.teams[goal.teamIndex].fieldPlayers.map(\.id))
                if let scorer = goal.scorerID { #expect(teamIDs.contains(scorer)) }
                if let assist = goal.assistID {
                    #expect(teamIDs.contains(assist))
                    #expect(goal.scorerID != nil && assist != goal.scorerID)
                }
                #expect(goal.minute >= 1 && Double(goal.minute) <= sample.durationSeconds / 60)
            }
            #expect(sample.goals.map(\.minute) == sample.goals.map(\.minute).sorted())
        }
    }

    @Test func sameSeedGivesSameData() {
        let first = make(seed: 42), second = make(seed: 42)
        #expect(first.players.map(\.name) == second.players.map(\.name))
        #expect(first.matches.map(\.goals.count) == second.matches.map(\.goals.count))
    }
}

@MainActor
struct SampleDataLoaderTests {
    let container = AppSchema.makeContainer(inMemory: true)

    @Test func loadInsertsConfirmedMatchesThatProduceStats() throws {
        let context = container.mainContext
        #expect(!SampleDataLoader.storeHasData(context))

        var rng = SplitMix64(seed: 3)
        let result = SampleDataLoader.load(into: context, teamNames: ["Žlutí", "Barevní"], teamColors: ["#F5C518", "#7B3FE4"], using: &rng)
        #expect(result == SampleDataLoader.Result(players: 14, matches: 6))
        #expect(SampleDataLoader.storeHasData(context))

        let matches = try context.fetch(FetchDescriptor<Match>())
        #expect(matches.count == 6)
        #expect(matches.allSatisfy { $0.status == .confirmed && $0.confirmedAt != nil && !$0.clock.isRunning })

        let lines = StatsCalculator.lines(from: matches.map(\.record))
        let totalGoals = matches.reduce(0) { $0 + $1.goals.count }
        let scoredGoals = lines.values.reduce(0) { $0 + $1.goals }
        #expect(scoredGoals <= totalGoals && scoredGoals > 0)
        #expect(lines.values.contains { $0.games > 0 })

        let players = try context.fetch(FetchDescriptor<Player>())
        #expect(players.first { $0.name == "Eva Kličková" }?.avatarLook == .feminine)
        #expect(players.first { $0.name == "Adam Rychlý" }?.avatarLook == .masculine)
        #expect(players.allSatisfy { $0.avatarLook != .random })
    }

    @Test func loadingTwiceAddsSecondSet() throws {
        let context = container.mainContext
        var rng = SplitMix64(seed: 4)
        SampleDataLoader.load(into: context, using: &rng)
        SampleDataLoader.load(into: context, using: &rng)
        #expect(try context.fetchCount(FetchDescriptor<Player>()) == 28)
    }
}
