import Foundation
import SwiftData
import Testing
import UIKit
@testable import FlorbalOrganizer

struct SkillRatingsTests {
    @Test func missingSkillReadsAsZero() {
        let ratings = SkillRatings(values: ["shooting": 4])
        #expect(ratings[.shooting] == 4)
        #expect(ratings[.passing] == 0)
        #expect(ratings.total == 4)
    }

    @Test func valuesAreClampedToRange() {
        var ratings = SkillRatings(values: ["speed": 9, "passing": -2])
        #expect(ratings[.speed] == 5)
        #expect(ratings[.passing] == 0)
        ratings[.technique] = 7
        #expect(ratings[.technique] == 5)
    }

    @Test func unknownLegacyKeysDoNotAffectTotal() {
        let ratings = SkillRatings(values: ["shooting": 2, "removedSkill": 5])
        #expect(ratings.total == 2)
    }

    @Test func maxTotalScalesWithSkillCount() {
        #expect(SkillRatings.maxTotal == Skill.allCases.count * 5)
    }
}

struct PlayerRoleTests {
    @Test func goalieCapabilities() {
        #expect(PlayerRole.goalie.canPlayGoal && !PlayerRole.goalie.canPlayField)
        #expect(!PlayerRole.field.canPlayGoal && PlayerRole.field.canPlayField)
        #expect(PlayerRole.both.canPlayGoal && PlayerRole.both.canPlayField)
    }
}

struct NameFormattingTests {
    @Test(arguments: [
        ("Jan Novák", "JN"),
        ("petr", "P"),
        ("  Eva   Marie  Králová ", "EM"),
        ("", "?"),
    ])
    func initials(name: String, expected: String) {
        #expect(NameFormatting.initials(of: name) == expected)
    }
}

@MainActor
struct PlayerPersistenceTests {
    @Test func playerRoundTripsThroughSwiftData() throws {
        let container = AppSchema.makeContainer(inMemory: true)
        let player = Player(name: "Jan", role: .both, skills: SkillRatings([.shooting: 5, .speed: 2]))
        container.mainContext.insert(player)
        try container.mainContext.save()

        let fetched = try container.mainContext.fetch(FetchDescriptor<Player>())
        #expect(fetched.count == 1)
        #expect(fetched[0].role == .both)
        #expect(fetched[0].skills[.shooting] == 5)
        #expect(fetched[0].skills.total == 7)
        #expect(fetched[0].avatarSeed == player.id.uuidString)
        #expect(fetched[0].avatarLook == .random)
    }

    @Test func avatarLookPersists() throws {
        let container = AppSchema.makeContainer(inMemory: true)
        container.mainContext.insert(Player(name: "Petra", avatarLook: .feminine))
        try container.mainContext.save()
        let fetched = try container.mainContext.fetch(FetchDescriptor<Player>())
        #expect(fetched.first?.avatarLook == .feminine)
    }
}

struct ImageDownscalerTests {
    @Test func largeImageIsShrunkToMaxDimension() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let big = UIGraphicsImageRenderer(size: CGSize(width: 2000, height: 1000), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 2000, height: 1000))
        }
        let data = try #require(big.pngData())
        let output = try #require(ImageDownscaler.downscaledJPEG(from: data, maxDimension: 512))
        let result = try #require(UIImage(data: output))
        #expect(result.size.width == 512)
        #expect(result.size.height == 256)
    }

    @Test func invalidDataReturnsNil() {
        #expect(ImageDownscaler.downscaledJPEG(from: Data([0, 1, 2])) == nil)
    }
}
