import Foundation
import SwiftData
import Testing
@testable import FlorbalOrganizer

@MainActor
struct DataResetTests {
    let container = AppSchema.makeContainer(inMemory: true)

    @Test func deleteAllRemovesModelsPreferencesAndAvatars() async throws {
        let context = container.mainContext
        var rng = SplitMix64(seed: 9)
        SampleDataLoader.load(into: context, using: &rng)
        context.insert(UserAccount(name: "Org"))
        let teams = [
            TournamentTeam(id: UUID(), name: "A", colorHex: "#000000", playerIDs: [], goalieID: nil),
            TournamentTeam(id: UUID(), name: "B", colorHex: "#FFFFFF", playerIDs: [], goalieID: nil),
        ]
        TournamentProgress.create(name: "T", teams: teams, includeThirdPlace: false, using: &rng, in: context)
        try context.save()

        let defaults = try #require(UserDefaults(suiteName: "DataResetTests-\(UUID().uuidString)"))
        for key in DataReset.preferenceKeys { defaults.set("x", forKey: key) }
        defaults.set("keep", forKey: "unrelated")

        let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x01])
        let cacheDirectory = FileManager.default.temporaryDirectory.appending(path: "ResetAvatars-\(UUID().uuidString)")
        let avatars = AvatarRepository(
            cache: AvatarCache(directory: cacheDirectory),
            queue: AvatarRequestQueue(client: MockHTTPClient([.response(status: 200, data: pngBytes)]), sleep: { _ in })
        )
        _ = try await avatars.avatarPNG(style: .notionists, seed: "s")
        #expect(await avatars.cachedAvatarPNG(style: .notionists, seed: "s") != nil)

        try await DataReset.deleteAll(in: context, defaults: defaults, avatars: avatars)

        #expect(try context.fetchCount(FetchDescriptor<Player>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Match>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Goal>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Tournament>()) == 0)
        #expect(AccountStore.current(in: context) == nil)
        #expect(DataReset.preferenceKeys.allSatisfy { defaults.object(forKey: $0) == nil })
        #expect(defaults.string(forKey: "unrelated") == "keep")
        #expect(await avatars.cachedAvatarPNG(style: .notionists, seed: "s") == nil)
        #expect(!FileManager.default.fileExists(atPath: cacheDirectory.path()))
    }

    @Test func preferenceKeysCoverTeamDefaults() {
        let keys = Set(DataReset.preferenceKeys)
        #expect(keys.isSuperset(of: TeamSettings.nameKeys + TeamSettings.colorKeys))
        #expect(keys.contains("minigame.best"))
    }
}
