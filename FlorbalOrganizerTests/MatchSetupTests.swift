import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import FlorbalOrganizer

private func snap(_ name: String, _ role: PlayerRole = .field, _ value: Int = 3) -> PlayerSnapshot {
    PlayerSnapshot(name: name, role: role, skills: SkillRatings(Dictionary(uniqueKeysWithValues: Skill.allCases.map { ($0, value) })))
}

struct TeamEditingTests {
    let goalieA = snap("GA", .goalie)
    let bothB = snap("BB", .both)
    let fieldA = snap("FA")
    let fieldB = snap("FB")

    var teams: [BalancedTeam] {
        [BalancedTeam(goalie: goalieA, fieldPlayers: [fieldA]), BalancedTeam(goalie: nil, fieldPlayers: [fieldB, bothB])]
    }

    @Test func movingFieldPlayerAppendsToTargetField() {
        var split = teams
        split.move(playerID: fieldA.id, toTeam: 1)
        #expect(split[0].fieldPlayers.isEmpty)
        #expect(split[1].fieldPlayers.map(\.name) == ["FB", "BB", "FA"])
    }

    @Test func goalieStaysGoalieWhenTargetHasNone() {
        var split = teams
        split.move(playerID: goalieA.id, toTeam: 1)
        #expect(split[0].goalie == nil)
        #expect(split[1].goalie?.name == "GA")
    }

    @Test func goalieJoinsFieldWhenTargetAlreadyHasGoalie() {
        var split = teams
        split.makeGoalie(playerID: bothB.id)
        split.move(playerID: goalieA.id, toTeam: 1)
        #expect(split[1].goalie?.name == "BB")
        #expect(split[1].fieldPlayers.contains { $0.name == "GA" })
    }

    @Test func makeGoalieSwapsPreviousGoalieToField() {
        var split = teams
        split.move(playerID: bothB.id, toTeam: 0)
        split.makeGoalie(playerID: bothB.id)
        #expect(split[0].goalie?.name == "BB")
        #expect(split[0].fieldPlayers.map(\.name).sorted() == ["FA", "GA"])
    }

    @Test func fieldOnlyPlayerCannotBeMadeGoalie() {
        var split = teams
        split.makeGoalie(playerID: fieldB.id)
        #expect(split[1].goalie == nil)
    }

    @Test func moveGoalieToFieldAndSizeSpread() {
        var split = teams
        split.moveGoalieToField(playerID: goalieA.id)
        #expect(split[0].goalie == nil && split[0].fieldPlayers.count == 2)
        split.move(playerID: fieldB.id, toTeam: 0)
        #expect(split.sizeSpread == 2)
        #expect(split.teamIndex(of: fieldB.id) == 0)
    }

    @Test func strengthIsRecomputedAfterMove() {
        var split = teams
        let before = split[1].strength.total
        split.move(playerID: fieldA.id, toTeam: 1)
        #expect(split[1].strength.total == before + 12)
    }
}

@MainActor
struct MatchModelTests {
    let container = AppSchema.makeContainer(inMemory: true)

    @Test func matchFromTeamsRecordsParticipantsAndGoalies() {
        let goalie = snap("G", .goalie)
        let a = snap("A"), b = snap("B")
        let match = Match(
            teams: [BalancedTeam(goalie: goalie, fieldPlayers: [a]), BalancedTeam(fieldPlayers: [b])],
            names: ["Žlutí", "Barevní"],
            colorHexes: ["#F5C518", "#7B3FE4"]
        )
        #expect(match.status == .live)
        #expect(match.playerIDs(inTeam: 0).count == 2)
        #expect(match.playerIDs(inTeam: 1) == [b.id])
        #expect(match.participants.first { $0.playerID == goalie.id }?.isGoalie == true)
        #expect(match.participants.first { $0.playerID == a.id }?.isGoalie == false)
    }

    @Test func matchWithGoalsRoundTripsAndCascadesOnDelete() throws {
        let context = container.mainContext
        let match = Match(teamNames: ["A", "B"], teamColorHexes: ["#000000", "#FFFFFF"], participants: [
            MatchParticipant(playerID: UUID(), teamIndex: 0, isGoalie: false),
        ])
        context.insert(match)
        let goal = Goal(teamIndex: 0, minute: 3)
        context.insert(goal)
        match.goals.append(goal)
        try context.save()

        let fetched = try #require(try context.fetch(FetchDescriptor<Match>()).first)
        #expect(fetched.participants.count == 1)
        #expect(fetched.score(ofTeam: 0) == 1)
        #expect(fetched.score(ofTeam: 1) == 0)

        context.delete(fetched)
        try context.save()
        #expect(try context.fetch(FetchDescriptor<Goal>()).isEmpty)
    }

    @Test func playerInAnyMatchCannotBeDeleted() throws {
        let context = container.mainContext
        let veteran = Player(name: "Veterán")
        let rookie = Player(name: "Nováček")
        context.insert(veteran)
        context.insert(rookie)
        context.insert(Match(teamNames: ["A", "B"], teamColorHexes: ["#000000", "#FFFFFF"], participants: [
            MatchParticipant(playerID: veteran.id, teamIndex: 0, isGoalie: false),
        ]))
        try context.save()

        #expect(!PlayerDeletionPolicy.canDelete(veteran, in: context))
        #expect(PlayerDeletionPolicy.canDelete(rookie, in: context))
    }
}

struct TeamSettingsTests {
    @Test func defaultsAndCustomValues() throws {
        let defaults = try #require(UserDefaults(suiteName: "TeamSettingsTests-\(UUID().uuidString)"))
        #expect(TeamSettings.names(from: defaults) == ["Žlutí", "Barevní"])
        #expect(TeamSettings.colors(from: defaults) == ["#F5C518", "#7B3FE4"])

        defaults.set("Modří", forKey: TeamSettings.nameKeys[1])
        defaults.set("   ", forKey: TeamSettings.nameKeys[0])
        defaults.set("#0000FF", forKey: TeamSettings.colorKeys[1])
        #expect(TeamSettings.names(from: defaults) == ["Žlutí", "Modří"])
        #expect(TeamSettings.colors(from: defaults)[1] == "#0000FF")
    }

    @Test(arguments: ["#F5C518", "#7B3FE4", "#000000", "#FFFFFF"])
    func colorHexRoundTrips(hex: String) {
        #expect(Color(hex: hex).hexString == hex)
    }

    @Test func contrastingTextOnYellowIsBlack() {
        #expect(Color(hex: "#F5C518").contrastingText == .black)
        #expect(Color(hex: "#7B3FE4").contrastingText == .white)
    }
}
