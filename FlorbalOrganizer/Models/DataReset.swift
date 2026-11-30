import Foundation
import SwiftData

/// "Smazat všechna data": removes every persisted model, app preferences and cached avatars.
/// Afterwards there is no account, so the app returns to onboarding.
@MainActor
enum DataReset {
    /// UserDefaults keys owned by the app (team defaults, stats filter, mini game best score).
    static var preferenceKeys: [String] {
        TeamSettings.nameKeys + TeamSettings.colorKeys + ["stats.hideArchived", "minigame.best"]
    }

    static func deleteAll(
        in context: ModelContext,
        defaults: UserDefaults = .standard,
        avatars: AvatarRepository? = .shared
    ) async throws {
        // Object-by-object deletion: SwiftData batch delete fails on the Goal ↔ Match relationship.
        // Matches cascade to their goals; any orphaned goals are removed afterwards.
        try deleteEach(Match.self, in: context)
        try deleteEach(Goal.self, in: context)
        try deleteEach(Tournament.self, in: context)
        try deleteEach(Player.self, in: context)
        try deleteEach(UserAccount.self, in: context)
        try context.save()

        for key in preferenceKeys {
            defaults.removeObject(forKey: key)
        }
        if let avatars {
            await avatars.clearCache()
            AvatarImageMemo.removeAll()
        }
    }

    private static func deleteEach<Model: PersistentModel>(_ type: Model.Type, in context: ModelContext) throws {
        for object in try context.fetch(FetchDescriptor<Model>()) {
            context.delete(object)
        }
    }
}
